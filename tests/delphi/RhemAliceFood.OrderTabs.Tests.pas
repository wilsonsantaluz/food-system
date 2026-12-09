unit RhemAliceFood.OrderTabs.Tests;

// Várias comandas por mesa: nome e limite (a unicidade do nome é do índice do banco, coberta em test-tablet-tabs-api.py) (regras puras do domínio).

interface

uses
  DUnitX.TestFramework, RhemAliceFood.Domain.Orders.Rules;

type
  {$M+}
  [TestFixture]
  TOrderTabRuleTests = class
  published
    [Test] procedure MainTabMayHaveNoName;
    [Test] procedure NewTabNeedsNameUpToFortyLetters;
    [Test] procedure NameIsTrimmedBeforeValidating;
    [Test] procedure TabLimitIsTwentyPerTable;
  end;
  {$M-}

implementation

uses
  System.SysUtils;

procedure TOrderTabRuleTests.MainTabMayHaveNoName;
begin
  // A comanda principal da mesa não tem nome (compatível com as mesas já abertas).
  Assert.IsTrue(TOrderRules.ValidTabName('', False));
  Assert.IsTrue(TOrderRules.ValidTabName('   ', False));
end;

procedure TOrderTabRuleTests.NewTabNeedsNameUpToFortyLetters;
begin
  Assert.IsFalse(TOrderRules.ValidTabName('', True));
  Assert.IsFalse(TOrderRules.ValidTabName('   ', True));
  Assert.IsTrue(TOrderRules.ValidTabName('Ana', True));
  Assert.IsTrue(TOrderRules.ValidTabName(StringOfChar('A', MaxTabNameLength), True));
  Assert.IsFalse(TOrderRules.ValidTabName(StringOfChar('A', MaxTabNameLength + 1), True));
  Assert.IsFalse(TOrderRules.ValidTabName(StringOfChar('A', MaxTabNameLength + 1), False));
end;

procedure TOrderTabRuleTests.NameIsTrimmedBeforeValidating;
begin
  // Espaços nas pontas não contam no limite.
  Assert.IsTrue(TOrderRules.ValidTabName('  ' + StringOfChar('B', MaxTabNameLength) + '  ', True));
end;

procedure TOrderTabRuleTests.TabLimitIsTwentyPerTable;
begin
  Assert.AreEqual(20, MaxTabsPerTable);
  Assert.IsFalse(TOrderRules.TabLimitReached(19));
  Assert.IsTrue(TOrderRules.TabLimitReached(20));
  Assert.IsTrue(TOrderRules.TabLimitReached(21));
end;

initialization
  TDUnitX.RegisterTestFixture(TOrderTabRuleTests);

end.
