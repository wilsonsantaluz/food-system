unit RhemAliceFood.Application.Stock.UpdateStockWarehouse;

// Caso de uso: alteração de depósito com concorrência otimista; substitui todos os campos.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.StockWarehouse,
  RhemAliceFood.Application.Stock.StockWarehousePorts;

type
  TUpdateStockWarehouse = class(TStockWarehouseUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const AInput: TStockWarehouse;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TStockWarehouse;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TUpdateStockWarehouse.Execute(const AToken, AEstablishmentId, AId: string; const AInput: TStockWarehouse;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TStockWarehouse;
var
  Input, Previous, Saved: TStockWarehouse;
begin
  Input := AInput;
  RunEstablishment(AToken, AEstablishmentId, 'stock.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      if not FRepository.Find(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, RecordId(AId), Previous) then
        raise ERecordNotFound.Create('not_found');
      if AExpectedVersion <> Previous.Version then
        raise ERecordConflict.Create('version_conflict');
      ValidateStockWarehouse(Input);
      Input.Id := Previous.Id;
      Input.CompanyId := Previous.CompanyId;
      Input.EstablishmentId := Previous.EstablishmentId;
      if not FRepository.Update(Input, AExpectedVersion) then
        raise ERecordConflict.Create('version_conflict');
      Audit('stock-warehouses.update', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, Input.EstablishmentId, Input.Id, Saved) then
        raise ERecordNotFound.Create('updated_row_not_readable');
    end);
  Result := Saved;
end;

end.
