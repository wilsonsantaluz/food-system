unit RhemAliceFood.Application.Customers.ListCustomers;

// Caso de uso: consulta paginada de cliente.

interface

uses
  RhemAliceFood.Application.Customers.RegistryUseCase, RhemAliceFood.Domain.Customers.Registry;

type
  TListCustomers = class(TRegistryUseCase)
  public
    function Execute(const AToken, ACompanyId: string; const AQuery: TRegistryQuery;
      const ARequestId, AOrigin: string): TCustomerList;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TListCustomers.Execute(const AToken, ACompanyId: string; const AQuery: TRegistryQuery;
  const ARequestId, AOrigin: string): TCustomerList;
var
  Found: TCustomerList;
begin
  CheckQuery(AQuery, ['name', 'phone', 'phone2', 'document', 'email', 'note', 'credit_limit_cents']);
  Run(AToken, ACompanyId, 'customers.read', ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      Found := FRegistry.ListCustomers(AContext.Scope.CompanyId, AQuery);
    end);
  Result := Found;
end;

end.
