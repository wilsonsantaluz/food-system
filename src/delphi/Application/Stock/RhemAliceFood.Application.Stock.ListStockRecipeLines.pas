unit RhemAliceFood.Application.Stock.ListStockRecipeLines;

// Caso de uso: listagem de insumo da ficha.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.StockRecipeLine,
  RhemAliceFood.Application.Stock.StockRecipeLinePorts;

type
  TListStockRecipeLines = class(TStockRecipeLineUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TStockRecipeLine>;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access;

function TListStockRecipeLines.Execute(const AToken, AEstablishmentId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TStockRecipeLine>;
var
  Query: TListQuery;
  Found: TListResult<TStockRecipeLine>;
begin
  Query := AQuery;
  CheckQuery(AQuery, ['recipe_id', 'component_product_id', 'quantity_milli', 'loss_milli']);
  RunEstablishment(AToken, AEstablishmentId, 'stock.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      Found := FRepository.List(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, Query);
    end);
  Result := Found;
end;

end.
