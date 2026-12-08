unit RhemAliceFood.Application.Stock.GetStockWarehouse;

// Caso de uso: leitura de depósito.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.StockWarehouse,
  RhemAliceFood.Application.Stock.StockWarehousePorts;

type
  TGetStockWarehouse = class(TStockWarehouseUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const ARequestId, AOrigin: string): TStockWarehouse;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TGetStockWarehouse.Execute(const AToken, AEstablishmentId, AId: string; const ARequestId, AOrigin: string): TStockWarehouse;
var
  Found: TStockWarehouse;
begin
  RunEstablishment(AToken, AEstablishmentId, 'stock.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      // ID de outra empresa/filial responde como inexistente.
      if not FRepository.Find(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, RecordId(AId), Found) then
        raise ERecordNotFound.Create('not_found');
    end);
  Result := Found;
end;

end.
