unit RhemAliceFood.Application.Customers.GetCustomer;

// Caso de uso: leitura de cliente; o de outra empresa responde como inexistente.

interface

uses
  RhemAliceFood.Application.Customers.RegistryUseCase, RhemAliceFood.Domain.Customers.Customer;

type
  TGetCustomer = class(TRegistryUseCase)
  public
    function Execute(const AToken, ACompanyId, AId, ARequestId, AOrigin: string): TCustomer;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TGetCustomer.Execute(const AToken, ACompanyId, AId, ARequestId, AOrigin: string): TCustomer;
var
  Found: TCustomer;
begin
  Run(AToken, ACompanyId, 'customers.read', ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      if not FRegistry.FindCustomer(AContext.Scope.CompanyId, RecordId(AId), Found) then
        raise ERecordNotFound.Create('not_found');
    end);
  Result := Found;
end;

end.
