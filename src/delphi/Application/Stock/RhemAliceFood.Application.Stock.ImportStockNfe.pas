unit RhemAliceFood.Application.Stock.ImportStockNfe;

// Importa uma NF-e já autorizada: extrai fornecedor, documento/chave e itens do XML e aplica
// exatamente o mesmo caminho de entrada da conferência manual. Rejeita XML malformado,
// produto/unidade desconhecidos e chave de acesso já importada (duplicidade fiscal).

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, System.DateUtils, System.Hash,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Stock.Rules, RhemAliceFood.Domain.Stock.NfeRules,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Stock.UseCase;

type
  TImportStockNfe = class(TStockUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AWarehouseId, AXml, AIdempotencyKey,
      ARequestId, AOrigin: string): TStockReceipt;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors;

function TImportStockNfe.Execute(const AToken, AEstablishmentId, AWarehouseId, AXml,
  AIdempotencyKey, ARequestId, AOrigin: string): TStockReceipt;
var
  Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'stock.receive', ARequestId, AOrigin);
  try
    Result := ImportNfeWithin(Context, AWarehouseId, AXml, AIdempotencyKey);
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
