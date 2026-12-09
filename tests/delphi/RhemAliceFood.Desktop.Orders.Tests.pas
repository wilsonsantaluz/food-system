unit RhemAliceFood.Desktop.Orders.Tests;

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.JSON, System.Generics.Collections,
  RhemAliceFood.Desktop.Orders.View, RhemAliceFood.Desktop.Orders.EntryControllers,
  RhemAliceFood.Desktop.Orders.Gateway, RhemAliceFood.Desktop.Core.Tasks;

type
  [TestFixture]
  TOrdersPresentationTests = class
  public
    [Test] procedure FinishedOrdersLeaveTheTabs;
    [Test] procedure PickupSkipsTheDeliveryRoute;
    [Test] procedure SalonOrderNeedsATable;
    [Test] procedure DiscountNeedsAReason;
    [Test] procedure ChangeIsOnlyAllowedByCashMethods;
    [Test] procedure PickerListsOneRowPerSize;
    [Test] procedure PickerSendsTheChosenSize;
  end;

implementation

uses
  RhemAliceFood.Desktop.Core.Fields, RhemAliceFood.Desktop.TestSupport;

function Json(const AText: string): TJSONValue;
begin
  Result := TJSONObject.ParseJSONValue(AText);
end;

type
  // Só grava o corpo do lançamento de item; o resto do gateway não é usado nestes testes.
  TRecordingGateway = class(TInterfacedObject, IOrdersGateway)
  public
    Body: string;
    function Lookups: TJSONObject;
    function List: TJSONObject;
    function Order(const AOrderId: string): TJSONObject;
    function CreateOrder(const ABody: string): TJSONObject;
    function Action(const AOrderId, ASuffix, ABody: string; const AVersion: Integer): TJSONObject;
    procedure Print(const AOrderId, AKind: string);
    function ItemOptions(const AProductId: string): TJSONObject;
    procedure AddItem(const AOrderId, ABody: string);
    function AddPayment(const AOrderId, ABody: string): TJSONObject;
    function HasOpenCash: Boolean;
    function SearchCustomers(const AText: string; const APageSize: Integer): TJSONObject;
    function CustomerAddresses(const ACustomerId: string): TJSONObject;
    function CustomerAccount(const ACustomerId: string): TJSONObject;
    function CardOptions: TJSONObject;
    function CardPayments(const AOrderId: string): TJSONObject;
    function StartCardPayment(const AOrderId, ABody: string): TJSONObject;
    function CardCommand(const AId, AVerb: string): TJSONObject;
  end;

function TRecordingGateway.Lookups: TJSONObject; begin Result := TJSONObject.Create; end;
function TRecordingGateway.List: TJSONObject; begin Result := TJSONObject.Create; end;
function TRecordingGateway.Order(const AOrderId: string): TJSONObject; begin Result := TJSONObject.Create; end;
function TRecordingGateway.CreateOrder(const ABody: string): TJSONObject; begin Result := TJSONObject.Create; end;
function TRecordingGateway.Action(const AOrderId, ASuffix, ABody: string; const AVersion: Integer): TJSONObject;
begin Result := TJSONObject.Create; end;
procedure TRecordingGateway.Print(const AOrderId, AKind: string); begin end;
function TRecordingGateway.ItemOptions(const AProductId: string): TJSONObject;
begin
  Result := TJSONObject.Create.AddPair('data', TJSONArray.Create);
end;
procedure TRecordingGateway.AddItem(const AOrderId, ABody: string); begin Body := ABody; end;
function TRecordingGateway.AddPayment(const AOrderId, ABody: string): TJSONObject; begin Result := TJSONObject.Create; end;
function TRecordingGateway.HasOpenCash: Boolean; begin Result := True; end;
function TRecordingGateway.SearchCustomers(const AText: string; const APageSize: Integer): TJSONObject;
begin Result := TJSONObject.Create; end;
function TRecordingGateway.CustomerAddresses(const ACustomerId: string): TJSONObject; begin Result := TJSONObject.Create; end;
function TRecordingGateway.CustomerAccount(const ACustomerId: string): TJSONObject; begin Result := TJSONObject.Create; end;
function TRecordingGateway.CardOptions: TJSONObject; begin Result := TJSONObject.Create; end;
function TRecordingGateway.CardPayments(const AOrderId: string): TJSONObject; begin Result := TJSONObject.Create; end;
function TRecordingGateway.StartCardPayment(const AOrderId, ABody: string): TJSONObject; begin Result := TJSONObject.Create; end;
function TRecordingGateway.CardCommand(const AId, AVerb: string): TJSONObject; begin Result := TJSONObject.Create; end;

procedure TOrdersPresentationTests.PickerListsOneRowPerSize;
var
  Menu: TJSONValue;
  Rows: TJSONArray;
begin
  Menu := Json('[{"product_id":"p1","description":"Pizza","amount_cents":3000,"has_sizes":true,' +
    '"sizes":[{"id":"s1","name":"Pequena","amount_cents":3000},{"id":"s2","name":"Grande","amount_cents":5000}]},' +
    '{"product_id":"p2","description":"Suco","amount_cents":800,"has_sizes":false,"sizes":[]}]');
  try
    Rows := ExpandMenuBySize(Menu as TJSONArray);
    try
      Assert.AreEqual(3, Rows.Count);
      Assert.AreEqual('Pizza · Pequena', Rows.Items[0].GetValue<string>('description'));
      Assert.AreEqual('s2', Rows.Items[1].GetValue<string>('size_id'));
      Assert.AreEqual(Int64(5000), Rows.Items[1].GetValue<Int64>('amount_cents'));
      Assert.AreEqual('Suco', Rows.Items[2].GetValue<string>('description'));
      Assert.IsNull(Rows.Items[2].FindValue('size_id'));
    finally
      Rows.Free;
    end;
  finally
    Menu.Free;
  end;
end;

procedure TOrdersPresentationTests.PickerSendsTheChosenSize;
var
  Gateway: TRecordingGateway;
  Keep: IOrdersGateway;
  Controller: TItemPickerController;
  Sent: TJSONValue;
begin
  Gateway := TRecordingGateway.Create;
  Keep := Gateway; // a interface mantém o objeto vivo
  Controller := TItemPickerController.Create(TImmediateRunner.Create, TImmediateRunner.Create,
    function: IOrdersGateway begin Result := Gateway; end, 'o1');
  try
    Controller.OnStatus := procedure(AText: string) begin end;
    Controller.OnOptions := procedure(ARows: TJSONArray) begin end;
    Controller.OnAdded := procedure begin end;
    Controller.SelectProduct('p1', 's2');
    Assert.IsTrue(Controller.Add('2', 'Pizza · Grande', []));
    Sent := TJSONObject.ParseJSONValue(Gateway.Body);
    try
      Assert.AreEqual('s2', Sent.GetValue<string>('size_id'));
      Assert.AreEqual('p1', Sent.GetValue<string>('product_id'));
    finally
      Sent.Free;
    end;
    // Produto sem tamanho não manda size_id.
    Controller.SelectProduct('p2');
    Assert.IsTrue(Controller.Add('1', 'Suco', []));
    Sent := TJSONObject.ParseJSONValue(Gateway.Body);
    try
      Assert.IsNull(Sent.FindValue('size_id'));
    finally
      Sent.Free;
    end;
  finally
    Controller.Free;
  end;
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
