unit RhemAliceFood.OrderTabs.Tests;

// Várias comandas por mesa: nome e limite (a unicidade do nome é do índice do banco, coberta em test-tablet-tabs-api.py) (regras puras do domínio).

interface

uses
  DUnitX.TestFramework, RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.Floor.Entities;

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

  // Cartão-comanda: o código que o cliente digita é conferido pela chave comparável (sem erros bobos).
  [TestFixture]
  TTabCardRuleTests = class
  published
    [Test] procedure NormalizeTrimsAndUpperCases;
    [Test] procedure KeyIgnoresCaseSeparatorsAndLeadingZeros;
    [Test] procedure KeyKeepsDifferentNumbersApart;
    [Test] procedure KeyOfNothingUsableIsEmpty;
    [Test] procedure ExpandBuildsPaddedRange;
    [Test] procedure ExpandRefusesInvalidRanges;
    [Test] procedure SuggestFindsASingleMistake;
    [Test] procedure SuggestIgnoresShortKeysAndExactMatches;
  end;
  {$M-}

implementation

uses
  System.SysUtils, RhemAliceFood.Domain.Core.Exceptions;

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

procedure TTabCardRuleTests.NormalizeTrimsAndUpperCases;
begin
  Assert.AreEqual('REST-001', TTabCardRules.Normalize('  rest-001 '));
end;

procedure TTabCardRuleTests.KeyIgnoresCaseSeparatorsAndLeadingZeros;
begin
  Assert.AreEqual('REST1', TTabCardRules.Key('REST-001'));
  Assert.AreEqual('REST1', TTabCardRules.Key('rest 1'));
  Assert.AreEqual('REST1', TTabCardRules.Key('Rest001'));
  Assert.AreEqual('REST1', TTabCardRules.Key('  rest_01 '));
  Assert.AreEqual('1', TTabCardRules.Key('001'));
  Assert.AreEqual('0', TTabCardRules.Key('000'));
end;

procedure TTabCardRuleTests.KeyKeepsDifferentNumbersApart;
begin
  // Só os zeros à esquerda do número final somem; 10 e 100 seguem cartões diferentes.
  Assert.AreEqual('REST10', TTabCardRules.Key('REST-010'));
  Assert.AreEqual('REST100', TTabCardRules.Key('REST-100'));
  Assert.AreNotEqual(TTabCardRules.Key('REST-1'), TTabCardRules.Key('REST-10'));
  Assert.AreNotEqual(TTabCardRules.Key('REST-1'), TTabCardRules.Key('MESA-1'));
end;

procedure TTabCardRuleTests.KeyOfNothingUsableIsEmpty;
begin
  Assert.AreEqual('', TTabCardRules.Key(''));
  Assert.AreEqual('', TTabCardRules.Key(' - / '));
end;

procedure TTabCardRuleTests.ExpandBuildsPaddedRange;
var
  Codes: TArray<string>;
begin
  Codes := TTabCardRules.Expand('rest-', 1, 3, 3);
  Assert.AreEqual(3, Integer(Length(Codes)));
  Assert.AreEqual('REST-001', Codes[0]);
  Assert.AreEqual('REST-003', Codes[2]);
  Codes := TTabCardRules.Expand('', 99, 101, 0);
  Assert.AreEqual('99', Codes[0]);
  Assert.AreEqual('101', Codes[2]);
  Assert.AreEqual(TTabCardRules.MaxBatch, Integer(Length(TTabCardRules.Expand('C', 1, TTabCardRules.MaxBatch, 3))));
end;

procedure TTabCardRuleTests.ExpandRefusesInvalidRanges;
begin
  Assert.WillRaise(procedure begin TTabCardRules.Expand('R', 5, 4, 3); end, EDomainValidation);
  Assert.WillRaise(procedure begin TTabCardRules.Expand('R', -1, 4, 3); end, EDomainValidation);
  Assert.WillRaise(procedure begin TTabCardRules.Expand('R', 1, TTabCardRules.MaxBatch + 1, 3); end, EDomainValidation);
  Assert.WillRaise(procedure begin TTabCardRules.Expand('R', 1, 2, 9); end, EDomainValidation);
  Assert.WillRaise(procedure begin TTabCardRules.Expand('RE ST', 1, 2, 3); end, EDomainValidation);
  // Prefixo + número maior que o código aceita (20).
  Assert.WillRaise(procedure begin TTabCardRules.Expand('ABCDEFGHIJKLMNOPQRS', 1, 2, 3); end, EDomainValidation);
end;

procedure TTabCardRuleTests.SuggestFindsASingleMistake;
var
  Cards, Found: TArray<string>;
begin
  Cards := ['REST-001', 'REST-002', 'MESA-001'];
  // Dígito a mais, letra trocada de lugar e letra errada: todos apontam para REST-001.
  Found := TTabCardRules.Suggest(TTabCardRules.Key('REST-0011'), Cards);
  Assert.AreEqual(1, Integer(Length(Found)));
  Assert.AreEqual('REST-001', Found[0]);
  Found := TTabCardRules.Suggest(TTabCardRules.Key('RSET-001'), Cards);
  Assert.AreEqual('REST-001', Found[0]);
  Found := TTabCardRules.Suggest(TTabCardRules.Key('REXT-001'), Cards);
  Assert.AreEqual('REST-001', Found[0]);
  Assert.AreEqual(0, Integer(Length(TTabCardRules.Suggest(TTabCardRules.Key('ZZZZ-9'), Cards))));
  // Trocar um dígito por outro leva a outro cartão: não é engano de digitação; dígito a mais é.
  Assert.AreEqual(0, Integer(Length(TTabCardRules.Suggest(TTabCardRules.Key('REST-009'), ['REST-001', 'REST-002']))));
  Assert.AreEqual(1, Integer(Length(TTabCardRules.Suggest(TTabCardRules.Key('REST-021'), ['REST-012']))));
end;

procedure TTabCardRuleTests.SuggestIgnoresShortKeysAndExactMatches;
begin
  // O que já é exatamente um cartão não é sugestão; chaves muito curtas dariam ruído.
  Assert.AreEqual(0, Integer(Length(TTabCardRules.Suggest(TTabCardRules.Key('REST-001'), ['REST-001']))));
  Assert.AreEqual(0, Integer(Length(TTabCardRules.Suggest('A1', ['A2', 'A3']))));
end;

initialization
  TDUnitX.RegisterTestFixture(TOrderTabRuleTests);
  TDUnitX.RegisterTestFixture(TTabCardRuleTests);

end.
