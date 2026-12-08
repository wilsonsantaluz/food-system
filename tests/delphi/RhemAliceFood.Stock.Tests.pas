unit RhemAliceFood.Stock.Tests;

interface

uses
  DUnitX.TestFramework, RhemAliceFood.Domain.Stock.Rules;

type
  {$M+}
  [TestFixture]
  TStockRuleTests = class
  published
    [Test] procedure TenBoxesOfTwelveEqualOneHundredTwenty;
    [Test] procedure BaseCostRoundsToTheNearestCent;
    [Test] procedure LineTotalUsesTheInformedUnit;
    [Test] procedure WeightedAverageBlendsPositiveBalances;
    [Test] procedure WeightedAverageAdoptsReplacementCostOnEmptyBalance;
    [Test] procedure RulesRejectInvalidFactorAndQuantities;
  end;
  {$M-}

implementation

procedure TStockRuleTests.TenBoxesOfTwelveEqualOneHundredTwenty;
begin
  // 10 caixas (10.000 milésimos) x fator 12.000 => 120.000 milésimos = 120 unidades.
  Assert.AreEqual(Int64(120000), TStockRules.BaseQuantityMilli(10000, 12000));
  Assert.AreEqual(Int64(120000000), TStockRules.BaseQuantityMilli(10000000, 12000));
end;

procedure TStockRuleTests.BaseCostRoundsToTheNearestCent;
begin
  // Fator 1: custo por base é o próprio custo unitário.
  Assert.AreEqual(Int64(250), TStockRules.BaseCostCents(250, 1000));
  // Caixa com 12 un a R$ 30,00 (3.000 centavos) => 250 centavos por unidade.
  Assert.AreEqual(Int64(250), TStockRules.BaseCostCents(3000, 12000));
  // 1.001 / 3 = 333,67 => 334 (arredonda para cima).
  Assert.AreEqual(Int64(334), TStockRules.BaseCostCents(1001, 3000));
end;

procedure TStockRuleTests.LineTotalUsesTheInformedUnit;
begin
  Assert.AreEqual(Int64(30000), TStockRules.LineTotalCents(10000, 3000));
  Assert.AreEqual(Int64(3), TStockRules.LineTotalCents(1, 3000));
end;

procedure TStockRuleTests.WeightedAverageBlendsPositiveBalances;
begin
  // 100 un a 200 centavos + 100 un a 300 => 250.
  Assert.AreEqual(Int64(250), TStockRules.WeightedCostCents(100000, 200, 100000, 300));
  // Arredondamento inteiro: (3 x 100 + 1 x 101) / 4 = 100,25 => 100.
  Assert.AreEqual(Int64(100), TStockRules.WeightedCostCents(3000, 100, 1000, 101));
end;

procedure TStockRuleTests.WeightedAverageAdoptsReplacementCostOnEmptyBalance;
begin
  Assert.AreEqual(Int64(450), TStockRules.WeightedCostCents(0, 0, 5000, 450));
  // Saldo negativo (permitido por política): a entrada assume o custo da reposição.
  Assert.AreEqual(Int64(450), TStockRules.WeightedCostCents(-2000, 100, 5000, 450));
end;

procedure TStockRuleTests.RulesRejectInvalidFactorAndQuantities;
begin
  Assert.WillRaise(procedure begin TStockRules.BaseQuantityMilli(1000, 0) end, EStockRule);
  Assert.WillRaise(procedure begin TStockRules.BaseCostCents(1000, 0) end, EStockRule);
  Assert.WillRaise(procedure begin TStockRules.BaseQuantityMilli(-1, 1000) end, EStockRule);
  Assert.WillRaise(procedure begin TStockRules.LineTotalCents(-1, 100) end, EStockRule);
  Assert.WillRaise(procedure begin TStockRules.WeightedCostCents(0, 0, -1, 100) end, EStockRule);
end;

initialization
  TDUnitX.RegisterTestFixture(TStockRuleTests);

end.
