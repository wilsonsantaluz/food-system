unit RhemAliceFood.Application.Stock.GetRecipeExplosion;

// Consulta somente leitura da explosão da ficha (quantidade padrão = rendimento).

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, System.DateUtils, System.Hash,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Stock.Rules, RhemAliceFood.Domain.Stock.NfeRules,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Stock.UseCase;

type
  TGetRecipeExplosion = class(TStockUseCase)
  public
    function Execute(const AToken, AEstablishmentId, ARecipeId: string;
      const AQuantityMilli: Int64; const ARequestId, AOrigin: string): TArray<TStockExplosionLine>;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors;

function TGetRecipeExplosion.Execute(const AToken, AEstablishmentId, ARecipeId: string;
  const AQuantityMilli: Int64; const ARequestId, AOrigin: string): TArray<TStockExplosionLine>;
var
  Context: TAccessContext;
  ProductId, RecipeId: string;
  RecipeLines: TArray<TStockRecipeLine>;
  YieldMilli, Quantity: Int64;
begin
  Context := Start(AToken, AEstablishmentId, 'stock.read', ARequestId, AOrigin);
  try
    RecipeId := LowerCase(ARecipeId);
    if not FRepository.LoadRecipeById(Context.Scope.EstablishmentId, RecipeId, ProductId,
      RecipeLines, YieldMilli) then
      raise ERecordNotFound.Create('not_found');
    if Length(RecipeLines) = 0 then raise EDomainValidation.Create('missing_recipe');
    Quantity := AQuantityMilli;
    // Sem quantidade informada, explode um rendimento da ficha (quantidade padrão da consulta).
    if Quantity = 0 then Quantity := YieldMilli;
    if (Quantity <= 0) or (Quantity > MaxQuantityMilli) then
      raise EDomainValidation.Create('invalid_quantity');
    Result := Explode(Context, ProductId, Quantity);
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
