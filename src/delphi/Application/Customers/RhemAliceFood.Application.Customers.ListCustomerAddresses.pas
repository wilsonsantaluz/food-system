unit RhemAliceFood.Application.Customers.ListCustomerAddresses;

// Caso de uso: consulta paginada de endereço do cliente.

interface

uses
  RhemAliceFood.Application.Customers.RegistryUseCase, RhemAliceFood.Domain.Customers.Registry;

type
  TListCustomerAddresses = class(TRegistryUseCase)
  public
    function Execute(const AToken, ACompanyId: string; const AQuery: TRegistryQuery;
      const ARequestId, AOrigin: string): TAddressList;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TListCustomerAddresses.Execute(const AToken, ACompanyId: string; const AQuery: TRegistryQuery;
  const ARequestId, AOrigin: string): TAddressList;
var
  Found: TAddressList;
begin
  CheckQuery(AQuery, ['customer_id', 'zip_code', 'street', 'number', 'complement', 'district', 'city', 'state', 'reference',
    'is_primary']);
  Run(AToken, ACompanyId, 'customers.read', ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      Found := FRegistry.ListAddresses(AContext.Scope.CompanyId, AQuery);
    end);
  Result := Found;
end;

end.
