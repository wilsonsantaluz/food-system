unit RhemAliceFood.Application.Customers.CreateCustomer;

// Caso de uso: inclusão de cliente.

interface

uses
  RhemAliceFood.Application.Customers.RegistryUseCase, RhemAliceFood.Domain.Customers.Customer;

type
  TCreateCustomer = class(TRegistryUseCase)
  public
    function Execute(const AToken, ACompanyId: string; const AInput: TCustomer;
      const ARequestId, AOrigin: string): TCustomer;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TCreateCustomer.Execute(const AToken, ACompanyId: string; const AInput: TCustomer;
  const ARequestId, AOrigin: string): TCustomer;
var
  Input, Saved: TCustomer;
begin
  Input := AInput;
  Run(AToken, ACompanyId, 'customers.write', ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      ValidateCustomer(Input);
      Input.Id := NewId;
      Input.CompanyId := AContext.Scope.CompanyId;
      Input.Version := 1;
      FRegistry.InsertCustomer(Input);
      Audit('customers.create', Input.Id, AContext);
      if not FRegistry.FindCustomer(Input.CompanyId, Input.Id, Saved) then
        raise ERecordNotFound.Create('created_row_not_readable');
    end);
  Result := Saved;
end;

end.
