unit RhemAliceFood.Application.Customers.GetCustomerAccount;

// Caso de uso: extrato do cliente (limite, saldo e últimos lançamentos).

interface

uses
  RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Customers.Types, RhemAliceFood.Application.Customers.Ports,
  RhemAliceFood.Domain.Customers.Repository;

type
  TGetCustomerAccount = class
  private
    FWork: IUnitOfWork;
    FRepository: ICustomerRepository;
    FScope: ICustomerScope;
    FAuthorizer: IAuthorizer;
    FSessions: ISessionAuthenticator;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: ICustomerRepository;
      const AScope: ICustomerScope; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
    function Execute(const AToken, ACompanyId, ACustomerId: string; const ALimit: Integer;
      const ARequestId, AOrigin: string): TCustomerAccount;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Errors, RhemAliceFood.Application.Core.Transactions,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Core.Formats;

constructor TGetCustomerAccount.Create(const AWork: IUnitOfWork; const ARepository: ICustomerRepository;
  const AScope: ICustomerScope; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create;
  FWork := AWork;
  FRepository := ARepository;
  FScope := AScope;
  FAuthorizer := AAuthorizer;
  FSessions := ASessions;
end;

function TGetCustomerAccount.Execute(const AToken, ACompanyId, ACustomerId: string; const ALimit: Integer;
  const ARequestId, AOrigin: string): TCustomerAccount;
var
  Identity: TSessionIdentity;
  Scope: TRecordScope;
  CustomerId: string;
begin
  if (ALimit < 1) or (ALimit > 200) then
    raise EDomainValidation.Create('invalid_filter');
  Identity := FSessions.Authenticate(AToken, AOrigin, ARequestId);
  FWork.BeginTransaction;
  try
    Scope.CompanyId := LowerCase(ACompanyId);
    Scope.EstablishmentId := '';
    if not IsCanonicalId(Scope.CompanyId) or not FScope.CompanyExists(Scope.CompanyId) then
      raise ERecordNotFound.Create('scope_not_found');
    // Quem está vinculado a uma filial também consulta (o cliente é da empresa).
    FAuthorizer.Demand(Identity, 'customers.read', Scope, True, ARequestId, AOrigin);
    CustomerId := LowerCase(ACustomerId);
    if not IsCanonicalId(CustomerId) or not FRepository.Find(Scope.CompanyId, CustomerId, Result.Customer) then
      raise ERecordNotFound.Create('not_found');
    Result.Entries := FRepository.Entries(CustomerId, ALimit);
    FWork.Commit;
  except
    on E: Exception do
    begin
      EndFailedTransaction(FWork, E);
      raise;
    end;
  end;
end;

end.
