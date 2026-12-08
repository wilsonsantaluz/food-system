unit RhemAliceFood.Application.Catalog.UpdateProduct;

// Caso de uso: alteração de produto com concorrência otimista; substitui todos os campos.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.Product,
  RhemAliceFood.Application.Catalog.ProductPorts;

type
  TUpdateProduct = class(TProductUseCase)
  public
    function Execute(const AToken, ACompanyId, AId: string; const AInput: TProduct;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TProduct;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TUpdateProduct.Execute(const AToken, ACompanyId, AId: string; const AInput: TProduct;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TProduct;
var
  Input, Previous, Saved: TProduct;
begin
  Input := AInput;
  RunCompany(AToken, ACompanyId, 'catalog.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      if not FRepository.Find(AContext.Scope.CompanyId, '', RecordId(AId), Previous) then
        raise ERecordNotFound.Create('not_found');
      if AExpectedVersion <> Previous.Version then
        raise ERecordConflict.Create('version_conflict');
      ValidateProduct(Input);
      Input.Id := Previous.Id;
      Input.CompanyId := Previous.CompanyId;
      CheckReferences(Input, Previous, False);
      if not FRepository.Update(Input, AExpectedVersion) then
        raise ERecordConflict.Create('version_conflict');
      Audit('products.update', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, '', Input.Id, Saved) then
        raise ERecordNotFound.Create('updated_row_not_readable');
    end);
  Result := Saved;
end;

end.
