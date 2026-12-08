unit RhemAliceFood.Application.Customers.CreateCustomerAddress;

// Caso de uso: inclusão de endereço do cliente.

interface

uses
  RhemAliceFood.Application.Customers.RegistryUseCase, RhemAliceFood.Domain.Customers.Customer;

type
  TCreateCustomerAddress = class(TRegistryUseCase)
  public
    function Execute(const AToken, ACompanyId: string; const AInput: TCustomerAddress;
      const ARequestId, AOrigin: string): TCustomerAddress;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors, RhemAliceFood.Domain.Core.Exceptions;

function TCreateCustomerAddress.Execute(const AToken, ACompanyId: string; const AInput: TCustomerAddress;
  const ARequestId, AOrigin: string): TCustomerAddress;
var
  Input, Saved: TCustomerAddress;
  Owner: TCustomer;
begin
  Input := AInput;
  Run(AToken, ACompanyId, 'customers.write', ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      ValidateCustomerAddress(Input);
      Input.Id := NewId;
      Input.CompanyId := AContext.Scope.CompanyId;
      Input.Version := 1;
      if not FRegistry.FindCustomer(AContext.Scope.CompanyId, Input.CustomerId, Owner) then
        raise EDomainValidation.Create('invalid_reference:customer_id');
      if not Owner.Active then
        raise EDomainValidation.Create('inactive_reference:customer_id');
      FRegistry.InsertAddress(Input);
      Audit('customer-addresses.create', Input.Id, AContext);
      if not FRegistry.FindAddress(Input.CompanyId, Input.Id, Saved) then
        raise ERecordNotFound.Create('created_row_not_readable');
    end);
  Result := Saved;
end;

end.
