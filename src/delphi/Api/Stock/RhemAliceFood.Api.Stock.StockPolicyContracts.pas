unit RhemAliceFood.Api.Stock.StockPolicyContracts;

// Formato de transporte de política de estoque.

interface

uses
  System.JSON, RhemAliceFood.Domain.Stock.StockPolicy;

// ARequireActive: alteração (PUT).
function ParseStockPolicy(const ABody: TJSONObject; const ARequireActive: Boolean): TStockPolicy;
function StockPolicyResponse(const AStockPolicy: TStockPolicy): TJSONObject;

implementation

uses
  RhemAliceFood.Api.Core.Resources;

function ParseStockPolicy(const ABody: TJSONObject; const ARequireActive: Boolean): TStockPolicy;
var
  Reader: TBodyReader;
begin
  Result := Default(TStockPolicy);
  Reader := TBodyReader.Create(ABody, ['product_id', 'mode', 'base_unit_id', 'minimum_milli', 'allow_negative']);
  Result.Active := Reader.Active(ARequireActive);
  Result.ProductId := Reader.Reference('product_id', True);
  Result.Mode := Reader.Choice('mode', True);
  Result.BaseUnitId := Reader.Reference('base_unit_id', True);
  Result.MinimumMilli := Reader.Number('minimum_milli', False, 0);
  Result.AllowNegative := Reader.Flag('allow_negative', False, False);
end;

function StockPolicyResponse(const AStockPolicy: TStockPolicy): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AStockPolicy.Id);
  Result.AddPair('company_id', AStockPolicy.CompanyId);
  Result.AddPair('establishment_id', AStockPolicy.EstablishmentId);
  AddText(Result, 'product_id', AStockPolicy.ProductId);
  AddText(Result, 'mode', AStockPolicy.Mode);
  AddText(Result, 'base_unit_id', AStockPolicy.BaseUnitId);
  AddNumber(Result, 'minimum_milli', AStockPolicy.MinimumMilli);
  AddFlag(Result, 'allow_negative', AStockPolicy.AllowNegative);
  AddStamp(Result, AStockPolicy.Active, AStockPolicy.Version, AStockPolicy.CreatedAt, AStockPolicy.UpdatedAt);
end;

end.
