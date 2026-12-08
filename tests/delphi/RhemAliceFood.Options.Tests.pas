unit RhemAliceFood.Options.Tests;
interface
uses DUnitX.TestFramework, RhemAliceFood.Domain.Catalog.OptionRules;
type
  {$M+}
  [TestFixture]
  TOptionRuleTests = class
  published
    [Test] procedure RequiredAndMaximumSelections;
    [Test] procedure UnknownAndDuplicateSelections;
    [Test] procedure AverageUsesIntegerCents;
    [Test] procedure AverageRejectsOverflow;
    [Test] procedure LargeAddonTotalsKeepServiceFeeExact;
  end;
  {$M-}
implementation
uses System.SysUtils, RhemAliceFood.Domain.Orders.Rules;
function Group: TOptionGroup;
begin
  Result := Default(TOptionGroup);
  Result.Id := 'group'; Result.MinAnswers := 1; Result.MaxAnswers := 2;
  Result.MinQuantity := 1; Result.MaxQuantity := 3;
  SetLength(Result.Options, 2);
  Result.Options[0].Id := 'a'; Result.Options[1].Id := 'b';
end;
function Pick(const AId: string; const AQuantity: Integer): TOptionSelection;
begin Result.OptionId := AId; Result.Quantity := AQuantity; end;
procedure TOptionRuleTests.RequiredAndMaximumSelections;
begin
  TOptionRules.Validate([Group], [Pick('a', 1), Pick('b', 2)]);
  Assert.WillRaise(procedure begin TOptionRules.Validate([Group], nil); end, EOptionRule);
  Assert.WillRaise(procedure begin TOptionRules.Validate([Group], [Pick('a', 4)]); end, EOptionRule);
  Assert.WillRaise(procedure begin TOptionRules.Validate([Group], [Pick('a', 0)]); end, EOptionRule);
end;
procedure TOptionRuleTests.UnknownAndDuplicateSelections;
begin
  Assert.WillRaiseWithMessage(procedure begin TOptionRules.Validate([Group], [Pick('x', 1)]); end,
    EOptionRule, 'invalid_reference:option_id');
  Assert.WillRaiseWithMessage(procedure begin TOptionRules.Validate([Group], [Pick('a', 1), Pick('a', 1)]); end,
    EOptionRule, 'duplicate_option');
end;
procedure TOptionRuleTests.AverageUsesIntegerCents;
begin
  Assert.AreEqual(Int64(1501), TOptionRules.Average([1000, 2001], [1, 1]));
  Assert.AreEqual(Int64(1667), TOptionRules.Average([1000, 2001], [1, 2]));
  Assert.AreEqual(Int64(0), TOptionRules.Average([0, 0], [1, 1]));
  Assert.WillRaise(procedure begin TOptionRules.Average(nil, nil); end, EOptionRule);
end;
procedure TOptionRuleTests.AverageRejectsOverflow;
begin
  Assert.WillRaise(procedure begin TOptionRules.Average([High(Int64)], [2]); end, EOptionRule);
  Assert.WillRaise(procedure begin TOptionRules.Average([High(Int64), 1], [1, 1]); end, EOptionRule);
end;
procedure TOptionRuleTests.LargeAddonTotalsKeepServiceFeeExact;
begin
  Assert.AreEqual(Int64(9999999999900000), TOrderRules.ServiceFee(99999999999000000, 1000));
  Assert.AreEqual(High(Int64), TOrderRules.ServiceFee(High(Int64), 10000));
  Assert.AreEqual(Int64(1), TOrderRules.ServiceFee(5, 1000));
end;
initialization
  TDUnitX.RegisterTestFixture(TOptionRuleTests);
end.
