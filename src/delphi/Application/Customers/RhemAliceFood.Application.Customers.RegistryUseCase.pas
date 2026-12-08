unit RhemAliceFood.Application.Customers.RegistryUseCase;

// Fluxo comum dos casos de uso do cadastro: autenticar -> transação -> escopo da empresa ->
// autorizar -> executar -> commit. Quem está vinculado a uma filial também mantém clientes.

interface

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Customers.Ports, RhemAliceFood.Domain.Customers.Registry;

type
  TRegistryUseCase = class
  private
    FWork: IUnitOfWork;
    FScope: ICustomerScope;
    FAuthorizer: IAuthorizer;
    FSessions: ISessionAuthenticator;
  protected
    FRegistry: ICustomerRegistry;
    procedure Run(const AToken, ACompanyId, APermission, ARequestId, AOrigin: string;
      const AWork: TProc<TAccessContext>);
    procedure Audit(const AAction, AId: string; const AContext: TAccessContext);
    // Id normalizado; ERecordNotFound quando não é um UUID.
    class function RecordId(const AId: string): string; static;
    class function NewId: string; static;
    class procedure CheckQuery(const AQuery: TRegistryQuery; const ASortFields: array of string); static;
  public
    constructor Create(const AWork: IUnitOfWork; const ARegistry: ICustomerRegistry; const AScope: ICustomerScope;
      const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator); virtual;
  end;

  TRegistryUseCaseClass = class of TRegistryUseCase;

implementation

uses
  System.StrUtils, RhemAliceFood.Application.Core.Errors, RhemAliceFood.Application.Core.Transactions,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Core.Formats;

constructor TRegistryUseCase.Create(const AWork: IUnitOfWork; const ARegistry: ICustomerRegistry;
  const AScope: ICustomerScope; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create;
  FWork := AWork;
  FRegistry := ARegistry;
  FScope := AScope;
  FAuthorizer := AAuthorizer;
  FSessions := ASessions;
end;

procedure TRegistryUseCase.Run(const AToken, ACompanyId, APermission, ARequestId, AOrigin: string;
  const AWork: TProc<TAccessContext>);
var
  Identity: TSessionIdentity;
  Scope: TRecordScope;
begin
  Identity := FSessions.Authenticate(AToken, AOrigin, ARequestId);
  FWork.BeginTransaction;
  try
    Scope.CompanyId := LowerCase(ACompanyId);
    Scope.EstablishmentId := '';
    if not IsCanonicalId(Scope.CompanyId) or not FScope.CompanyExists(Scope.CompanyId) then
      raise ERecordNotFound.Create('scope_not_found');
    AWork(FAuthorizer.Demand(Identity, APermission, Scope, True, ARequestId, AOrigin));
    FWork.Commit;
  except
    on E: Exception do
    begin
      EndFailedTransaction(FWork, E);
      raise;
    end;
  end;
end;

procedure TRegistryUseCase.Audit(const AAction, AId: string; const AContext: TAccessContext);
begin
  FScope.Audit(AAction, AId, AContext);
end;

class function TRegistryUseCase.RecordId(const AId: string): string;
begin
  Result := LowerCase(AId);
  if not IsCanonicalId(Result) then
    raise ERecordNotFound.Create('not_found');
end;

class function TRegistryUseCase.NewId: string;
begin
  Result := LowerCase(Copy(GUIDToString(TGUID.NewGuid), 2, 36));
end;

class procedure TRegistryUseCase.CheckQuery(const AQuery: TRegistryQuery; const ASortFields: array of string);
begin
  if (AQuery.Page < 1) or (AQuery.Page > 100000) or (AQuery.PageSize < 1) or (AQuery.PageSize > 100) or
    (AQuery.Active < -1) or (AQuery.Active > 1) or (Length(AQuery.Search) > 120) then
    raise EDomainValidation.Create('invalid_filter');
  if (AQuery.SortField <> '') and (AQuery.SortField <> 'active') and
    not MatchStr(AQuery.SortField, ASortFields) then
    raise EDomainValidation.Create('invalid_sort');
end;

end.
