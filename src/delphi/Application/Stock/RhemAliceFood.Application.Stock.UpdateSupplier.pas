unit RhemAliceFood.Application.Stock.UpdateSupplier;

// Caso de uso: alteração de fornecedor com concorrência otimista; substitui todos os campos.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.Supplier,
  RhemAliceFood.Application.Stock.SupplierPorts;

type
  TUpdateSupplier = class(TSupplierUseCase)
  public
    function Execute(const AToken, ACompanyId, AId: string; const AInput: TSupplier;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TSupplier;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TUpdateSupplier.Execute(const AToken, ACompanyId, AId: string; const AInput: TSupplier;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TSupplier;
var
  Input, Previous, Saved: TSupplier;
begin
  Input := AInput;
  RunCompany(AToken, ACompanyId, 'suppliers.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      if not FRepository.Find(AContext.Scope.CompanyId, '', RecordId(AId), Previous) then
        raise ERecordNotFound.Create('not_found');
      if AExpectedVersion <> Previous.Version then
        raise ERecordConflict.Create('version_conflict');
      ValidateSupplier(Input);
      Input.Id := Previous.Id;
      Input.CompanyId := Previous.CompanyId;
      if not FRepository.Update(Input, AExpectedVersion) then
        raise ERecordConflict.Create('version_conflict');
      Audit('suppliers.update', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, '', Input.Id, Saved) then
        raise ERecordNotFound.Create('updated_row_not_readable');
    end);
  Result := Saved;
end;

end.
