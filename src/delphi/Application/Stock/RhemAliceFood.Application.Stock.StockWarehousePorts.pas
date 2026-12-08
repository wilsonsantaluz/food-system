unit RhemAliceFood.Application.Stock.StockWarehousePorts;

// Porta de persistência e base dos casos de uso de depósito.

interface

uses
  RhemAliceFood.Application.Core.ScopedUseCase, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Stock.StockWarehouse;

type
  IStockWarehouseRepository = interface
    ['{7D74874D-665D-58C8-B80B-065AFE996B14}']
    function Find(const ACompanyId, AEstablishmentId, AId: string; out AStockWarehouse: TStockWarehouse): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TStockWarehouse>;
    procedure Insert(const AStockWarehouse: TStockWarehouse);
    // False quando a versão esperada não é a atual.
    function Update(const AStockWarehouse: TStockWarehouse; const AExpectedVersion: Integer): Boolean;
    // ERecordInUse quando há dependências.
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
  end;

  TStockWarehouseUseCase = class(TScopedUseCase<IStockWarehouseRepository>)
  end;

  TStockWarehouseUseCaseClass = class of TStockWarehouseUseCase;

implementation

end.
