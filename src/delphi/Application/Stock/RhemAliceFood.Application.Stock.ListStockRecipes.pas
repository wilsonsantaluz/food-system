unit RhemAliceFood.Application.Stock.ListStockRecipes;

// Caso de uso: listagem de ficha técnica.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.StockRecipe,
  RhemAliceFood.Application.Stock.StockRecipePorts;

type
  TListStockRecipes = class(TStockRecipeUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TStockRecipe>;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access;

function TListStockRecipes.Execute(const AToken, AEstablishmentId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TStockRecipe>;
var
  Query: TListQuery;
  Found: TListResult<TStockRecipe>;
begin
  Query := AQuery;
  CheckQuery(AQuery, ['product_id', 'name', 'yield_milli', 'notes']);
  RunEstablishment(AToken, AEstablishmentId, 'stock.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      Found := FRepository.List(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, Query);
    end);
  Result := Found;
end;

end.
