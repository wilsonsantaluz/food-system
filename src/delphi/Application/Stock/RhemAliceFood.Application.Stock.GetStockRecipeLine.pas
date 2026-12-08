unit RhemAliceFood.Application.Stock.GetStockRecipeLine;

// Caso de uso: leitura de insumo da ficha.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.StockRecipeLine,
  RhemAliceFood.Application.Stock.StockRecipeLinePorts;

type
  TGetStockRecipeLine = class(TStockRecipeLineUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const ARequestId, AOrigin: string): TStockRecipeLine;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TGetStockRecipeLine.Execute(const AToken, AEstablishmentId, AId: string; const ARequestId, AOrigin: string): TStockRecipeLine;
var
  Found: TStockRecipeLine;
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
