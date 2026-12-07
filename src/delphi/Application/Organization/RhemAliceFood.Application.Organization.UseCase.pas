unit RhemAliceFood.Application.Organization.UseCase;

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
  RhemAliceFood.Domain.Organization.EstablishmentRepository;

type
  TOrganizationUseCase = class
  private
    FWork: IUnitOfWork;
    FAccess: IOrganizationAccess;
    FAudit: IAuditLog;
    FSessions: ISessionAuthenticator;
  protected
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
      const AAccess: IOrganizationAccess; const AAudit: IAuditLog; const ASessions: ISessionAuthenticator); virtual;
    destructor Destroy; override;
  end;

  TOrganizationUseCaseClass = class of TOrganizationUseCase;

implementation

uses
  RhemAliceFood.Application.Core.Errors,
  RhemAliceFood.Application.Organization.Views,
  RhemAliceFood.Domain.Organization.EconomicGroup,
  RhemAliceFood.Domain.Organization.Company,
  RhemAliceFood.Domain.Organization.Establishment;

constructor TOrganizationUseCase.Create(const AWork: IUnitOfWork; const AGroups: IEconomicGroupRepository;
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

destructor TOrganizationUseCase.Destroy;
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

procedure TOrganizationUseCase.Run(const AToken: string; const AKind: TOrganizationKind; const AWrite: Boolean;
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

procedure TOrganizationUseCase.AuditChange(const AView: TOrganizationView; const AAction: string;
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

function TOrganizationUseCase.FindView(const AKind: TOrganizationKind; const AId: string;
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

end.
