unit RhemAliceFood.Application.Core.ScopedUseCase;

// Fluxo comum: autenticar -> transação -> escopo resolvido no servidor -> autorizar -> executar ->
// commit. TRepository é a porta de persistência da feature.

interface

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Domain.Core.Listing;

type
  TScopedUseCase<TRepository: IInterface> = class
  private
    FWork: IUnitOfWork;
    FDirectory: IScopeDirectory;
    FAuthorizer: IAuthorizer;
    FSessions: ISessionAuthenticator;
    procedure Run(const AToken, ACompanyId, AEstablishmentId, APermission: string; const ABranchRead: Boolean;
      const ARequestId, AOrigin: string; const AAction: TProc<TAccessContext>);
  protected
    FRepository: TRepository;
    // ABranchRead: quem está vinculado a uma filial consulta o que é da empresa.
    procedure RunCompany(const AToken, ACompanyId, APermission: string; const ABranchRead: Boolean;
      const ARequestId, AOrigin: string; const AAction: TProc<TAccessContext>);
    procedure RunEstablishment(const AToken, AEstablishmentId, APermission: string; const ABranchRead: Boolean;
      const ARequestId, AOrigin: string; const AAction: TProc<TAccessContext>);
    procedure Audit(const AAction, AId: string; const AContext: TAccessContext);
    // Id normalizado; ERecordNotFound quando não é um UUID.
    class function RecordId(const AId: string): string; static;
    class function NewId: string; static;
    class procedure CheckQuery(const AQuery: TListQuery; const ASortFields: array of string); static;
    // Referência mantida em uma alteração pode estar inativa (permite inativar o pai).
    class procedure CheckTarget(const AState: TReferenceState; const AField: string;
      const AChanged: Boolean); static;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: TRepository; const ADirectory: IScopeDirectory;
      const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator); virtual;
  end;

implementation

uses
  System.StrUtils, RhemAliceFood.Application.Core.Errors, RhemAliceFood.Application.Core.Transactions,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Core.Formats;

constructor TScopedUseCase<TRepository>.Create(const AWork: IUnitOfWork; const ARepository: TRepository;
  const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create;
  FWork := AWork;
  FRepository := ARepository;
  FDirectory := ADirectory;
  FAuthorizer := AAuthorizer;
  FSessions := ASessions;
end;

procedure TScopedUseCase<TRepository>.Run(const AToken, ACompanyId, AEstablishmentId, APermission: string;
  const ABranchRead: Boolean; const ARequestId, AOrigin: string; const AAction: TProc<TAccessContext>);
var
  Identity: TSessionIdentity;
  Scope: TRecordScope;
begin
  Identity := FSessions.Authenticate(AToken, AOrigin, ARequestId);
  FWork.BeginTransaction;
  try
    Scope.CompanyId := LowerCase(ACompanyId);
    Scope.EstablishmentId := LowerCase(AEstablishmentId);
    if Scope.EstablishmentId <> '' then
    begin
      if not IsCanonicalId(Scope.EstablishmentId) or
        not FDirectory.ResolveEstablishment(Scope.EstablishmentId, Scope.CompanyId) then
        raise ERecordNotFound.Create('scope_not_found');
    end
    else if not IsCanonicalId(Scope.CompanyId) or not FDirectory.CompanyExists(Scope.CompanyId) then
      raise ERecordNotFound.Create('scope_not_found');
    AAction(FAuthorizer.Demand(Identity, APermission, Scope, ABranchRead, ARequestId, AOrigin));
    FWork.Commit;
  except
    on E: Exception do
    begin
      EndFailedTransaction(FWork, E);
      raise;
    end;
  end;
end;

procedure TScopedUseCase<TRepository>.RunCompany(const AToken, ACompanyId, APermission: string;
  const ABranchRead: Boolean; const ARequestId, AOrigin: string; const AAction: TProc<TAccessContext>);
begin
  Run(AToken, ACompanyId, '', APermission, ABranchRead, ARequestId, AOrigin, AAction);
end;

procedure TScopedUseCase<TRepository>.RunEstablishment(const AToken, AEstablishmentId, APermission: string;
  const ABranchRead: Boolean; const ARequestId, AOrigin: string; const AAction: TProc<TAccessContext>);
begin
  if AEstablishmentId = '' then
    raise ERecordNotFound.Create('scope_not_found');
  Run(AToken, '', AEstablishmentId, APermission, ABranchRead, ARequestId, AOrigin, AAction);
end;

procedure TScopedUseCase<TRepository>.Audit(const AAction, AId: string; const AContext: TAccessContext);
begin
  FDirectory.Audit(AAction, AId, AContext);
end;

class function TScopedUseCase<TRepository>.RecordId(const AId: string): string;
begin
  Result := LowerCase(AId);
  if not IsCanonicalId(Result) then
    raise ERecordNotFound.Create('not_found');
end;

class function TScopedUseCase<TRepository>.NewId: string;
begin
  Result := LowerCase(Copy(GUIDToString(TGUID.NewGuid), 2, 36));
end;

class procedure TScopedUseCase<TRepository>.CheckQuery(const AQuery: TListQuery;
  const ASortFields: array of string);
begin
  if (AQuery.Page < 1) or (AQuery.Page > 100000) or (AQuery.PageSize < 1) or (AQuery.PageSize > 100) or
    (AQuery.Active < -1) or (AQuery.Active > 1) or (Length(AQuery.Search) > 120) then
    raise EDomainValidation.Create('invalid_filter');
  if (AQuery.SortField <> '') and (AQuery.SortField <> 'active') and
    not MatchStr(AQuery.SortField, ASortFields) then
    raise EDomainValidation.Create('invalid_sort');
end;

class procedure TScopedUseCase<TRepository>.CheckTarget(const AState: TReferenceState; const AField: string;
  const AChanged: Boolean);
begin
  if AState = rfMissing then
    raise EDomainValidation.Create('invalid_reference:' + AField);
  if AChanged and (AState = rfInactive) then
    raise EDomainValidation.Create('inactive_reference:' + AField);
end;

end.
