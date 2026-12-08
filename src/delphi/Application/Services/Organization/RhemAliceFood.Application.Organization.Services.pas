unit RhemAliceFood.Application.Organization.Services;

// Fluxo comum: autenticar -> transação -> autorizar -> executar -> commit. Negação de acesso
// confirma a transação para persistir a auditoria; qualquer outro erro desfaz tudo.

interface

uses
  System.SysUtils,
  RhemAliceFood.Application.Core.Access,
  RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Audit.Ports,
  RhemAliceFood.Application.Organization.Types,
  RhemAliceFood.Application.Organization.Ports,
  RhemAliceFood.Domain.Organization.EconomicGroupRepository,
  RhemAliceFood.Domain.Organization.CompanyRepository,
  RhemAliceFood.Domain.Organization.EstablishmentRepository,
  RhemAliceFood.Application.Core.Service;

type
  TOrganizationService = class
  strict private
    FWork: IUnitOfWork;
    FAccess: IOrganizationAccess;
    FAudit: IAuditLog;
    FSessions: ISessionAuthenticator;
    FGroups: IEconomicGroupRepository;
    FCompanies: ICompanyRepository;
    FEstablishments: IEstablishmentRepository;
    procedure Run(const AToken: string; const AKind: TOrganizationKind; const AWrite: Boolean;
      const ARequestId, AOrigin: string; const AAction: TProc<TOrganizationAccess>);
    procedure AuditChange(const AView: TOrganizationView; const AAction: string;
      const AAccess: TOrganizationAccess);
    function FindView(const AKind: TOrganizationKind; const AId: string; out AView: TOrganizationView): Boolean;
  public
    constructor Create(const AWork: IUnitOfWork; const AGroups: IEconomicGroupRepository;
      const ACompanies: ICompanyRepository; const AEstablishments: IEstablishmentRepository;
      const AAccess: IOrganizationAccess; const AAudit: IAuditLog; const ASessions: ISessionAuthenticator);
    destructor Destroy; override;
    function CreateOrganization(const ACaller: TCaller; const AKind: TOrganizationKind; const AName: string; const AParentId: string; const ACnpj: string): TOrganizationView;
    function GetOrganization(const ACaller: TCaller; const AKind: TOrganizationKind; const AId: string): TOrganizationView;
    function ListOrganizations(const ACaller: TCaller; const AKind: TOrganizationKind; const AFilter: TOrganizationFilter): TOrganizationPage;
    function UpdateOrganization(const ACaller: TCaller; const AKind: TOrganizationKind; const AId: string; const AName: string; const ACnpj: string; const AActive: Boolean; const AExpectedVersion: Integer): TOrganizationView;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors,
  RhemAliceFood.Application.Organization.Views,
  RhemAliceFood.Domain.Organization.EconomicGroup,
  RhemAliceFood.Domain.Organization.Company,
  RhemAliceFood.Domain.Organization.Establishment,
  RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.EntityId,
  RhemAliceFood.Domain.Core.Repositories;

constructor TOrganizationService.Create(const AWork: IUnitOfWork; const AGroups: IEconomicGroupRepository;
  const ACompanies: ICompanyRepository; const AEstablishments: IEstablishmentRepository;
  const AAccess: IOrganizationAccess; const AAudit: IAuditLog; const ASessions: ISessionAuthenticator);
begin
  inherited Create;
  FWork := AWork;
  FGroups := AGroups;
  FCompanies := ACompanies;
  FEstablishments := AEstablishments;
  FAccess := AAccess;
  FAudit := AAudit;
  FSessions := ASessions;
end;

destructor TOrganizationService.Destroy;
begin
  FSessions := nil;
  // Repositórios antes do contexto (FWork), que libera conexão e entidades.
  FGroups := nil;
  FCompanies := nil;
  FEstablishments := nil;
  FAccess := nil;
  FAudit := nil;
  FWork := nil;
  inherited;
end;

procedure TOrganizationService.Run(const AToken: string; const AKind: TOrganizationKind; const AWrite: Boolean;
  const ARequestId, AOrigin: string; const AAction: TProc<TOrganizationAccess>);
var
  Identity: TSessionIdentity;
begin
  Identity := FSessions.Authenticate(AToken, AOrigin, ARequestId);
  FWork.BeginTransaction;
  try
    AAction(FAccess.Authorize(Identity, OrganizationPermission(AKind, AWrite), ARequestId, AOrigin));
    FWork.Commit;
  except
    on E: Exception do
    begin
      if FWork.IsActive then
        if (E is EOrganizationForbidden) or (E is ESessionDenied) then
          FWork.Commit
        else
          FWork.Rollback;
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

function TOrganizationService.CreateOrganization(const ACaller: TCaller; const AKind: TOrganizationKind; const AName: string; const AParentId: string; const ACnpj: string): TOrganizationView;
var
  View: TOrganizationView;
begin
  Run(ACaller.Token, AKind, True, ACaller.RequestId, ACaller.Origin,
    procedure(AAccess: TOrganizationAccess)
    var
      Group: TEconomicGroup;
      Company: TCompany;
      Establishment: TEstablishment;
    begin
      case AKind of
        okEconomicGroup:
          begin
            if Trim(AParentId) <> '' then raise EDomainValidation.Create('group_has_no_parent');
            Group := FGroups.New;
            Group.Define(AName);
            if Trim(ACnpj) <> '' then raise EDomainValidation.Create('cnpj_belongs_to_establishment');
            FGroups.Add(Group);
            View := GroupView(Group);
          end;
        okCompany:
          begin
            Company := FCompanies.New;
            Company.Define(AParentId, AName);
            if Trim(ACnpj) <> '' then raise EDomainValidation.Create('cnpj_belongs_to_establishment');
            FCompanies.Add(Company);
            View := CompanyView(Company);
          end;
        okEstablishment:
          begin
            Establishment := FEstablishments.New;
            Establishment.Define(AParentId, AName, ACnpj);
            FEstablishments.Add(Establishment);
            View := EstablishmentView(Establishment);
          end;
      end;
      AuditChange(View, 'create', AAccess);
    end);
  Result := View;
end;

function TOrganizationService.GetOrganization(const ACaller: TCaller; const AKind: TOrganizationKind; const AId: string): TOrganizationView;
var
  View: TOrganizationView;
begin
  Run(ACaller.Token, AKind, False, ACaller.RequestId, ACaller.Origin,
    procedure(AAccess: TOrganizationAccess)
    begin
      if not FindView(AKind, TEntityId.Normalize(AId), View) then
        raise EOrganizationNotFound.Create('not_found');
    end);
  Result := View;
end;

function TOrganizationService.ListOrganizations(const ACaller: TCaller; const AKind: TOrganizationKind; const AFilter: TOrganizationFilter): TOrganizationPage;
var
  Page: TOrganizationPage;
begin
  Run(ACaller.Token, AKind, False, ACaller.RequestId, ACaller.Origin,
    procedure(AAccess: TOrganizationAccess)
    var
      Query: TListQuery;
      Groups: TListResult<TEconomicGroup>;
      Companies: TListResult<TCompany>;
      Establishments: TListResult<TEstablishment>;
      I: Integer;
    begin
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

      Page.Page := AFilter.Page;
      Page.PageSize := AFilter.PageSize;
      case AKind of
        okEconomicGroup:
          begin
            Groups := FGroups.List(Query);
            Page.Total := Groups.Total;
            SetLength(Page.Items, Length(Groups.Items));
            for I := 0 to High(Groups.Items) do Page.Items[I] := GroupView(Groups.Items[I]);
          end;
        okCompany:
          begin
            Companies := FCompanies.List(Query);
            Page.Total := Companies.Total;
            SetLength(Page.Items, Length(Companies.Items));
            for I := 0 to High(Companies.Items) do Page.Items[I] := CompanyView(Companies.Items[I]);
          end;
        okEstablishment:
          begin
            Establishments := FEstablishments.List(Query);
            Page.Total := Establishments.Total;
            SetLength(Page.Items, Length(Establishments.Items));
            for I := 0 to High(Establishments.Items) do
              Page.Items[I] := EstablishmentView(Establishments.Items[I]);
          end;
      end;
    end);
  Result := Page;
end;

function TOrganizationService.UpdateOrganization(const ACaller: TCaller; const AKind: TOrganizationKind; const AId: string; const AName: string; const ACnpj: string; const AActive: Boolean; const AExpectedVersion: Integer): TOrganizationView;
var
  View: TOrganizationView;
begin
  Run(ACaller.Token, AKind, True, ACaller.RequestId, ACaller.Origin,
    procedure(AAccess: TOrganizationAccess)
    var
      Id: string;
      Group: TEconomicGroup;
      Company: TCompany;
      Establishment: TEstablishment;
    begin
      Id := TEntityId.Normalize(AId);
      case AKind of
        okEconomicGroup:
          begin
            Group := FGroups.FindById(Id);
            if not Assigned(Group) then raise EOrganizationNotFound.Create('not_found');
            Group.Change(AName, AActive, AExpectedVersion);
            if Trim(ACnpj) <> '' then raise EDomainValidation.Create('cnpj_belongs_to_establishment');
            FGroups.Update(Group);
            View := GroupView(Group);
          end;
        okCompany:
          begin
            Company := FCompanies.FindById(Id);
            if not Assigned(Company) then raise EOrganizationNotFound.Create('not_found');
            Company.Change(AName, AActive, AExpectedVersion);
            if Trim(ACnpj) <> '' then raise EDomainValidation.Create('cnpj_belongs_to_establishment');
            FCompanies.Update(Company);
            View := CompanyView(Company);
          end;
        okEstablishment:
          begin
            Establishment := FEstablishments.FindById(Id);
            if not Assigned(Establishment) then raise EOrganizationNotFound.Create('not_found');
            Establishment.Change(AName, ACnpj, AActive, AExpectedVersion);
            FEstablishments.Update(Establishment);
            View := EstablishmentView(Establishment);
          end;
      end;
      AuditChange(View, 'update', AAccess);
    end);
  Result := View;
end;

end.
