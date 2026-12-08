unit RhemAliceFood.Application.Catalog.UpdateProductFiscal;

// Caso de uso: alteração de dados fiscais do produto com concorrência otimista; substitui todos os campos.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.ProductFiscal,
  RhemAliceFood.Application.Catalog.ProductFiscalPorts;

type
  TUpdateProductFiscal = class(TProductFiscalUseCase)
  public
    function Execute(const AToken, ACompanyId, AId: string; const AInput: TProductFiscal;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TProductFiscal;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TUpdateProductFiscal.Execute(const AToken, ACompanyId, AId: string; const AInput: TProductFiscal;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TProductFiscal;
var
  Input, Previous, Saved: TProductFiscal;
begin
  Input := AInput;
  RunCompany(AToken, ACompanyId, 'catalog.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      if not FRepository.Find(AContext.Scope.CompanyId, '', RecordId(AId), Previous) then
        raise ERecordNotFound.Create('not_found');
      if AExpectedVersion <> Previous.Version then
        raise ERecordConflict.Create('version_conflict');
      ValidateProductFiscal(Input);
      Input.Id := Previous.Id;
      Input.CompanyId := Previous.CompanyId;
      CheckReferences(Input, Previous, False);
      if not FRepository.Update(Input, AExpectedVersion) then
        raise ERecordConflict.Create('version_conflict');
      Audit('product-fiscal.update', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, '', Input.Id, Saved) then
        raise ERecordNotFound.Create('updated_row_not_readable');
    end);
  Result := Saved;
end;

end.
