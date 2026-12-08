unit RhemAliceFood.Api.Catalog.ProductContracts;

// Formato de transporte de produto.

interface

uses
  System.JSON, RhemAliceFood.Domain.Catalog.Product;

// ARequireActive: alteração (PUT).
function ParseProduct(const ABody: TJSONObject; const ARequireActive: Boolean): TProduct;
function ProductResponse(const AProduct: TProduct): TJSONObject;

implementation

uses
  RhemAliceFood.Api.Core.Resources;

function ParseProduct(const ABody: TJSONObject; const ARequireActive: Boolean): TProduct;
var
  Reader: TBodyReader;
begin
  Result := Default(TProduct);
  Reader := TBodyReader.Create(ABody, ['code', 'description', 'category_id', 'unit_id', 'requires_preparation']);
  Result.Active := Reader.Active(ARequireActive);
  Result.Code := Reader.Text('code', True);
  Result.Description := Reader.Text('description', True);
  Result.CategoryId := Reader.Reference('category_id', True);
  Result.UnitId := Reader.Reference('unit_id', True);
  Result.RequiresPreparation := Reader.Flag('requires_preparation', False, False);
end;

function ProductResponse(const AProduct: TProduct): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AProduct.Id);
  Result.AddPair('company_id', AProduct.CompanyId);
  AddText(Result, 'code', AProduct.Code);
  AddText(Result, 'description', AProduct.Description);
  AddText(Result, 'category_id', AProduct.CategoryId);
  AddText(Result, 'unit_id', AProduct.UnitId);
  AddFlag(Result, 'requires_preparation', AProduct.RequiresPreparation);
  AddStamp(Result, AProduct.Active, AProduct.Version, AProduct.CreatedAt, AProduct.UpdatedAt);
end;

end.
