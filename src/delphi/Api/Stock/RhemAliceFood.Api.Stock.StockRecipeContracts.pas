unit RhemAliceFood.Api.Stock.StockRecipeContracts;

// Formato de transporte de ficha técnica.

interface

uses
  System.JSON, RhemAliceFood.Domain.Stock.StockRecipe;

// ARequireActive: alteração (PUT).
function ParseStockRecipe(const ABody: TJSONObject; const ARequireActive: Boolean): TStockRecipe;
function StockRecipeResponse(const AStockRecipe: TStockRecipe): TJSONObject;

implementation

uses
  RhemAliceFood.Api.Core.Resources;

function ParseStockRecipe(const ABody: TJSONObject; const ARequireActive: Boolean): TStockRecipe;
var
  Reader: TBodyReader;
begin
  Result := Default(TStockRecipe);
  Reader := TBodyReader.Create(ABody, ['product_id', 'name', 'yield_milli', 'notes']);
  Result.Active := Reader.Active(ARequireActive);
  Result.ProductId := Reader.Reference('product_id', True);
  Result.Name := Reader.Text('name', True);
  Result.YieldMilli := Reader.Number('yield_milli', False, 1000);
  Result.Notes := Reader.Text('notes', False);
end;

function StockRecipeResponse(const AStockRecipe: TStockRecipe): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AStockRecipe.Id);
  Result.AddPair('company_id', AStockRecipe.CompanyId);
  Result.AddPair('establishment_id', AStockRecipe.EstablishmentId);
  AddText(Result, 'product_id', AStockRecipe.ProductId);
  AddText(Result, 'name', AStockRecipe.Name);
  AddNumber(Result, 'yield_milli', AStockRecipe.YieldMilli);
  AddText(Result, 'notes', AStockRecipe.Notes);
  AddStamp(Result, AStockRecipe.Active, AStockRecipe.Version, AStockRecipe.CreatedAt, AStockRecipe.UpdatedAt);
end;

end.
