unit RhemAliceFood.Application.Customers.GetCustomerAddress;

// Caso de uso: leitura de endereço do cliente; o de outra empresa responde como inexistente.

interface

uses
  RhemAliceFood.Application.Customers.RegistryUseCase, RhemAliceFood.Domain.Customers.Customer;

type
  TGetCustomerAddress = class(TRegistryUseCase)
  public
    function Execute(const AToken, ACompanyId, AId, ARequestId, AOrigin: string): TCustomerAddress;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TGetCustomerAddress.Execute(const AToken, ACompanyId, AId, ARequestId, AOrigin: string): TCustomerAddress;
var
  Found: TCustomerAddress;
begin
  Run(AToken, ACompanyId, 'customers.read', ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      if not FRegistry.FindAddress(AContext.Scope.CompanyId, RecordId(AId), Found) then
        raise ERecordNotFound.Create('not_found');
    end);
  Result := Found;
end;

end.
