unit RhemAliceFood.Api.Stock.StockRecipeLineContracts;

// Formato de transporte de insumo da ficha.

interface

uses
  System.JSON, RhemAliceFood.Domain.Stock.StockRecipeLine;

// ARequireActive: alteração (PUT).
function ParseStockRecipeLine(const ABody: TJSONObject; const ARequireActive: Boolean): TStockRecipeLine;
function StockRecipeLineResponse(const AStockRecipeLine: TStockRecipeLine): TJSONObject;

implementation

uses
  RhemAliceFood.Api.Core.Resources;

function ParseStockRecipeLine(const ABody: TJSONObject; const ARequireActive: Boolean): TStockRecipeLine;
var
  Reader: TBodyReader;
begin
  Result := Default(TStockRecipeLine);
  Reader := TBodyReader.Create(ABody, ['recipe_id', 'component_product_id', 'quantity_milli', 'loss_milli']);
  Result.Active := Reader.Active(ARequireActive);
  Result.RecipeId := Reader.Reference('recipe_id', True);
  Result.ComponentProductId := Reader.Reference('component_product_id', True);
  Result.QuantityMilli := Reader.Number('quantity_milli', True, 0);
  Result.LossMilli := Reader.Number('loss_milli', False, 0);
end;

function StockRecipeLineResponse(const AStockRecipeLine: TStockRecipeLine): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AStockRecipeLine.Id);
  Result.AddPair('company_id', AStockRecipeLine.CompanyId);
  Result.AddPair('establishment_id', AStockRecipeLine.EstablishmentId);
  AddText(Result, 'recipe_id', AStockRecipeLine.RecipeId);
  AddText(Result, 'component_product_id', AStockRecipeLine.ComponentProductId);
  AddNumber(Result, 'quantity_milli', AStockRecipeLine.QuantityMilli);
  AddNumber(Result, 'loss_milli', AStockRecipeLine.LossMilli);
  AddStamp(Result, AStockRecipeLine.Active, AStockRecipeLine.Version, AStockRecipeLine.CreatedAt, AStockRecipeLine.UpdatedAt);
end;

end.
