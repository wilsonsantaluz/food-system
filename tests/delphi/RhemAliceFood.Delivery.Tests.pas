unit RhemAliceFood.Delivery.Tests;

interface

uses
  DUnitX.TestFramework, RhemAliceFood.Domain.Rules.Delivery, RhemAliceFood.Domain.Rules.Orders,
  RhemAliceFood.Domain.Rules.Resources;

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
  Input: TArray<TRawValue>;
  Values: TResourceValues;
  Active: Boolean;
begin
  SetLength(Input, 2);
  Input[0] := Default(TRawValue);
  Input[0].Name := 'description';
  Input[0].IsString := True;
  Input[0].Text := 'Centro';
  Input[1] := Default(TRawValue);
  Input[1].Name := 'fee_cents';
  Input[1].IsNumber := True;
  Input[1].IsInteger := True;
  Input[1].Number := 500;
  Values := TResourceValidator.Normalize(TResourceCatalog.ByRoute('delivery-zones'), Input, Active, False);
  Assert.AreEqual(Int64(0), TResourceValidator.ValueOf(Values, 'estimated_minutes').Number);
  Assert.IsFalse(TResourceValidator.ValueOf(Values, 'estimated_minutes').IsNull);
  Input[1].Number := 1000000;
  Assert.WillRaiseWithMessage(
    procedure begin TResourceValidator.Normalize(TResourceCatalog.ByRoute('delivery-zones'), Input, Active, False); end,
    EResourceValidation, 'invalid_field:fee_cents');
end;

initialization
  TDUnitX.RegisterTestFixture(TDeliveryRuleTests);

end.
