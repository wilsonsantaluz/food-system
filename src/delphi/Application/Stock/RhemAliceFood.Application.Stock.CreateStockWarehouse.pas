unit RhemAliceFood.Application.Stock.CreateStockWarehouse;

// Caso de uso: inclusão de depósito.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.StockWarehouse,
  RhemAliceFood.Application.Stock.StockWarehousePorts;

type
  TCreateStockWarehouse = class(TStockWarehouseUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const AInput: TStockWarehouse;
      const ARequestId, AOrigin: string): TStockWarehouse;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TCreateStockWarehouse.Execute(const AToken, AEstablishmentId: string; const AInput: TStockWarehouse;
      const ARequestId, AOrigin: string): TStockWarehouse;
var
  Input, Saved: TStockWarehouse;
begin
  Input := AInput;
  RunEstablishment(AToken, AEstablishmentId, 'stock.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      ValidateStockWarehouse(Input);
      Input.Id := NewId;
      Input.CompanyId := AContext.Scope.CompanyId;
      Input.EstablishmentId := AContext.Scope.EstablishmentId;
      Input.Version := 1;
      FRepository.Insert(Input);
      Audit('stock-warehouses.create', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, Input.EstablishmentId, Input.Id, Saved) then
        raise ERecordNotFound.Create('created_row_not_readable');
    end);
  Result := Saved;
end;

end.
