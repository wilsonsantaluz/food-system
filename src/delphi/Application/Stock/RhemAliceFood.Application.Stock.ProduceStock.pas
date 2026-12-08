unit RhemAliceFood.Application.Stock.ProduceStock;

// Produção (ST07): explode a ficha, baixa os insumos e dá entrada no produto acabado com
// o custo médio apurado dos insumos. Tudo na mesma transação; idempotente pela chave.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, System.DateUtils, System.Hash,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Stock.Rules, RhemAliceFood.Domain.Stock.NfeRules,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Stock.UseCase;

type
  TProduceStock = class(TStockUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AWarehouseId, AProductId, ANotes,
      AIdempotencyKey: string; const AQuantityMilli: Int64;
      const ARequestId, AOrigin: string): TStockProduction;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors;

function TProduceStock.Execute(const AToken, AEstablishmentId, AWarehouseId, AProductId, ANotes,
  AIdempotencyKey: string; const AQuantityMilli: Int64;
  const ARequestId, AOrigin: string): TStockProduction;
var
  Context: TAccessContext;
  Existing: TStockProduction;
  ExistingId, At, Notes, WarehouseId, ProductId, Code, Description: string;
  Leaves: TArray<TStockExplosionLine>;
  Leaf: TStockExplosionLine;
  RecipeLines: TArray<TStockRecipeLine>;
  YieldMilli, CostMilliCents, TotalCostCents: Int64;
  Applied: TStockMovement;
  I: Integer;
begin
  Context := Start(AToken, AEstablishmentId, 'stock.write', ARequestId, AOrigin);
  try
    if AIdempotencyKey = '' then raise EDomainValidation.Create('required_field:idempotency_key');
    if Length(AIdempotencyKey) > 80 then
      raise EDomainValidation.Create('invalid_field:idempotency_key');
    WarehouseId := LowerCase(AWarehouseId);
    RequireWarehouse(Context, WarehouseId);
    Notes := Trim(ANotes);
    if Length(Notes) > 255 then raise EDomainValidation.Create('invalid_field:notes');
    if (AQuantityMilli <= 0) or (AQuantityMilli > MaxQuantityMilli) then
      raise EDomainValidation.Create('invalid_quantity');
    ProductId := LowerCase(AProductId);
    if not IsCanonicalId(ProductId) or
      not FRepository.ResolveProduct(Context.Scope.CompanyId, ProductId, Code, Description) then
      raise EDomainValidation.Create('invalid_field:product_id');

    ExistingId := FRepository.ProductionIdByKey(Context.Scope.EstablishmentId, AIdempotencyKey);
    if ExistingId <> '' then
    begin
      if not FRepository.LoadProduction(Context.Scope.EstablishmentId, ExistingId, Existing) then
        raise ERecordNotFound.Create('not_found');
      FWork.Commit;
      Exit(Existing);
    end;

    if not FRepository.LoadRecipeByProduct(Context.Scope.EstablishmentId, ProductId,
      RecipeLines, YieldMilli) or (Length(RecipeLines) = 0) then
      raise EDomainValidation.Create('missing_recipe');
    // Explode antes de qualquer escrita: ciclo ou quantidade inválida falham sem efeito.
    Leaves := Explode(Context, ProductId, AQuantityMilli);
    if Length(Leaves) = 0 then raise EDomainValidation.Create('missing_recipe');

    At := UtcNowText;
    Result := Default(TStockProduction);
    Result.Id := NewId;
    Result.WarehouseId := WarehouseId;
    Result.ProductId := ProductId;
    Result.ProductCode := Code;
    Result.ProductDescription := Description;
    Result.Notes := Notes;
    Result.ProducedAt := At;
    Result.QuantityMilli := AQuantityMilli;

    SetLength(Result.Lines, Length(Leaves));
    CostMilliCents := 0;
    for I := 0 to High(Leaves) do
    begin
      Leaf := Leaves[I];
      Applied := ApplyMovement(Context, WarehouseId, LowerCase(Leaf.ProductId), 'production_out',
        -Leaf.QuantityMilli, 0, 'Produção', 'production', Result.Id, LowerCase(Leaf.ProductId),
        '', '', At);
      Result.Lines[I] := Default(TStockProductionLine);
      Result.Lines[I].ComponentProductId := LowerCase(Leaf.ProductId);
      Result.Lines[I].ComponentCode := Applied.ProductCode;
      Result.Lines[I].ComponentDescription := Applied.ProductDescription;
      Result.Lines[I].QuantityMilli := Leaf.QuantityMilli;
      Result.Lines[I].UnitCostCents := Applied.UnitCostCents;
      Result.Lines[I].MovementOutId := Applied.Id;
      Inc(CostMilliCents, Leaf.QuantityMilli * Applied.UnitCostCents);
    end;

    // Custo do lote = insumos consumidos (milésimos de centavo -> centavos), rateado pela
    // quantidade produzida. Tudo inteiro; nenhuma conversão para ponto flutuante.
    TotalCostCents := TStockRules.ProductionTotalCostCents(CostMilliCents);
    Result.UnitCostCents := TStockRules.ProductionUnitCostCents(TotalCostCents, AQuantityMilli);
    ApplyMovement(Context, WarehouseId, ProductId, 'production_in', AQuantityMilli,
      Result.UnitCostCents, 'Produção', 'production', Result.Id, ProductId, '', '', At);

    FRepository.InsertProduction(Result, Context.Scope.CompanyId, Context.Scope.EstablishmentId,
      WarehouseId, AIdempotencyKey, Context.Identity.UserId);
    for I := 0 to High(Result.Lines) do
      FRepository.InsertProductionLine(Context.Scope.CompanyId, Context.Scope.EstablishmentId,
        Result.Id, Result.Lines[I]);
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
