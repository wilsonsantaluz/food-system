unit RhemAliceFood.Cash.Tests;

interface

uses
  DUnitX.TestFramework, RhemAliceFood.Domain.Financial.CashRules, RhemAliceFood.Domain.Orders.Rules;

type
  {$M+}
  [TestFixture]
  TCashRuleTests = class
  private
    function Entry(const AKind: TCashMovementKind; const AMethod: string; const AAmount: Int64): TCashEntry;
    function Count(const AMethod: string; const AAmount: Int64): TCashCount;
  published
    [Test] procedure ExpectedCashIncludesOpeningSupplyWithdrawalAndChange;
    [Test] procedure ExpectedAlwaysHasCashAndSortsMethods;
    [Test] procedure ReconcileComputesDifferencePerMethod;
    [Test] procedure ReconcileRejectsNegativeAndDuplicateCounts;
    [Test] procedure ChangeOnlyWhenPaymentMethodAllows;
  end;
  {$M-}

implementation

uses
  System.SysUtils;

function TCashRuleTests.Entry(const AKind: TCashMovementKind; const AMethod: string;
  const AAmount: Int64): TCashEntry;
begin
  Result.Kind := AKind;
  Result.Method := AMethod;
  Result.AmountCents := AAmount;
end;

function TCashRuleTests.Count(const AMethod: string; const AAmount: Int64): TCashCount;
begin
  Result.Method := AMethod;
  Result.AmountCents := AAmount;
end;

procedure TCashRuleTests.ExpectedCashIncludesOpeningSupplyWithdrawalAndChange;
var
  Totals: TArray<TCashTotal>;
begin
  // 100,00 inicial + 50,00 suprimento - 30,00 sangria + 100,00 recebido - 43,00 troco.
  Totals := TCashRules.Expected('cash', 10000, [Entry(ckSupply, 'cash', 5000), Entry(ckWithdrawal, 'cash', 3000),
    Entry(ckPayment, 'cash', 10000), Entry(ckChange, 'cash', 4300), Entry(ckPayment, 'pix', 5000)]);
  Assert.AreEqual(2, Length(Totals));
  Assert.AreEqual('cash', Totals[0].Method);
  Assert.AreEqual(Int64(17700), Totals[0].ExpectedCents);
  Assert.AreEqual('pix', Totals[1].Method);
  Assert.AreEqual(Int64(5000), Totals[1].ExpectedCents);
end;

procedure TCashRuleTests.ExpectedAlwaysHasCashAndSortsMethods;
var
  Totals: TArray<TCashTotal>;
begin
  Totals := TCashRules.Expected('cash', 0, [Entry(ckPayment, 'pix', 100), Entry(ckPayment, 'credit', 200)]);
  Assert.AreEqual(3, Length(Totals));
  Assert.AreEqual('cash', Totals[0].Method);
  Assert.AreEqual(Int64(0), Totals[0].ExpectedCents);
  Assert.AreEqual('credit', Totals[1].Method);
  Assert.AreEqual('pix', Totals[2].Method);
  Assert.WillRaise(
    procedure
    begin
      TCashRules.Expected('cash', -1, []);
    end, ECashRule);
end;

procedure TCashRuleTests.ReconcileComputesDifferencePerMethod;
var
  Totals: TArray<TCashTotal>;
begin
  // Dinheiro faltando 2,00; Pix não informado (conta zero); débito contado sem movimento.
  Totals := TCashRules.Reconcile(TCashRules.Expected('cash', 1000, [Entry(ckPayment, 'pix', 500)]),
    [Count('cash', 800), Count('debit', 300)]);
  Assert.AreEqual(3, Length(Totals));
  Assert.AreEqual('cash', Totals[0].Method);
  Assert.AreEqual(Int64(-200), Totals[0].DifferenceCents);
  Assert.AreEqual('debit', Totals[1].Method);
  Assert.AreEqual(Int64(0), Totals[1].ExpectedCents);
  Assert.AreEqual(Int64(300), Totals[1].DifferenceCents);
  Assert.AreEqual('pix', Totals[2].Method);
  Assert.AreEqual(Int64(0), Totals[2].CountedCents);
  Assert.AreEqual(Int64(-500), Totals[2].DifferenceCents);
end;

procedure TCashRuleTests.ReconcileRejectsNegativeAndDuplicateCounts;
begin
  Assert.WillRaise(
    procedure
    begin
      TCashRules.Reconcile(TCashRules.Expected('cash', 0, []), [Count('cash', -1)]);
    end, ECashRule);
  Assert.WillRaise(
    procedure
    begin
      TCashRules.Reconcile(TCashRules.Expected('cash', 0, []), [Count('cash', 1), Count('cash', 2)]);
    end, ECashRule);
end;

procedure TCashRuleTests.ChangeOnlyWhenPaymentMethodAllows;
begin
  // Fase 2: o troco depende da forma cadastrada (allows_change), não mais do enum.
  Assert.AreEqual(Int64(430), TOrderRules.Change(570, 1000, True));
  Assert.AreEqual(Int64(0), TOrderRules.Change(570, 570, False));
  Assert.WillRaise(
    procedure
    begin
      TOrderRules.Change(570, 1000, False);
    end, EOrderRule);
end;

initialization
  TDUnitX.RegisterTestFixture(TCashRuleTests);

end.
