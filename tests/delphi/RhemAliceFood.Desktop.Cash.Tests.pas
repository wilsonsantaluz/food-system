unit RhemAliceFood.Desktop.Cash.Tests;

// Controller e montagem do resumo do caixa, com gateway falso.

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.JSON, System.Generics.Collections, RhemAliceFood.Desktop.Cash.Gateway,
  RhemAliceFood.Desktop.Cash.Controller;

type
  [TestFixture]
  TCashControllerTests = class
  private
    FController: TCashController;
    FGateway: ICashGateway;
    FStatus: string;
    FOpened, FClosed: Integer;
  public
    [Setup] procedure Setup;
    [TearDown] procedure TearDown;
    [Test] procedure InvalidOpeningDoesNotCallTheApi;
    [Test] procedure OpeningShowsTheSessionAndSkipsOnAccountMethods;
    [Test] procedure ClosingSendsTheSessionVersion;
    [Test] procedure SummarySeparatesEntriesAndExits;
  end;

implementation

uses
  RhemAliceFood.Desktop.TestSupport, RhemAliceFood.Desktop.Cash.Grid;

const
  OpenSession =
    '{"id":"s1","version":3,"status":"open","opening_cents":1000,"expected_cents":1400,' +
    '"totals":[{"method_code":"DIN","expected_cents":1400}],"movements":[' +
    '{"kind":"payment","amount_cents":600,"method_description":"Dinheiro"},' +
    '{"kind":"withdrawal","amount_cents":200,"reason":"banco"}]}';

type
  TFakeGateway = class(TInterfacedObject, ICashGateway)
  public
    Opened, ClosedVersion: Integer;
    function Current: TJSONObject;
    function PaymentMethods: TJSONObject;
    function Open(const AOpeningCents: Int64; const ANote: string): TJSONObject;
    function AddMovement(const ASessionId: string; const AInput: TCashMovementInput): TJSONObject;
    function Close(const ASessionId: string; const AVersion: Integer; const AInput: TCashCloseInput): TJSONObject;
  end;

function Json(const AText: string): TJSONObject;
begin
  Result := TJSONObject.ParseJSONValue(AText) as TJSONObject;
end;

function TFakeGateway.Current: TJSONObject;
begin
  Result := nil;
end;

function TFakeGateway.PaymentMethods: TJSONObject;
begin
  Result := Json('{"data":[{"id":"m1","description":"Dinheiro","on_account":false},' +
    '{"id":"m2","description":"Fiado","on_account":true}]}');
end;

function TFakeGateway.Open(const AOpeningCents: Int64; const ANote: string): TJSONObject;
begin
  Inc(Opened);
  Result := Json(OpenSession);
end;

function TFakeGateway.AddMovement(const ASessionId: string; const AInput: TCashMovementInput): TJSONObject;
begin
  Result := Json(OpenSession);
end;

function TFakeGateway.Close(const ASessionId: string; const AVersion: Integer;
  const AInput: TCashCloseInput): TJSONObject;
begin
  ClosedVersion := AVersion;
  Result := Json('{"status":"closed"}');
end;

procedure TCashControllerTests.Setup;
begin
  FStatus := '';
  FOpened := 0;
  FClosed := 0;
  FGateway := TFakeGateway.Create;
  FController := TCashController.Create(TImmediateRunner.Create, TImmediateRunner.Create,
    function: ICashGateway
    begin
      Result := FGateway;
    end);
  FController.OnStatus := procedure(AText: string) begin FStatus := AText; end;
  FController.OnOpen := procedure(ASession: TJSONObject) begin Inc(FOpened); end;
  FController.OnClosed := procedure(ALast: TJSONObject) begin Inc(FClosed); end;
end;

procedure TCashControllerTests.TearDown;
begin
  FreeAndNil(FController);
  FGateway := nil;
end;

procedure TCashControllerTests.InvalidOpeningDoesNotCallTheApi;
begin
  Assert.IsFalse(FController.Open('abc', ''));
  Assert.AreEqual(0, TFakeGateway(FGateway).Opened);
end;

procedure TCashControllerTests.OpeningShowsTheSessionAndSkipsOnAccountMethods;
begin
  Assert.IsTrue(FController.Open('10,00', ''));
  Assert.IsTrue(FController.IsOpen);
  Assert.AreEqual(1, FOpened);
  Assert.AreEqual(1, Integer(FController.Methods.Count));
  Assert.AreEqual('Caixa aberto.', FStatus);
end;

procedure TCashControllerTests.ClosingSendsTheSessionVersion;
begin
  FController.Open('10,00', '');
  FController.Close(Default(TCashCloseInput));
  Assert.AreEqual(3, TFakeGateway(FGateway).ClosedVersion);
  Assert.IsFalse(FController.IsOpen);
  Assert.AreEqual(1, FClosed);
end;

procedure TCashControllerTests.SummarySeparatesEntriesAndExits;
var
  Session: TJSONObject;
  Rows: TJSONArray;
begin
  Session := Json(OpenSession);
  try
    Rows := CashSummaryRows(Session);
    try
      // inicial, Dinheiro, sangria, saldo em dinheiro e saldo total
      Assert.AreEqual(5, Integer(Rows.Count));
      Assert.AreEqual('200', (Rows.Items[2] as TJSONObject).GetValue('value_cents').Value);
      Assert.AreEqual('1400', (Rows.Items[4] as TJSONObject).GetValue('value_cents').Value);
    finally
      Rows.Free;
    end;
  finally
    Session.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TCashControllerTests);

end.
