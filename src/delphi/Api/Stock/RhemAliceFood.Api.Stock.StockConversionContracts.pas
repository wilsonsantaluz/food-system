unit RhemAliceFood.Api.Stock.StockConversionContracts;

// Formato de transporte de conversão de unidade.

interface

uses
  System.JSON, RhemAliceFood.Domain.Stock.StockConversion;

// ARequireActive: alteração (PUT).
function ParseStockConversion(const ABody: TJSONObject; const ARequireActive: Boolean): TStockConversion;
function StockConversionResponse(const AStockConversion: TStockConversion): TJSONObject;

implementation

uses
  RhemAliceFood.Api.Core.Resources;

function ParseStockConversion(const ABody: TJSONObject; const ARequireActive: Boolean): TStockConversion;
var
  Reader: TBodyReader;
begin
  Result := Default(TStockConversion);
  Reader := TBodyReader.Create(ABody, ['product_id', 'unit_id', 'factor_milli']);
  Result.Active := Reader.Active(ARequireActive);
  Result.ProductId := Reader.Reference('product_id', True);
  Result.UnitId := Reader.Reference('unit_id', True);
  Result.FactorMilli := Reader.Number('factor_milli', True, 0);
end;

function StockConversionResponse(const AStockConversion: TStockConversion): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AStockConversion.Id);
  Result.AddPair('company_id', AStockConversion.CompanyId);
  Result.AddPair('establishment_id', AStockConversion.EstablishmentId);
  AddText(Result, 'product_id', AStockConversion.ProductId);
  AddText(Result, 'unit_id', AStockConversion.UnitId);
  AddNumber(Result, 'factor_milli', AStockConversion.FactorMilli);
  AddStamp(Result, AStockConversion.Active, AStockConversion.Version, AStockConversion.CreatedAt, AStockConversion.UpdatedAt);
end;

end.
