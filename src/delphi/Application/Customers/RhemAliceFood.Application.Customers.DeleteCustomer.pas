unit RhemAliceFood.Application.Customers.DeleteCustomer;

// Caso de uso: exclusão definitiva de cliente sem dependências.

interface

uses
  RhemAliceFood.Application.Customers.RegistryUseCase, System.SysUtils;

type
  TDeleteCustomer = class(TRegistryUseCase)
  public
    procedure Execute(const AToken, ACompanyId, AId: string; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string);
  end;

implementation

uses
  RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors,
  RhemAliceFood.Domain.Customers.Customer;

procedure TDeleteCustomer.Execute(const AToken, ACompanyId, AId: string; const AExpectedVersion: Integer;
  const ARequestId, AOrigin: string);
begin
  Run(AToken, ACompanyId, 'customers.write', ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    var
      Found: TCustomer;
    begin
      if not FRegistry.FindCustomer(AContext.Scope.CompanyId, RecordId(AId), Found) then
        raise ERecordNotFound.Create('not_found');
      if (AExpectedVersion > 0) and (AExpectedVersion <> Found.Version) then
        raise ERecordConflict.Create('version_conflict');
      if not FRegistry.DeleteCustomer(Found.CompanyId, Found.Id) then
        raise ERecordNotFound.Create('not_found');
      Audit('customers.delete', Found.Id, AContext);
    end);
end;

end.
