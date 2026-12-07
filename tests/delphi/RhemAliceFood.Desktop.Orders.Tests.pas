unit RhemAliceFood.Desktop.Orders.Tests;

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.JSON,
  RhemAliceFood.Desktop.Orders.View, RhemAliceFood.Desktop.Orders.EntryControllers;

type
  [TestFixture]
  TOrdersPresentationTests = class
  public
    [Test] procedure FinishedOrdersLeaveTheTabs;
    [Test] procedure PickupSkipsTheDeliveryRoute;
    [Test] procedure SalonOrderNeedsATable;
    [Test] procedure DiscountNeedsAReason;
    [Test] procedure ChangeIsOnlyAllowedByCashMethods;
  end;

implementation

uses
  RhemAliceFood.Desktop.Core.Fields;

function Json(const AText: string): TJSONValue;
begin
  Result := TJSONObject.ParseJSONValue(AText);
end;

procedure TOrdersPresentationTests.FinishedOrdersLeaveTheTabs;
var
  Orders: TJSONValue;
  Tabs: TArray<TOrderTab>;
begin
  Orders := Json('[{"id":"1","number":1,"status":"open","channel":"counter"},' +
    '{"id":"2","number":2,"status":"paid","channel":"delivery","stage":"delivered"},' +
    '{"id":"3","number":3,"status":"paid","channel":"pickup","stage":"ready"}]');
  try
    Tabs := OrderTabs(Orders as TJSONArray);
    Assert.AreEqual(2, Integer(Length(Tabs)));
    Assert.AreEqual('3', Tabs[1].Id);
  finally
    Orders.Free;
  end;
end;

procedure TOrdersPresentationTests.PickupSkipsTheDeliveryRoute;
begin
  Assert.AreEqual('picked_up', NextStage('pickup', 'ready'));
  Assert.AreEqual('dispatched', NextStage('delivery', 'ready'));
  Assert.AreEqual('', NextStage('salon', ''));
end;

procedure TOrdersPresentationTests.SalonOrderNeedsATable;
var
  Data: TNewOrderData;
begin
  Data := Default(TNewOrderData);
  Data.Channel := 'salon';
  Assert.WillRaise(
    procedure
    begin
      NewOrderBody(Data);
    end, EFieldError);
end;

procedure TOrdersPresentationTests.DiscountNeedsAReason;
begin
  try
    CloseBody(True, True, '5,00', '');
    Assert.Fail('esperava motivo obrigatório');
  except
    on E: EFieldError do
      Assert.AreNotEqual('', E.HintFor('reason'));
  end;
end;

procedure TOrdersPresentationTests.ChangeIsOnlyAllowedByCashMethods;
var
  Method: TJSONValue;
  Input: TPaymentInput;
begin
  Method := Json('{"id":"pix","allows_change":false}');
  try
    Input := Default(TPaymentInput);
    Input.Amount := '20,00';
    Assert.WillRaise(
      procedure
      begin
        PaymentEntryOf(pekPix, Method as TJSONObject, 1000, Input);
      end, EFieldError);
  finally
    Method.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TOrdersPresentationTests);

end.
