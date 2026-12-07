unit RhemAliceFood.Desktop.Customers.Tests;

// Controller da tela Clientes com gateway falso e execução síncrona, sem janela.

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.JSON, RhemAliceFood.Desktop.Core.Tasks,
  RhemAliceFood.Desktop.Customers.Gateway, RhemAliceFood.Desktop.Customers.Controller;

type
  [TestFixture]
  TCustomersControllerTests = class
  private
    FController: TCustomersController;
    FGateway: ICustomersGateway;
    FStatus: string;
    function Form(const AName, ADocument, ACredit: string): TCustomerForm;
    procedure SelectCustomer(const AId: string);
  public
    [Setup] procedure Setup;
    [TearDown] procedure TearDown;
    [Test] procedure NameIsRequired;
    [Test] procedure DocumentAndCreditAreNormalized;
    [Test] procedure AddressNeedsStreetCityAndState;
    [Test] procedure SavingAddressReloadsTheList;
  end;

implementation

type
  TImmediateRunner = class(TInterfacedObject, ITaskRunner)
  public
    function Run(const AWork: TProc; const ADone: TProc<string>): Boolean;
  end;

  TFakeGateway = class(TInterfacedObject, ICustomersGateway)
  public
    Saved: TAddressRow;
    Listed: Integer;
    function ListAddresses(const ACustomerId: string): TJSONObject;
    function SaveAddress(const ARow: TAddressRow): string;
    procedure DeleteAddress(const AId: string; const AVersion: Integer);
  end;

function TImmediateRunner.Run(const AWork: TProc; const ADone: TProc<string>): Boolean;
begin
  AWork();
  ADone('');
  Result := True;
end;

function TFakeGateway.ListAddresses(const ACustomerId: string): TJSONObject;
begin
  Inc(Listed);
  Result := TJSONObject.Create;
  Result.AddPair('data', TJSONArray.Create);
end;

function TFakeGateway.SaveAddress(const ARow: TAddressRow): string;
begin
  Saved := ARow;
  Result := 'novo';
end;

procedure TFakeGateway.DeleteAddress(const AId: string; const AVersion: Integer);
begin
end;

procedure TCustomersControllerTests.Setup;
begin
  FStatus := '';
  FGateway := TFakeGateway.Create;
  FController := TCustomersController.Create(TImmediateRunner.Create,
    function: ICustomersGateway
    begin
      Result := FGateway;
    end);
  FController.OnStatus := procedure(AText: string) begin FStatus := AText; end;
  FController.OnAddressesLoading := procedure begin end;
  FController.OnAddresses := procedure(ARows: TJSONArray; ASelectId: string) begin end;
  FController.OnAddressesFailed := procedure(AText: string) begin FStatus := AText; end;
  FController.OnAddressCleared := procedure begin end;
end;

procedure TCustomersControllerTests.TearDown;
begin
  FreeAndNil(FController);
  FGateway := nil;
end;

function TCustomersControllerTests.Form(const AName, ADocument, ACredit: string): TCustomerForm;
begin
  Result := Default(TCustomerForm);
  Result.Name := AName;
  Result.Document := ADocument;
  Result.Credit := ACredit;
end;

procedure TCustomersControllerTests.SelectCustomer(const AId: string);
var
  Row: TJSONObject;
begin
  Row := TJSONObject.Create;
  try
    Row.AddPair('id', AId);
    FController.LoadCustomer(Row);
  finally
    Row.Free;
  end;
end;

procedure TCustomersControllerTests.NameIsRequired;
begin
  Assert.WillRaise(
    procedure
    begin
      FController.BuildBody(Form('  ', '', '')).Free;
    end, ECustomerField);
end;

procedure TCustomersControllerTests.DocumentAndCreditAreNormalized;
var
  Body: TJSONObject;
begin
  Body := FController.BuildBody(Form('Ana', '123.456.789-09', '1.250,50'));
  try
    Assert.AreEqual('12345678909', Body.GetValue('document').Value);
    Assert.AreEqual('125050', Body.GetValue('credit_limit_cents').Value);
    Assert.IsTrue(Body.GetValue('phone') is TJSONNull);
  finally
    Body.Free;
  end;
end;

procedure TCustomersControllerTests.AddressNeedsStreetCityAndState;
var
  Address: TAddressRow;
begin
  SelectCustomer('c1');
  Address := Default(TAddressRow);
  Address.Street := 'Rua A';
  Address.City := 'Natal';
  try
    FController.ValidateAddress(Address);
    Assert.Fail('esperava erro de UF');
  except
    on E: ECustomerField do
      Assert.IsTrue(E.Field = cfState);
  end;
end;

procedure TCustomersControllerTests.SavingAddressReloadsTheList;
var
  Address: TAddressRow;
begin
  SelectCustomer('c1');
  Address := Default(TAddressRow);
  Address.Street := 'Rua A';
  Address.City := 'Natal';
  Address.State := 'RN';
  Address.ZipCode := '59000-000';
  FController.SaveAddress(Address);
  Assert.AreEqual('c1', TFakeGateway(FGateway).Saved.CustomerId);
  Assert.AreEqual('59000000', TFakeGateway(FGateway).Saved.ZipCode);
  Assert.AreEqual(1, TFakeGateway(FGateway).Listed);
end;

initialization
  TDUnitX.RegisterTestFixture(TCustomersControllerTests);

end.
