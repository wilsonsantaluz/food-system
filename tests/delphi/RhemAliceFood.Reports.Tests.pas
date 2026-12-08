unit RhemAliceFood.Reports.Tests;

// Regras puras do relatório de vendas: validação do formato ISO, período padrão inclusivo de
// 30 dias e ticket médio em centavos (divisão inteira).

interface

uses
  DUnitX.TestFramework, RhemAliceFood.Domain.Dashboard.SalesRules;

type
  {$M+}
  [TestFixture]
  TReportsRuleTests = class
  published
    [Test] procedure IsoDateAcceptsOnlyCanonicalDates;
    [Test] procedure DefaultPeriodIsLastThirtyDaysInclusive;
    [Test] procedure OneSidedPeriodFillsTheOtherLimit;
    [Test] procedure RejectsInvertedPeriod;
    [Test] procedure AverageTicketUsesIntegerDivision;
  end;
  {$M-}

implementation

procedure TReportsRuleTests.IsoDateAcceptsOnlyCanonicalDates;
begin
  Assert.IsTrue(TSalesReportRules.IsIsoDate('2026-12-04'));
  Assert.IsTrue(TSalesReportRules.IsIsoDate('2026-02-28'));
  Assert.IsFalse(TSalesReportRules.IsIsoDate(''));
  Assert.IsFalse(TSalesReportRules.IsIsoDate('2026-12-4'));
  Assert.IsFalse(TSalesReportRules.IsIsoDate('2026-13-01'));
  Assert.IsFalse(TSalesReportRules.IsIsoDate('2026/12/04'));
  Assert.IsFalse(TSalesReportRules.IsIsoDate('hoje'));
end;

procedure TReportsRuleTests.DefaultPeriodIsLastThirtyDaysInclusive;
var
  Period: TSalesPeriod;
begin
  Assert.IsTrue(TSalesReportRules.ResolvePeriod('', '', '2026-12-04', Period));
  Assert.AreEqual('2026-11-05', Period.FromDate);
  Assert.AreEqual('2026-12-04', Period.ToDate);
end;

procedure TReportsRuleTests.OneSidedPeriodFillsTheOtherLimit;
var
  Period: TSalesPeriod;
begin
  Assert.IsTrue(TSalesReportRules.ResolvePeriod('2026-11-01', '', '2026-12-04', Period));
  Assert.AreEqual('2026-11-01', Period.FromDate);
  Assert.AreEqual('2026-12-04', Period.ToDate);

  Assert.IsTrue(TSalesReportRules.ResolvePeriod('', '2026-11-15', '2026-12-04', Period));
  Assert.AreEqual('2026-10-17', Period.FromDate);
  Assert.AreEqual('2026-11-15', Period.ToDate);
end;

procedure TReportsRuleTests.RejectsInvertedPeriod;
var
  Period: TSalesPeriod;
begin
  Assert.IsFalse(TSalesReportRules.ResolvePeriod('2026-12-04', '2026-11-05', '2026-12-04', Period));
end;

procedure TReportsRuleTests.AverageTicketUsesIntegerDivision;
begin
  Assert.AreEqual(Int64(3333), TSalesReportRules.AverageTicketCents(10000, 3));
  Assert.AreEqual(Int64(0), TSalesReportRules.AverageTicketCents(0, 0));
  Assert.AreEqual(Int64(0), TSalesReportRules.AverageTicketCents(999, 0));
  Assert.AreEqual(Int64(500), TSalesReportRules.AverageTicketCents(1000, 2));
end;

initialization
  TDUnitX.RegisterTestFixture(TReportsRuleTests);

end.
