unit RhemAliceFood.Delivery.Tests;

interface

uses
  DUnitX.TestFramework, RhemAliceFood.Domain.Orders.DeliveryRules, RhemAliceFood.Domain.Orders.Rules,
  RhemAliceFood.Domain.Core.Formats;

type
  {$M+}
  [TestFixture]
  TDeliveryRuleTests = class
  published
    [Test] procedure ChannelsAndStages;
    [Test] procedure StageAdvancesForwardOnly;
    [Test] procedure StagesBelongToTheirChannel;
    [Test] procedure FinalStagePerChannel;
    [Test] procedure DeliveryFeeOnlyOnDelivery;
    [Test] procedure TotalIncludesDeliveryFee;
    [Test] procedure DeliveryZoneDefaultsEstimateToZero;
  end;
  {$M-}

implementation

uses
  RhemAliceFood.Domain.Orders.Entities, RhemAliceFood.Domain.Core.Exceptions,
  System.SysUtils;

procedure TDeliveryRuleTests.ChannelsAndStages;
begin
  Assert.IsTrue(TDeliveryRules.ValidChannel('pickup'));
  Assert.IsTrue(TDeliveryRules.ValidChannel('delivery'));
  Assert.IsFalse(TDeliveryRules.ValidChannel('ifood'));
  Assert.IsFalse(TDeliveryRules.HasStages('salon'));
  Assert.IsFalse(TDeliveryRules.HasStages('counter'));
  Assert.IsTrue(TDeliveryRules.HasStages('pickup'));
  Assert.AreEqual('picked_up', TDeliveryRules.StageText(TDeliveryRules.ParseStage('picked_up')));
  Assert.WillRaiseWithMessage(procedure begin TDeliveryRules.ParseStage('cooking'); end, EDeliveryRule,
    'invalid_field:stage');
end;

procedure TDeliveryRuleTests.StageAdvancesForwardOnly;
begin
  // Pode pular etapas (iniciado → pronto), mas não volta nem repete.
  TDeliveryRules.CheckAdvance('delivery', stStarted, stReady);
  TDeliveryRules.CheckAdvance('delivery', stReady, stDelivered);
  Assert.WillRaiseWithMessage(procedure begin TDeliveryRules.CheckAdvance('delivery', stReady, stPreparing); end,
    EDeliveryRule, 'invalid_stage_transition');
  Assert.WillRaiseWithMessage(procedure begin TDeliveryRules.CheckAdvance('pickup', stReady, stReady); end,
    EDeliveryRule, 'invalid_stage_transition');
  Assert.WillRaiseWithMessage(procedure begin TDeliveryRules.CheckAdvance('pickup', stPickedUp, stReady); end,
    EDeliveryRule, 'invalid_stage_transition');
end;

procedure TDeliveryRuleTests.StagesBelongToTheirChannel;
begin
  Assert.WillRaiseWithMessage(procedure begin TDeliveryRules.CheckAdvance('pickup', stReady, stDispatched); end,
    EDeliveryRule, 'invalid_field:stage');
  Assert.WillRaiseWithMessage(procedure begin TDeliveryRules.CheckAdvance('delivery', stReady, stPickedUp); end,
    EDeliveryRule, 'invalid_field:stage');
  Assert.WillRaiseWithMessage(procedure begin TDeliveryRules.CheckAdvance('salon', stStarted, stReady); end,
    EDeliveryRule, 'stage_not_applicable');
end;

procedure TDeliveryRuleTests.FinalStagePerChannel;
begin
  Assert.AreEqual('delivered', TDeliveryRules.StageText(TDeliveryRules.FinalStage('delivery')));
  Assert.AreEqual('picked_up', TDeliveryRules.StageText(TDeliveryRules.FinalStage('pickup')));
  Assert.WillRaise(procedure begin TDeliveryRules.FinalStage('counter'); end, EDeliveryRule);
end;

procedure TDeliveryRuleTests.DeliveryFeeOnlyOnDelivery;
begin
  Assert.AreEqual(Int64(800), TDeliveryRules.DeliveryFee('delivery', 800));
  Assert.AreEqual(Int64(0), TDeliveryRules.DeliveryFee('pickup', 800));
  Assert.WillRaise(procedure begin TDeliveryRules.DeliveryFee('delivery', -1); end, EDeliveryRule);
end;

procedure TDeliveryRuleTests.TotalIncludesDeliveryFee;
begin
  // A taxa de entrega soma no total, e o desconto pode cobri-la.
  Assert.AreEqual(Int64(5800), TOrderRules.Total(5000, 0, 800, 0));
  Assert.AreEqual(Int64(0), TOrderRules.Total(5000, 0, 800, 5800));
  Assert.WillRaiseWithMessage(procedure begin TOrderRules.Total(5000, 0, 800, 5801); end, EOrderRule,
    'discount_exceeds_total');
end;

procedure TDeliveryRuleTests.DeliveryZoneDefaultsEstimateToZero;
var
  Data: TDeliveryZoneData;
  Zone: TDeliveryZone;
begin
  Data := Default(TDeliveryZoneData);
  Data.Description := 'Centro';
  Data.FeeCents := 500;
  Zone := TDeliveryZone.Create;
  try
    Zone.Define('company', 'establishment', Data, True);
    Assert.AreEqual(0, Zone.Data.EstimatedMinutes);
    Data.FeeCents := 1000000;
    Assert.WillRaise(procedure
      var
        Other: TDeliveryZone;
      begin
        Other := TDeliveryZone.Create;
        try
          Other.Define('company', 'establishment', Data, True);
        finally
          Other.Free;
        end;
      end, EDomainValidation);
  finally
    Zone.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDeliveryRuleTests);

end.
