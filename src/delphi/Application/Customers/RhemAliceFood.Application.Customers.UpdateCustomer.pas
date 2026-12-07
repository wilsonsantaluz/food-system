unit RhemAliceFood.Application.Customers.UpdateCustomer;

// Caso de uso: alteração de cliente com concorrência otimista; substitui todos os campos.

interface

uses
  RhemAliceFood.Application.Customers.RegistryUseCase, RhemAliceFood.Domain.Customers.Customer;

type
  TUpdateCustomer = class(TRegistryUseCase)
  public
    function Execute(const AToken, ACompanyId, AId: string; const AInput: TCustomer;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TCustomer;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TUpdateCustomer.Execute(const AToken, ACompanyId, AId: string; const AInput: TCustomer;
  const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TCustomer;
var
  Input, Previous, Saved: TCustomer;
begin
  Input := AInput;
  Run(AToken, ACompanyId, 'customers.write', ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      if not FRegistry.FindCustomer(AContext.Scope.CompanyId, RecordId(AId), Previous) then
        raise ERecordNotFound.Create('not_found');
      if AExpectedVersion <> Previous.Version then
        raise ERecordConflict.Create('version_conflict');
      ValidateCustomer(Input);
      Input.Id := Previous.Id;
      Input.CompanyId := Previous.CompanyId;
      if not FRegistry.UpdateCustomer(Input, AExpectedVersion) then
        raise ERecordConflict.Create('version_conflict');
      Audit('customers.update', Input.Id, AContext);
      if not FRegistry.FindCustomer(Input.CompanyId, Input.Id, Saved) then
        raise ERecordNotFound.Create('updated_row_not_readable');
    end);
  Result := Saved;
end;

end.
