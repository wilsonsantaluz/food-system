unit RhemAliceFood.Split.Tests;

interface

uses
  DUnitX.TestFramework, RhemAliceFood.Domain.Orders.Rules;

type
  {$M+}
  [TestFixture]
  TSplitRuleTests = class
  published
    [Test] procedure EqualSplitGivesRemainderToFirstPart;
    [Test] procedure SplitRejectsInvalidParts;
    [Test] procedure ItemsShareIsProportionalAndCapped;
  end;
  {$M-}

implementation

uses
  System.SysUtils;

procedure TSplitRuleTests.EqualSplitGivesRemainderToFirstPart;
var Parts: TArray<Int64>;
begin
  // FC-05: 100,00 em 3 = 33,34 + 33,33 + 33,33.
  Parts := TOrderRules.Split(10000, 3);
  Assert.AreEqual(3, Length(Parts));
  Assert.AreEqual(Int64(3334), Parts[0]);
  Assert.AreEqual(Int64(3333), Parts[1]);
  Assert.AreEqual(Int64(3333), Parts[2]);
  Parts := TOrderRules.Split(5, 4);
  Assert.AreEqual(Int64(2), Parts[0]);
  Assert.AreEqual(Int64(1), Parts[3]);
  Parts := TOrderRules.Split(-10, 2);
  Assert.AreEqual(Int64(0), Parts[0] + Parts[1]);
end;

procedure TSplitRuleTests.SplitRejectsInvalidParts;
begin
  Assert.WillRaiseWithMessage(procedure begin TOrderRules.Split(100, 0); end, EOrderRule, 'invalid_field:parts');
  Assert.WillRaiseWithMessage(procedure begin TOrderRules.Split(100, 100); end, EOrderRule, 'invalid_field:parts');
end;

procedure TSplitRuleTests.ItemsShareIsProportionalAndCapped;
begin
  // Subtotal 100,00 com 10% de taxa (total 110,00): itens de 45,90 pagam 50,49.
  Assert.AreEqual(Int64(5049), TOrderRules.ItemsShare(4590, 10000, 11000, 11000));
  // Desconto: total 90,00 -> 45,90 * 0,9 = 41,31.
  Assert.AreEqual(Int64(4131), TOrderRules.ItemsShare(4590, 10000, 9000, 9000));
  // Meio centavo arredonda para cima: 1 * 3 / 2 = 1,5 -> 2.
  Assert.AreEqual(Int64(2), TOrderRules.ItemsShare(1, 2, 3, 100));
  // Limitado ao que falta pagar; sem saldo ou sem itens, zero.
  Assert.AreEqual(Int64(1000), TOrderRules.ItemsShare(4590, 10000, 11000, 1000));
  Assert.AreEqual(Int64(0), TOrderRules.ItemsShare(4590, 10000, 11000, 0));
  Assert.AreEqual(Int64(0), TOrderRules.ItemsShare(0, 10000, 11000, 11000));
  // Valores grandes sem estouro (subtotal perto do limite do cadastro).
  Assert.AreEqual(Int64(55000000000), TOrderRules.ItemsShare(50000000000, 100000000000, 110000000000,
    High(Int64)));
end;

initialization
  TDUnitX.RegisterTestFixture(TSplitRuleTests);

end.
