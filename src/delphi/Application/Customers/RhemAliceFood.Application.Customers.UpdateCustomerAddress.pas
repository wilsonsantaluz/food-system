unit RhemAliceFood.Application.Customers.UpdateCustomerAddress;

// Caso de uso: alteração de endereço do cliente com concorrência otimista; substitui todos os campos.

interface

uses
  RhemAliceFood.Application.Customers.RegistryUseCase, RhemAliceFood.Domain.Customers.Customer;

type
  TUpdateCustomerAddress = class(TRegistryUseCase)
  public
    function Execute(const AToken, ACompanyId, AId: string; const AInput: TCustomerAddress;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TCustomerAddress;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors, RhemAliceFood.Domain.Core.Exceptions;

function TUpdateCustomerAddress.Execute(const AToken, ACompanyId, AId: string; const AInput: TCustomerAddress;
  const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TCustomerAddress;
var
  Input, Previous, Saved: TCustomerAddress;
  Owner: TCustomer;
begin
  Input := AInput;
  Run(AToken, ACompanyId, 'customers.write', ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      if not FRegistry.FindAddress(AContext.Scope.CompanyId, RecordId(AId), Previous) then
        raise ERecordNotFound.Create('not_found');
      if AExpectedVersion <> Previous.Version then
        raise ERecordConflict.Create('version_conflict');
      ValidateCustomerAddress(Input);
      Input.Id := Previous.Id;
      Input.CompanyId := Previous.CompanyId;
      if not FRegistry.FindCustomer(AContext.Scope.CompanyId, Input.CustomerId, Owner) then
        raise EDomainValidation.Create('invalid_reference:customer_id');
      // Referência mantida não precisa estar ativa (permite inativar o cliente).
      if (Input.CustomerId <> Previous.CustomerId) and not Owner.Active then
        raise EDomainValidation.Create('inactive_reference:customer_id');
      if not FRegistry.UpdateAddress(Input, AExpectedVersion) then
        raise ERecordConflict.Create('version_conflict');
      Audit('customer-addresses.update', Input.Id, AContext);
      if not FRegistry.FindAddress(Input.CompanyId, Input.Id, Saved) then
        raise ERecordNotFound.Create('updated_row_not_readable');
    end);
  Result := Saved;
end;

end.
