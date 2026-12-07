unit RhemAliceFood.Application.Services.Organization;

// Casos de uso de grupos, empresas e estabelecimentos.
// Fluxo: autenticar → abrir transação → autorizar → validar (entidade) → gravar
// (repositório) → auditar → commit. Negação de acesso confirma a transação para
// persistir a auditoria; qualquer outro erro desfaz tudo.

interface

uses
  System.SysUtils,
  RhemAliceFood.Domain.Interfaces.EconomicGroupRepository,
  RhemAliceFood.Domain.Interfaces.CompanyRepository,
  RhemAliceFood.Domain.Interfaces.EstablishmentRepository,
  RhemAliceFood.Application.DTOs.Organization,
  RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Interfaces.OrganizationAccess,
  RhemAliceFood.Application.Interfaces.AuditLog,
  RhemAliceFood.Application.Services.Security;

type
  EOrganizationForbidden = class(Exception);
  EOrganizationNotFound = class(Exception);

  TOrganizationService = class
  private
    FWork: IUnitOfWork;
    FGroups: IEconomicGroupRepository;
    FCompanies: ICompanyRepository;
    FEstablishments: IEstablishmentRepository;
    FAccess: IOrganizationAccess;
    FAudit: IAuditLog;
    FSecurity: TSecurityService;
    function BeginCall(const AToken: string; const AKind: TOrganizationKind;
      const AWrite: Boolean; const ARequestId, AOrigin: string): TOrganizationAccess;
    procedure Fail(const E: Exception);
    procedure AuditChange(const AView: TOrganizationView; const AAction: string;
      const AAccess: TOrganizationAccess);
    function FindView(const AKind: TOrganizationKind; const AId: string; out AView: TOrganizationView): Boolean;
  public
    // ASecurity: serviço de autenticação da requisição; este serviço passa a ser o dono.
    constructor Create(const AWork: IUnitOfWork; const AGroups: IEconomicGroupRepository;
      const ACompanies: ICompanyRepository; const AEstablishments: IEstablishmentRepository;
      const AAccess: IOrganizationAccess; const AAudit: IAuditLog; ASecurity: TSecurityService);
    destructor Destroy; override;
    function Read(const AToken: string; const AKind: TOrganizationKind; const AId,
      ARequestId, AOrigin: string): TOrganizationView;
    function List(const AToken: string; const AKind: TOrganizationKind;
      const AFilter: TOrganizationFilter; const ARequestId, AOrigin: string): TOrganizationPage;
    function CreateRow(const AToken: string; const AKind: TOrganizationKind;
      const AName, AParentId, ACnpj, ARequestId, AOrigin: string): TOrganizationView;
    function UpdateRow(const AToken: string; const AKind: TOrganizationKind;
      const AId, AName, ACnpj: string; const AActive: Boolean; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string): TOrganizationView;
  end;

  IOrganizationServiceFactory = interface
    ['{8278D936-1B3F-4C76-8E2D-A93EFD4AF93A}']
    // O chamador é dono do serviço devolvido (escopo de uma requisição).
    function CreateOrganizationService: TOrganizationService;
  end;

function OrganizationPermission(const AKind: TOrganizationKind; const AWrite: Boolean): string;

implementation

uses
  RhemAliceFood.Application.Core.Access,
  RhemAliceFood.Application.Core.Errors,
  RhemAliceFood.Domain.Exceptions, RhemAliceFood.Domain.ValueObjects.EntityId,
  RhemAliceFood.Domain.Interfaces.Common, RhemAliceFood.Domain.Entities.EconomicGroup,
  RhemAliceFood.Domain.Entities.Company, RhemAliceFood.Domain.Entities.Establishment;

function OrganizationPermission(const AKind: TOrganizationKind; const AWrite: Boolean): string;
begin
  case AKind of
    okEconomicGroup: Result := 'groups';
    okCompany: Result := 'companies';
    okEstablishment: Result := 'establishments';
  else
    raise EArgumentOutOfRangeException.Create('invalid_organization_kind');
  end;
  if AWrite then
    Result := Result + '.write'
  else
    Result := Result + '.read';
end;

function GroupView(const AGroup: TEconomicGroup): TOrganizationView;
begin
  Result := Default(TOrganizationView);
  Result.Kind := okEconomicGroup;
  Result.Id := AGroup.Id;
  Result.Name := AGroup.Name;
  Result.Active := AGroup.Active;
  Result.Version := AGroup.Version;
  Result.CreatedAt := AGroup.CreatedAt;
  Result.UpdatedAt := AGroup.UpdatedAt;
end;

function CompanyView(const ACompany: TCompany): TOrganizationView;
begin
  Result := Default(TOrganizationView);
  Result.Kind := okCompany;
  Result.Id := ACompany.Id;
  Result.ParentId := ACompany.EconomicGroupId;
  Result.Name := ACompany.Name;
  Result.Active := ACompany.Active;
  Result.Version := ACompany.Version;
  Result.CreatedAt := ACompany.CreatedAt;
  Result.UpdatedAt := ACompany.UpdatedAt;
end;

function EstablishmentView(const AEstablishment: TEstablishment): TOrganizationView;
begin
  Result := Default(TOrganizationView);
  Result.Kind := okEstablishment;
  Result.Id := AEstablishment.Id;
  Result.ParentId := AEstablishment.CompanyId;
  Result.Name := AEstablishment.Name;
  Result.Cnpj := AEstablishment.Cnpj;
  Result.Active := AEstablishment.Active;
  Result.Version := AEstablishment.Version;
  Result.CreatedAt := AEstablishment.CreatedAt;
  Result.UpdatedAt := AEstablishment.UpdatedAt;
end;

{ TOrganizationService }

constructor TOrganizationService.Create(const AWork: IUnitOfWork; const AGroups: IEconomicGroupRepository;
  const ACompanies: ICompanyRepository; const AEstablishments: IEstablishmentRepository;
  const AAccess: IOrganizationAccess; const AAudit: IAuditLog; ASecurity: TSecurityService);
begin
  inherited Create;
  FWork := AWork;
  FGroups := AGroups;
  FCompanies := ACompanies;
  FEstablishments := AEstablishments;
  FAccess := AAccess;
  FAudit := AAudit;
  FSecurity := ASecurity;
end;

destructor TOrganizationService.Destroy;
begin
  FSecurity.Free;
  // Repositórios antes do contexto (FWork), que libera conexão e entidades.
  FGroups := nil;
  FCompanies := nil;
  FEstablishments := nil;
  FAccess := nil;
  FAudit := nil;
  FWork := nil;
  inherited;
end;

procedure TOrganizationService.Fail(const E: Exception);
begin
  if not FWork.IsActive then
    Exit;
  // Negações são auditadas e a auditoria precisa ser gravada.
  if (E is EOrganizationForbidden) or (E is ESessionDenied) then
    FWork.Commit
  else
    FWork.Rollback;
end;

function TOrganizationService.BeginCall(const AToken: string; const AKind: TOrganizationKind;
  const AWrite: Boolean; const ARequestId, AOrigin: string): TOrganizationAccess;
var
  Identity: TSessionIdentity;
begin
  Identity := FSecurity.Authenticate(AToken, AOrigin, ARequestId);
  FWork.BeginTransaction;
  try
    Result := FAccess.Authorize(Identity, OrganizationPermission(AKind, AWrite), ARequestId, AOrigin);
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

procedure TOrganizationService.AuditChange(const AView: TOrganizationView; const AAction: string;
  const AAccess: TOrganizationAccess);
var
  Entry: TAuditEntry;
begin
  Entry := Default(TAuditEntry);
  Entry.Action := OrganizationPermission(AView.Kind, True) + '.' + AAction;
  Entry.ActorId := AAccess.Identity.UserId;
  if AView.Kind = okCompany then
    Entry.CompanyId := AView.Id;
  if AView.Kind = okEstablishment then
  begin
    Entry.CompanyId := AView.ParentId;
    Entry.EstablishmentId := AView.Id;
  end;
  Entry.ResourceId := AView.Id;
  Entry.RequestId := AAccess.RequestId;
  Entry.Origin := AAccess.Origin;
  Entry.At := AAccess.At;
  FAudit.Success(Entry);
end;

function TOrganizationService.FindView(const AKind: TOrganizationKind; const AId: string;
  out AView: TOrganizationView): Boolean;
var
  Group: TEconomicGroup;
  Company: TCompany;
  Establishment: TEstablishment;
begin
  Result := False;
  case AKind of
    okEconomicGroup:
      begin
        Group := FGroups.FindById(AId);
        Result := Assigned(Group);
        if Result then AView := GroupView(Group);
      end;
    okCompany:
      begin
        Company := FCompanies.FindById(AId);
        Result := Assigned(Company);
        if Result then AView := CompanyView(Company);
      end;
    okEstablishment:
      begin
        Establishment := FEstablishments.FindById(AId);
        Result := Assigned(Establishment);
        if Result then AView := EstablishmentView(Establishment);
      end;
  end;
end;

function TOrganizationService.Read(const AToken: string; const AKind: TOrganizationKind;
  const AId, ARequestId, AOrigin: string): TOrganizationView;
begin
  BeginCall(AToken, AKind, False, ARequestId, AOrigin);
  try
    if not FindView(AKind, TEntityId.Normalize(AId), Result) then
      raise EOrganizationNotFound.Create('not_found');
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TOrganizationService.List(const AToken: string; const AKind: TOrganizationKind;
  const AFilter: TOrganizationFilter; const ARequestId, AOrigin: string): TOrganizationPage;
var
  Query: TListQuery;
  Groups: TListResult<TEconomicGroup>;
  Companies: TListResult<TCompany>;
  Establishments: TListResult<TEstablishment>;
  I: Integer;
begin
  BeginCall(AToken, AKind, False, ARequestId, AOrigin);
  try
    if (AFilter.Page < 1) or (AFilter.PageSize < 1) or (AFilter.PageSize > 100) or
      (AFilter.Active < -1) or (AFilter.Active > 1) or (Length(AFilter.Query) > 120) then
      raise EDomainValidation.Create('invalid_filter');
    Query.Page := AFilter.Page;
    Query.PageSize := AFilter.PageSize;
    Query.Active := AFilter.Active;
    Query.Search := AFilter.Query;
    Query.ParentId := '';
    if AFilter.ParentId <> '' then
      Query.ParentId := TEntityId.Normalize(AFilter.ParentId);
    if (AKind = okEconomicGroup) and (Query.ParentId <> '') then
      raise EDomainValidation.Create('group_has_no_parent');

    Result.Page := AFilter.Page;
    Result.PageSize := AFilter.PageSize;
    case AKind of
      okEconomicGroup:
        begin
          Groups := FGroups.List(Query);
          Result.Total := Groups.Total;
          SetLength(Result.Items, Length(Groups.Items));
          for I := 0 to High(Groups.Items) do Result.Items[I] := GroupView(Groups.Items[I]);
        end;
      okCompany:
        begin
          Companies := FCompanies.List(Query);
          Result.Total := Companies.Total;
          SetLength(Result.Items, Length(Companies.Items));
          for I := 0 to High(Companies.Items) do Result.Items[I] := CompanyView(Companies.Items[I]);
        end;
      okEstablishment:
        begin
          Establishments := FEstablishments.List(Query);
          Result.Total := Establishments.Total;
          SetLength(Result.Items, Length(Establishments.Items));
          for I := 0 to High(Establishments.Items) do
            Result.Items[I] := EstablishmentView(Establishments.Items[I]);
        end;
    end;
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TOrganizationService.CreateRow(const AToken: string; const AKind: TOrganizationKind;
  const AName, AParentId, ACnpj, ARequestId, AOrigin: string): TOrganizationView;
var
  Access: TOrganizationAccess;
  Group: TEconomicGroup;
  Company: TCompany;
  Establishment: TEstablishment;
begin
  Access := BeginCall(AToken, AKind, True, ARequestId, AOrigin);
  try
    case AKind of
      okEconomicGroup:
        begin
          if Trim(AParentId) <> '' then raise EDomainValidation.Create('group_has_no_parent');
          Group := FGroups.New;
          Group.Define(AName);
          if Trim(ACnpj) <> '' then raise EDomainValidation.Create('cnpj_belongs_to_establishment');
          FGroups.Add(Group);
          Result := GroupView(Group);
        end;
      okCompany:
        begin
          Company := FCompanies.New;
          Company.Define(AParentId, AName);
          if Trim(ACnpj) <> '' then raise EDomainValidation.Create('cnpj_belongs_to_establishment');
          FCompanies.Add(Company);
          Result := CompanyView(Company);
        end;
      okEstablishment:
        begin
          Establishment := FEstablishments.New;
          Establishment.Define(AParentId, AName, ACnpj);
          FEstablishments.Add(Establishment);
          Result := EstablishmentView(Establishment);
        end;
    end;
    AuditChange(Result, 'create', Access);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TOrganizationService.UpdateRow(const AToken: string; const AKind: TOrganizationKind;
  const AId, AName, ACnpj: string; const AActive: Boolean; const AExpectedVersion: Integer;
  const ARequestId, AOrigin: string): TOrganizationView;
var
  Access: TOrganizationAccess;
  Id: string;
  Group: TEconomicGroup;
  Company: TCompany;
  Establishment: TEstablishment;
begin
  Access := BeginCall(AToken, AKind, True, ARequestId, AOrigin);
  try
    Id := TEntityId.Normalize(AId);
    case AKind of
      okEconomicGroup:
        begin
          Group := FGroups.FindById(Id);
          if not Assigned(Group) then raise EOrganizationNotFound.Create('not_found');
          Group.Change(AName, AActive, AExpectedVersion);
          if Trim(ACnpj) <> '' then raise EDomainValidation.Create('cnpj_belongs_to_establishment');
          FGroups.Update(Group);
          Result := GroupView(Group);
        end;
      okCompany:
        begin
          Company := FCompanies.FindById(Id);
          if not Assigned(Company) then raise EOrganizationNotFound.Create('not_found');
          Company.Change(AName, AActive, AExpectedVersion);
          if Trim(ACnpj) <> '' then raise EDomainValidation.Create('cnpj_belongs_to_establishment');
          FCompanies.Update(Company);
          Result := CompanyView(Company);
        end;
      okEstablishment:
        begin
          Establishment := FEstablishments.FindById(Id);
          if not Assigned(Establishment) then raise EOrganizationNotFound.Create('not_found');
          Establishment.Change(AName, ACnpj, AActive, AExpectedVersion);
          FEstablishments.Update(Establishment);
          Result := EstablishmentView(Establishment);
        end;
    end;
    AuditChange(Result, 'update', Access);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

end.
