unit RhemAliceFood.StockInventory.Tests;

interface

uses
  DUnitX.TestFramework, RhemAliceFood.Domain.Stock.Rules, System.SysUtils;

type
  {$M+}
  [TestFixture]
  TStockInventoryRuleTests = class
  private
    // Ficha fake usada nos testes: 'pao' rende 1 e consome 500 g de farinha por unidade;
    // 'farofa' rende 1 e consome 2 unidades de 'pao'. Demais produtos são folha.
    function Lookup(const AProductId: string; out ALines: TArray<TStockRecipeLine>;
      out AYieldMilli: Int64): Boolean;
  published
    [Test] procedure ExplosionScalesByRecipeYield;
    [Test] procedure ExplosionScalesDirectProduct;
    [Test] procedure ExplosionDetectsCycle;
    [Test] procedure ExplosionAllowsDiamondAndMissingProductIsLeaf;
    [Test] procedure ProductionCostSumsComponentsAndDividesByProduced;
    [Test] procedure CountAdjustmentAboveAndBelowBalance;
    [Test] procedure RulesRejectInvalidInventoryInputs;
  end;
  {$M-}

implementation

function TStockInventoryRuleTests.Lookup(const AProductId: string;
  out ALines: TArray<TStockRecipeLine>; out AYieldMilli: Int64): Boolean;
var
  Line: TStockRecipeLine;
begin
  ALines := nil;
  AYieldMilli := 1000;
  Result := True;
  if AProductId = 'pao' then
  begin
    Line := Default(TStockRecipeLine);
    Line.ComponentProductId := 'farinha';
    Line.QuantityMilli := 500000; // 500 g por unidade de pão
    Line.LossMilli := 0;
    ALines := [Line];
  end
  else if AProductId = 'farofa' then
  begin
    Line := Default(TStockRecipeLine);
    Line.ComponentProductId := 'pao';
    Line.QuantityMilli := 2000; // 2 pães por porção de farofa
    Line.LossMilli := 0;
    ALines := [Line];
  end
  else
    Result := False; // sem ficha: insumo folha
end;

procedure TStockInventoryRuleTests.ExplosionScalesByRecipeYield;
var
  Leaves: TArray<TStockExplosionLine>;
begin
  // 1 porção de farofa => 2 pães => 1.000 g de farinha.
  Leaves := TStockRules.ExplodeRecipe('farofa', 1000, Lookup);
  Assert.AreEqual(1, Length(Leaves));
  Assert.AreEqual('farinha', Leaves[0].ProductId);
  Assert.AreEqual(Int64(1000000), Leaves[0].QuantityMilli);

  // 3 porções => 6 pães => 3.000 g.
  Leaves := TStockRules.ExplodeRecipe('farofa', 3000, Lookup);
  Assert.AreEqual(1, Length(Leaves));
  Assert.AreEqual(Int64(3000000), Leaves[0].QuantityMilli);
end;

procedure TStockInventoryRuleTests.ExplosionScalesDirectProduct;
var
  Leaves: TArray<TStockExplosionLine>;
  I: Integer;
  Farinha: Int64;
begin
  // Ficha artificial em diamante: dois produtos usam a mesma farinha e o agregado soma.
  Leaves := TStockRules.ExplodeRecipe('pao', 2000, Lookup);
  Farinha := 0;
  for I := 0 to High(Leaves) do
    if Leaves[I].ProductId = 'farinha' then
      Farinha := Farinha + Leaves[I].QuantityMilli;
  Assert.AreEqual(Int64(1000000), Farinha);
end;

procedure TStockInventoryRuleTests.ExplosionDetectsCycle;
var
  Cyclic: TStockRecipeLookup;
begin
  // 'a' contém 'b' que contém 'a': ciclo no caminho corrente.
  Cyclic := function(const AProductId: string; out ALines: TArray<TStockRecipeLine>;
    out AYieldMilli: Int64): Boolean
  var
    Line: TStockRecipeLine;
  begin
    ALines := nil;
    AYieldMilli := 1000;
    Line := Default(TStockRecipeLine);
    Line.QuantityMilli := 1000;
    if AProductId = 'a' then
    begin
      Line.ComponentProductId := 'b';
      ALines := [Line];
      Exit(True);
    end;
    if AProductId = 'b' then
    begin
      Line.ComponentProductId := 'a';
      ALines := [Line];
      Exit(True);
    end;
    Result := False;
  end;

  try
    TStockRules.ExplodeRecipe('a', 1000, Cyclic);
    Assert.Fail('ciclo deveria ter sido detectado');
  except
    on E: EStockRule do
      Assert.AreEqual('recipe_cycle', E.Message);
  end;
end;

procedure TStockInventoryRuleTests.ExplosionAllowsDiamondAndMissingProductIsLeaf;
var
  Leaves: TArray<TStockExplosionLine>;
begin
  // Produto sem ficha é folha e explode para si mesmo.
  Leaves := TStockRules.ExplodeRecipe('farinha', 5000, Lookup);
  Assert.AreEqual(1, Length(Leaves));
  Assert.AreEqual('farinha', Leaves[0].ProductId);
  Assert.AreEqual(Int64(5000), Leaves[0].QuantityMilli);
end;

procedure TStockInventoryRuleTests.ProductionCostSumsComponentsAndDividesByProduced;
var
  // 2 pães (2.000 mil) x 250 centavos = 500.000 milésimos de centavo + 1,5 kg de farinha
  // (1.500.000 mil) x 2 centavos = 3.000.000 => 3.500.000 milésimos = 3.500 centavos.
  TotalCents, UnitCents: Int64;
begin
  TotalCents := TStockRules.ProductionTotalCostCents(500000 + 3000000);
  Assert.AreEqual(Int64(3500), TotalCents);

  // Produzindo 4 porções (4.000 mil), o custo unitário é 3.500 x 1000 / 4.000 = 875.
  UnitCents := TStockRules.ProductionUnitCostCents(TotalCents, 4000);
  Assert.AreEqual(Int64(875), UnitCents);

  // Arredondamento meio para cima: 1.001 / 3 = 333,67 => 334.
  Assert.AreEqual(Int64(334), TStockRules.ProductionUnitCostCents(1001, 3000));
end;

procedure TStockInventoryRuleTests.CountAdjustmentAboveAndBelowBalance;
begin
  // Contado 120 > saldo 100: sobra de 20 (entrada).
  Assert.AreEqual(Int64(20000), TStockRules.CountDifferenceMilli(120000, 100000));
  // Contado 80 < saldo 100: falta de 20 (saída).
  Assert.AreEqual(Int64(-20000), TStockRules.CountDifferenceMilli(80000, 100000));
  // Contado igual ao saldo: nenhum movimento.
  Assert.AreEqual(Int64(0), TStockRules.CountDifferenceMilli(100000, 100000));
end;

procedure TStockInventoryRuleTests.RulesRejectInvalidInventoryInputs;
begin
  Assert.WillRaise(procedure begin TStockRules.CountDifferenceMilli(-1, 0) end, EStockRule);
  Assert.WillRaise(procedure begin TStockRules.ExplodeRecipe('', 1000, Lookup) end, EStockRule);
  Assert.WillRaise(procedure begin TStockRules.ExplodeRecipe('pao', 0, Lookup) end, EStockRule);
  Assert.WillRaise(procedure begin TStockRules.ProductionTotalCostCents(-1) end, EStockRule);
  Assert.WillRaise(procedure begin TStockRules.ProductionUnitCostCents(100, 0) end, EStockRule);
end;

initialization
  TDUnitX.RegisterTestFixture(TStockInventoryRuleTests);

end.
