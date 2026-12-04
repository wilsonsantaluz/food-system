unit RhemAliceFood.Production.Tests;

interface

uses
  DUnitX.TestFramework, RhemAliceFood.Domain.Rules.Production;

type
  {$M+}
  [TestFixture]
  TProductionRuleTests = class
  published
    [Test] procedure StatusNamesRoundTrip;
    [Test] procedure TransitionsRespectTheKitchenFlow;
    [Test] procedure DeliverySupportsPartialAndFullQuantities;
    [Test] procedure LimitsRequireCriticalAboveAttention;
  end;
  {$M-}

implementation

procedure TProductionRuleTests.StatusNamesRoundTrip;
var
  Status: TProductionStatus;
begin
  for Status := Low(TProductionStatus) to High(TProductionStatus) do
    Assert.AreEqual(Status, TProductionRules.ParseStatus(TProductionRules.StatusText(Status)));
  Assert.WillRaise(procedure begin TProductionRules.ParseStatus('unknown') end, EProductionRule);
end;

procedure TProductionRuleTests.TransitionsRespectTheKitchenFlow;
begin
  Assert.IsTrue(TProductionRules.CanStart(psWaiting));
  Assert.IsFalse(TProductionRules.CanStart(psPreparing));
  Assert.IsTrue(TProductionRules.CanComplete(psPreparing));
  Assert.IsFalse(TProductionRules.CanComplete(psWaiting));
  Assert.IsTrue(TProductionRules.CanDeliver(psReady));
  Assert.IsFalse(TProductionRules.CanDeliver(psDelivered));
  Assert.IsTrue(TProductionRules.CanRequestCancel(psReady));
  Assert.IsFalse(TProductionRules.CanRequestCancel(psDelivered));
end;

procedure TProductionRuleTests.DeliverySupportsPartialAndFullQuantities;
begin
  Assert.AreEqual(dsPending, TProductionRules.DeliveryStatus(2, 0));
  Assert.AreEqual(dsPartial, TProductionRules.DeliveryStatus(2, 1));
  Assert.AreEqual(dsDelivered, TProductionRules.DeliveryStatus(2, 2));
  Assert.AreEqual(psReady, TProductionRules.NextDeliveryStatus(2, 1));
  Assert.AreEqual(psDelivered, TProductionRules.NextDeliveryStatus(2, 2));
end;

procedure TProductionRuleTests.LimitsRequireCriticalAboveAttention;
begin
  TProductionRules.ValidateLimits(15, 25);
  Assert.WillRaise(procedure begin TProductionRules.ValidateLimits(25, 25) end, EProductionRule);
  Assert.WillRaise(procedure begin TProductionRules.ValidateLimits(0, 10) end, EProductionRule);
end;

initialization
  TDUnitX.RegisterTestFixture(TProductionRuleTests);

end.
