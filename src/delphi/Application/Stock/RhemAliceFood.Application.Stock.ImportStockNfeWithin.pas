unit RhemAliceFood.Application.Stock.ImportStockNfeWithin;

// Seam de composição/teste: contexto já autorizado por 'stock.receive' (sem autenticar).

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, System.DateUtils, System.Hash,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Stock.Rules, RhemAliceFood.Domain.Stock.NfeRules,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Stock.UseCase;

type
  TImportStockNfeWithin = class(TStockUseCase)
  public
    function Execute(const AContext: TAccessContext; const AWarehouseId, AXml,
      AIdempotencyKey: string): TStockReceipt;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors;

function TImportStockNfeWithin.Execute(const AContext: TAccessContext; const AWarehouseId, AXml,
      AIdempotencyKey: string): TStockReceipt;
begin
  Result := ImportNfeWithin(AContext, AWarehouseId, AXml, AIdempotencyKey);
end;

end.
