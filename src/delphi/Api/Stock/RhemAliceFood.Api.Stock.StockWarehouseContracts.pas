unit RhemAliceFood.Api.Stock.StockWarehouseContracts;

// Formato de transporte de depósito.

interface

uses
  System.JSON, RhemAliceFood.Domain.Stock.StockWarehouse;

// ARequireActive: alteração (PUT).
function ParseStockWarehouse(const ABody: TJSONObject; const ARequireActive: Boolean): TStockWarehouse;
function StockWarehouseResponse(const AStockWarehouse: TStockWarehouse): TJSONObject;

implementation

uses
  RhemAliceFood.Api.Core.Resources;

function ParseStockWarehouse(const ABody: TJSONObject; const ARequireActive: Boolean): TStockWarehouse;
var
  Reader: TBodyReader;
begin
  Result := Default(TStockWarehouse);
  Reader := TBodyReader.Create(ABody, ['code', 'name', 'is_default']);
  Result.Active := Reader.Active(ARequireActive);
  Result.Code := Reader.Text('code', True);
  Result.Name := Reader.Text('name', True);
  Result.IsDefault := Reader.Flag('is_default', False, False);
end;

function StockWarehouseResponse(const AStockWarehouse: TStockWarehouse): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AStockWarehouse.Id);
  Result.AddPair('company_id', AStockWarehouse.CompanyId);
  Result.AddPair('establishment_id', AStockWarehouse.EstablishmentId);
  AddText(Result, 'code', AStockWarehouse.Code);
  AddText(Result, 'name', AStockWarehouse.Name);
  AddFlag(Result, 'is_default', AStockWarehouse.IsDefault);
  AddStamp(Result, AStockWarehouse.Active, AStockWarehouse.Version, AStockWarehouse.CreatedAt, AStockWarehouse.UpdatedAt);
end;

end.
