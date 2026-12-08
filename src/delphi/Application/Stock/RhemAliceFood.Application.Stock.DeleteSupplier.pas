unit RhemAliceFood.Application.Stock.DeleteSupplier;

// Caso de uso: exclusão definitiva de fornecedor.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.Supplier,
  RhemAliceFood.Application.Stock.SupplierPorts;

type
  TDeleteSupplier = class(TSupplierUseCase)
  public
    procedure Execute(const AToken, ACompanyId, AId: string; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string);
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

procedure TDeleteSupplier.Execute(const AToken, ACompanyId, AId: string; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string);
begin
  RunCompany(AToken, ACompanyId, 'suppliers.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    var
      Current: TSupplier;
    begin
      if not FRepository.Find(AContext.Scope.CompanyId, '', RecordId(AId), Current) then
        raise ERecordNotFound.Create('not_found');
      if (AExpectedVersion > 0) and (AExpectedVersion <> Current.Version) then
        raise ERecordConflict.Create('version_conflict');
      if not FRepository.Delete(AContext.Scope.CompanyId, '', Current.Id) then
        raise ERecordNotFound.Create('not_found');
      Audit('suppliers.delete', Current.Id, AContext);
    end);
end;

end.
