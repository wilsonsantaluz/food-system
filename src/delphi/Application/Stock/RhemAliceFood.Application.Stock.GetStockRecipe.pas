unit RhemAliceFood.Application.Stock.GetStockRecipe;

// Caso de uso: leitura de ficha técnica.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.StockRecipe,
  RhemAliceFood.Application.Stock.StockRecipePorts;

type
  TGetStockRecipe = class(TStockRecipeUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const ARequestId, AOrigin: string): TStockRecipe;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TGetStockRecipe.Execute(const AToken, AEstablishmentId, AId: string; const ARequestId, AOrigin: string): TStockRecipe;
var
  Found: TStockRecipe;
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
