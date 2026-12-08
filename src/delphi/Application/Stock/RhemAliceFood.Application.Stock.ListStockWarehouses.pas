unit RhemAliceFood.Application.Stock.ListStockWarehouses;

// Caso de uso: listagem de depósito.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.StockWarehouse,
  RhemAliceFood.Application.Stock.StockWarehousePorts;

type
  TListStockWarehouses = class(TStockWarehouseUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TStockWarehouse>;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access;

function TListStockWarehouses.Execute(const AToken, AEstablishmentId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TStockWarehouse>;
var
  Query: TListQuery;
  Found: TListResult<TStockWarehouse>;
begin
  Query := AQuery;
  CheckQuery(AQuery, ['code', 'name', 'is_default']);
  RunEstablishment(AToken, AEstablishmentId, 'stock.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      Found := FRepository.List(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, Query);
    end);
  Result := Found;
end;

end.
