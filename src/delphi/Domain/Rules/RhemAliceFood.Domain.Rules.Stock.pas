unit RhemAliceFood.Domain.Rules.Stock;

// Regras puras de estoque (Frente B): conversão de unidade, custo por unidade base, total de
// linha e custo médio ponderado. Toda aritmética é inteira — quantidades em milésimos da
// unidade base e custos em centavos — para não introduzir erro de ponto flutuante no razão.
// O serviço de estoque usa estas funções; os testes exercitam exatamente as mesmas.

interface

uses
  System.SysUtils;

type
  EStockRule = class(Exception);

  // Linha de ficha técnica como o motor de explosão a enxerga: componente em milésimos da
  // unidade base e perda opcional (também em milésimos), ambos por rendimento da ficha.
  TStockRecipeLine = record
    ComponentProductId: string;
    QuantityMilli, LossMilli: Int64;
  end;

  // Resultado da explosão: uma linha por insumo folha, já agregada.
  TStockExplosionLine = record
    ProductId: string;
    QuantityMilli: Int64;
  end;

  // Consulta de ficha usada pela explosão. Devolve False quando o produto não tem ficha
  // (nesse caso ele é um insumo folha); True com as linhas quando tem.
  TStockRecipeLookup = reference to function(const AProductId: string;
    out ALines: TArray<TStockRecipeLine>; out AYieldMilli: Int64): Boolean;

  TStockRules = class
  public
    // 10 caixas com fator 12000 (12 un por caixa) => 120000 milésimos = 120 unidades.
    class function BaseQuantityMilli(const AQuantityMilli, AFactorMilli: Int64): Int64; static;
    // Custo por unidade base, arredondado ao centavo mais próximo.
    class function BaseCostCents(const AUnitCostCents, AFactorMilli: Int64): Int64; static;
    // Total da linha (quantidade na unidade informada x custo unitário), em centavos.
    class function LineTotalCents(const AQuantityMilli, AUnitCostCents: Int64): Int64; static;
    // Custo médio ponderado após uma entrada. Saldo anterior zero ou negativo assume o custo
    // da reposição; saídas preservam o custo vigente (não passam por aqui).
    class function WeightedCostCents(const AQuantityMilli, ACostCents, AAddedMilli,
      AAddedCostCents: Int64): Int64; static;
    // Quantidade de um componente para produzir ANeededMilli do produto acabado, considerando
    // a perda e o rendimento da ficha. Arredonda meio para cima e nunca devolve zero.
    class function ScaledComponentMilli(const AQuantityMilli, ALossMilli, ANeededMilli,
      AYieldMilli: Int64): Int64; static;
    // Custo total da produção em centavos a partir do somatório em milésimos de centavo
    // (quantidade x custo unitário de cada insumo). Sem ponto flutuante.
    class function ProductionTotalCostCents(const AComponentCostMilliCents: Int64): Int64; static;
    // Custo por unidade base do produto produzido, arredondado meio para cima.
    class function ProductionUnitCostCents(const ATotalCostCents, AProducedMilli: Int64): Int64; static;
    // Diferença de inventário em milésimos: contado menos saldo atual. Positivo gera
    // entrada (sobra), negativo gera saída (falta). Contado não pode ser negativo.
    class function CountDifferenceMilli(const ACountedMilli, ABalanceMilli: Int64): Int64; static;
    // Explode a ficha do produto até os insumos folha, agregando quantidades repetidas.
    // Detecta ciclo pelo caminho corrente (um produto não pode conter-se, direta ou
    // indiretamente) e levanta EStockRule('recipe_cycle'). O insumo sem ficha é folha.
    class function ExplodeRecipe(const AProductId: string; const AQuantityMilli: Int64;
      const ALookup: TStockRecipeLookup): TArray<TStockExplosionLine>; static;
  end;

implementation

class function TStockRules.BaseQuantityMilli(const AQuantityMilli, AFactorMilli: Int64): Int64;
begin
  if AFactorMilli <= 0 then raise EStockRule.Create('invalid_conversion_factor');
  if AQuantityMilli < 0 then raise EStockRule.Create('invalid_quantity');
  Result := (AQuantityMilli * AFactorMilli) div 1000;
end;

class function TStockRules.BaseCostCents(const AUnitCostCents, AFactorMilli: Int64): Int64;
begin
  if AFactorMilli <= 0 then raise EStockRule.Create('invalid_conversion_factor');
  if AUnitCostCents < 0 then raise EStockRule.Create('invalid_cost');
  Result := (AUnitCostCents * 1000 + AFactorMilli div 2) div AFactorMilli;
end;

class function TStockRules.LineTotalCents(const AQuantityMilli, AUnitCostCents: Int64): Int64;
begin
  if AQuantityMilli < 0 then raise EStockRule.Create('invalid_quantity');
  if AUnitCostCents < 0 then raise EStockRule.Create('invalid_cost');
  Result := (AQuantityMilli * AUnitCostCents + 500) div 1000;
end;

class function TStockRules.WeightedCostCents(const AQuantityMilli, ACostCents, AAddedMilli,
  AAddedCostCents: Int64): Int64;
var
  NewQuantity: Int64;
begin
  if AAddedMilli < 0 then raise EStockRule.Create('invalid_quantity');
  if (AQuantityMilli > 0) and (ACostCents < 0) then raise EStockRule.Create('invalid_cost');
  if AAddedCostCents < 0 then raise EStockRule.Create('invalid_cost');
  NewQuantity := AQuantityMilli + AAddedMilli;
  if (AQuantityMilli > 0) and (NewQuantity > 0) then
    Result := (AQuantityMilli * ACostCents + AAddedMilli * AAddedCostCents) div NewQuantity
  else
    Result := AAddedCostCents;
end;

class function TStockRules.ScaledComponentMilli(const AQuantityMilli, ALossMilli,
  ANeededMilli, AYieldMilli: Int64): Int64;
var
  Demand: Int64;
begin
  if AQuantityMilli <= 0 then raise EStockRule.Create('invalid_quantity');
  if ALossMilli < 0 then raise EStockRule.Create('invalid_quantity');
  if ANeededMilli <= 0 then raise EStockRule.Create('invalid_quantity');
  if AYieldMilli <= 0 then raise EStockRule.Create('invalid_recipe_yield');
  Demand := AQuantityMilli + ALossMilli;
  Result := (Demand * ANeededMilli + AYieldMilli div 2) div AYieldMilli;
  // Uma produção/consumo mínimo nunca some por arredondamento.
  if Result = 0 then Result := 1;
end;

class function TStockRules.ProductionTotalCostCents(
  const AComponentCostMilliCents: Int64): Int64;
begin
  if AComponentCostMilliCents < 0 then raise EStockRule.Create('invalid_cost');
  Result := (AComponentCostMilliCents + 500) div 1000;
end;

class function TStockRules.ProductionUnitCostCents(const ATotalCostCents,
  AProducedMilli: Int64): Int64;
begin
  if AProducedMilli <= 0 then raise EStockRule.Create('invalid_quantity');
  if ATotalCostCents < 0 then raise EStockRule.Create('invalid_cost');
  Result := (ATotalCostCents * 1000 + AProducedMilli div 2) div AProducedMilli;
end;

class function TStockRules.CountDifferenceMilli(const ACountedMilli,
  ABalanceMilli: Int64): Int64;
begin
  if ACountedMilli < 0 then raise EStockRule.Create('invalid_quantity');
  Result := ACountedMilli - ABalanceMilli;
end;

class function TStockRules.ExplodeRecipe(const AProductId: string;
  const AQuantityMilli: Int64; const ALookup: TStockRecipeLookup): TArray<TStockExplosionLine>;
var
  Leaves: TArray<TStockExplosionLine>;
  Stack: TArray<string>;

  procedure AddLeaf(const AProductId: string; const AQuantityMilli: Int64);
  var
    I: Integer;
    Leaf: TStockExplosionLine;
  begin
    for I := 0 to High(Leaves) do
      if Leaves[I].ProductId = AProductId then
      begin
        Leaves[I].QuantityMilli := Leaves[I].QuantityMilli + AQuantityMilli;
        Exit;
      end;
    Leaf := Default(TStockExplosionLine);
    Leaf.ProductId := AProductId;
    Leaf.QuantityMilli := AQuantityMilli;
    Leaves := Leaves + [Leaf];
  end;

  procedure Walk(const AProductId: string; const AQuantityMilli: Int64);
  var
    RecipeLines: TArray<TStockRecipeLine>;
    YieldMilli, ComponentMilli: Int64;
    I, J: Integer;
  begin
    if AQuantityMilli <= 0 then raise EStockRule.Create('invalid_quantity');
    // Ciclo é detectado no caminho corrente (pilha), não no conjunto todo: o mesmo insumo
    // pode aparecer em ramos distintos (ficha em diamante) sem ser ciclo.
    for J := 0 to High(Stack) do
      if Stack[J] = AProductId then raise EStockRule.Create('recipe_cycle');
    if ALookup(AProductId, RecipeLines, YieldMilli) and (Length(RecipeLines) > 0) then
    begin
      if YieldMilli <= 0 then raise EStockRule.Create('invalid_recipe_yield');
      Stack := Stack + [AProductId];
      for I := 0 to High(RecipeLines) do
      begin
        ComponentMilli := ScaledComponentMilli(RecipeLines[I].QuantityMilli,
          RecipeLines[I].LossMilli, AQuantityMilli, YieldMilli);
        Walk(RecipeLines[I].ComponentProductId, ComponentMilli);
      end;
      SetLength(Stack, Length(Stack) - 1);
    end
    else
      AddLeaf(AProductId, AQuantityMilli);
  end;

begin
  if Trim(AProductId) = '' then raise EStockRule.Create('invalid_product');
  if AQuantityMilli <= 0 then raise EStockRule.Create('invalid_quantity');
  if not Assigned(ALookup) then raise EStockRule.Create('invalid_recipe');
  Leaves := nil;
  Stack := nil;
  Walk(AProductId, AQuantityMilli);
  Result := Leaves;
end;

end.
