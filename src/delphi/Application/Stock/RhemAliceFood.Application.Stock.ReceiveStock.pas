unit RhemAliceFood.Application.Stock.ReceiveStock;

// Caso de uso: ReceiveStock.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, System.DateUtils, System.Hash,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Stock.Rules, RhemAliceFood.Domain.Stock.NfeRules,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Stock.UseCase;

type
  TReceiveStock = class(TStockUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AWarehouseId, ASupplierName, ADocument,
      AIdempotencyKey: string; const ALines: TArray<TStockLineInput>;
      const ARequestId, AOrigin: string): TStockReceipt;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors;

function TReceiveStock.Execute(const AToken, AEstablishmentId, AWarehouseId, ASupplierName,
  ADocument, AIdempotencyKey: string; const ALines: TArray<TStockLineInput>;
  const ARequestId, AOrigin: string): TStockReceipt;
var
  Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'stock.receive', ARequestId, AOrigin);
  try
    Result := ReceiveWithin(Context, AWarehouseId, ASupplierName, ADocument, '', AIdempotencyKey,
      ALines);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

end.
