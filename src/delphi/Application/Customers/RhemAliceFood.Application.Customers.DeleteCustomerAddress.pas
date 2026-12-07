unit RhemAliceFood.Application.Customers.DeleteCustomerAddress;

// Caso de uso: exclusão definitiva de endereço do cliente sem dependências.

interface

uses
  RhemAliceFood.Application.Customers.RegistryUseCase, System.SysUtils;

type
  TDeleteCustomerAddress = class(TRegistryUseCase)
  public
    procedure Execute(const AToken, ACompanyId, AId: string; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string);
  end;

implementation

uses
  RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors,
  RhemAliceFood.Domain.Customers.Customer;

procedure TDeleteCustomerAddress.Execute(const AToken, ACompanyId, AId: string; const AExpectedVersion: Integer;
  const ARequestId, AOrigin: string);
begin
  Run(AToken, ACompanyId, 'customers.write', ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    var
      Found: TCustomerAddress;
    begin
      if not FRegistry.FindAddress(AContext.Scope.CompanyId, RecordId(AId), Found) then
        raise ERecordNotFound.Create('not_found');
      if (AExpectedVersion > 0) and (AExpectedVersion <> Found.Version) then
        raise ERecordConflict.Create('version_conflict');
      if not FRegistry.DeleteAddress(Found.CompanyId, Found.Id) then
        raise ERecordNotFound.Create('not_found');
      Audit('customer-addresses.delete', Found.Id, AContext);
    end);
end;

end.
