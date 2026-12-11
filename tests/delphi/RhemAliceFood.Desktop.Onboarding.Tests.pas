unit RhemAliceFood.Desktop.Onboarding.Tests;

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.Generics.Collections,
  RhemAliceFood.Desktop.Onboarding.Controller, RhemAliceFood.Desktop.Onboarding.Gateway;

type
  [TestFixture]
  TOnboardingTests = class
  public
    [Test] procedure StepsValidateTheirFields;
    [Test] procedure SummaryNamesWhatWillBeCreated;
    [Test] procedure ExecuteCreatesEverythingInOrder;
    [Test] procedure RetryContinuesWithoutDuplicating;
    [Test] procedure ZeroTablesAndCardsAreSkipped;
    [Test] procedure DemoLoadsThroughTheGatewayAndFinishes;
    [Test] procedure TabletIsCreatedAndPairedAfterTheCards;
  end;

implementation

uses
  RhemAliceFood.Desktop.TestSupport;

type
  TFakeGateway = class(TInterfacedObject, IOnboardingGateway)
  public
    Calls: TList<string>;
    FailOnTable: Integer;
    constructor Create;
    destructor Destroy; override;
    function CreateGroup(const AName: string): string;
    function CreateCompany(const AGroupId, AName: string): string;
    function CreateEstablishment(const ACompanyId, AName: string): string;
    function CreateRoom(const AEstablishmentId, AName: string): string;
    procedure CreateTable(const AEstablishmentId, ARoomId, AIdentification: string);
    procedure CreateTabCards(const AEstablishmentId, APrefix: string; const AFrom, ATo, AWidth: Integer);
    procedure LoadDemo;
    function CreateTerminal(const AEstablishmentId, AName: string): string;
    function NewPairingCode(const AEstablishmentId, ATerminalId: string): string;
  end;

constructor TFakeGateway.Create;
begin
  inherited Create;
  Calls := TList<string>.Create;
end;

destructor TFakeGateway.Destroy;
begin
  Calls.Free;
  inherited;
end;

function TFakeGateway.CreateGroup(const AName: string): string;
begin
  Calls.Add('group:' + AName);
  Result := 'g1';
end;

function TFakeGateway.CreateCompany(const AGroupId, AName: string): string;
begin
  Calls.Add('company:' + AGroupId + ':' + AName);
  Result := 'c1';
end;

function TFakeGateway.CreateEstablishment(const ACompanyId, AName: string): string;
begin
  Calls.Add('establishment:' + ACompanyId + ':' + AName);
  Result := 'e1';
end;

function TFakeGateway.CreateRoom(const AEstablishmentId, AName: string): string;
begin
  Calls.Add('room:' + AEstablishmentId + ':' + AName);
  Result := 'r1';
end;

procedure TFakeGateway.CreateTable(const AEstablishmentId, ARoomId, AIdentification: string);
begin
  if (FailOnTable > 0) and (AIdentification = IntToStr(FailOnTable)) then
  begin
    FailOnTable := 0;
    raise Exception.Create('falha de rede');
  end;
  Calls.Add('table:' + ARoomId + ':' + AIdentification);
end;

function TFakeGateway.CreateTerminal(const AEstablishmentId, AName: string): string;
begin
  Calls.Add('terminal:' + AName);
  Result := 'term-1';
end;

function TFakeGateway.NewPairingCode(const AEstablishmentId, ATerminalId: string): string;
begin
  Calls.Add('code:' + ATerminalId);
  Result := '4821';
end;

procedure TFakeGateway.LoadDemo;
begin
  Calls.Add('demo');
end;

procedure TFakeGateway.CreateTabCards(const AEstablishmentId, APrefix: string; const AFrom, ATo, AWidth: Integer);
begin
  Calls.Add(Format('cards:%s:%s:%d-%d:%d', [AEstablishmentId, APrefix, AFrom, ATo, AWidth]));
end;

function FullPlan: TOnboardingPlan;
begin
  Result := Default(TOnboardingPlan);
  Result.GroupName := ' Família Silva ';
  Result.CompanyName := 'Silva Alimentos';
  Result.EstablishmentName := 'Pizzaria Centro';
  Result.RoomName := 'Salão';
  Result.TableCount := 3;
  Result.CardPrefix := 'REST-';
  Result.CardCount := 20;
end;

procedure TOnboardingTests.StepsValidateTheirFields;
var
  Plan: TOnboardingPlan;
  Field: string;
begin
  Plan := FullPlan;
  Assert.AreEqual('', TOnboardingController.ValidateStep(osGroup, Plan, Field));
  Plan.GroupName := '  ';
  Assert.AreNotEqual('', TOnboardingController.ValidateStep(osGroup, Plan, Field));
  Assert.AreEqual('group', Field);
  Plan := FullPlan;
  Plan.EstablishmentName := '';
  TOnboardingController.ValidateStep(osEstablishment, Plan, Field);
  Assert.AreEqual('establishment', Field);
  Plan := FullPlan;
  Plan.TableCount := 100;
  TOnboardingController.ValidateStep(osFloor, Plan, Field);
  Assert.AreEqual('tables', Field);
  Plan.TableCount := 5;
  Plan.RoomName := '';
  TOnboardingController.ValidateStep(osFloor, Plan, Field);
  Assert.AreEqual('room', Field);
  Plan.TableCount := 0; // sem mesas, o ambiente não é exigido
  Assert.AreEqual('', TOnboardingController.ValidateStep(osFloor, Plan, Field));
  Plan := FullPlan;
  Plan.CardPrefix := 'RE ST';
  TOnboardingController.ValidateStep(osCards, Plan, Field);
  Assert.AreEqual('prefix', Field);
  Plan.CardPrefix := 'REST-';
  Plan.CardCount := 501;
  TOnboardingController.ValidateStep(osCards, Plan, Field);
  Assert.AreEqual('cards', Field);
  Plan.CardCount := 0; // sem cartões, o prefixo não é exigido
  Plan.CardPrefix := '';
  Assert.AreEqual('', TOnboardingController.ValidateStep(osCards, Plan, Field));
end;

procedure TOnboardingTests.SummaryNamesWhatWillBeCreated;
var
  Text: string;
begin
  Text := TOnboardingController.Summary(FullPlan);
  Assert.IsTrue(Text.Contains('Família Silva'));
  Assert.IsTrue(Text.Contains('3 mesa(s)'));
  Assert.IsTrue(Text.Contains('REST-001 e REST-020'));
end;

procedure TOnboardingTests.ExecuteCreatesEverythingInOrder;
var
  Gateway: TFakeGateway;
  Controller: TOnboardingController;
  Finished: Boolean;
  Interface_: IOnboardingGateway;
begin
  Gateway := TFakeGateway.Create;
  Interface_ := Gateway;
  Controller := TOnboardingController.Create(TImmediateRunner.Create,
    function: IOnboardingGateway begin Result := Interface_; end);
  try
    Finished := False;
    Controller.OnFinished := procedure begin Finished := True; end;
    Controller.Execute(FullPlan);
    Assert.IsTrue(Finished);
    Assert.AreEqual('group:Família Silva', Gateway.Calls[0]);
    Assert.AreEqual('company:g1:Silva Alimentos', Gateway.Calls[1]);
    Assert.AreEqual('establishment:c1:Pizzaria Centro', Gateway.Calls[2]);
    Assert.AreEqual('room:e1:Salão', Gateway.Calls[3]);
    Assert.AreEqual('table:r1:1', Gateway.Calls[4]);
    Assert.AreEqual('table:r1:3', Gateway.Calls[6]);
    Assert.AreEqual('cards:e1:REST-:1-20:3', Gateway.Calls[7]);
    Assert.AreEqual(8, Gateway.Calls.Count);
  finally
    Controller.Free;
  end;
end;

procedure TOnboardingTests.RetryContinuesWithoutDuplicating;
var
  Gateway: TFakeGateway;
  Controller: TOnboardingController;
  Interface_: IOnboardingGateway;
  Finished: Boolean;
  Status: string;
begin
  Gateway := TFakeGateway.Create;
  Interface_ := Gateway;
  Gateway.FailOnTable := 2;
  Controller := TOnboardingController.Create(TImmediateRunner.Create,
    function: IOnboardingGateway begin Result := Interface_; end);
  try
    Finished := False;
    Controller.OnFinished := procedure begin Finished := True; end;
    Controller.OnStatus := procedure(AText: string) begin Status := AText; end;
    Controller.Execute(FullPlan);
    Assert.IsFalse(Finished);
    Assert.IsTrue(Status.Contains('Mesa 2'), Status);
    Controller.Execute(FullPlan);
    Assert.IsTrue(Finished);
    // grupo, empresa, filial e ambiente uma vez só; mesas 1..3 e cartões uma vez só
    Assert.AreEqual(8, Gateway.Calls.Count);
  finally
    Controller.Free;
  end;
end;

procedure TOnboardingTests.ZeroTablesAndCardsAreSkipped;
var
  Gateway: TFakeGateway;
  Controller: TOnboardingController;
  Interface_: IOnboardingGateway;
  Plan: TOnboardingPlan;
begin
  Gateway := TFakeGateway.Create;
  Interface_ := Gateway;
  Plan := FullPlan;
  Plan.TableCount := 0;
  Plan.CardCount := 0;
  Controller := TOnboardingController.Create(TImmediateRunner.Create,
    function: IOnboardingGateway begin Result := Interface_; end);
  try
    Controller.Execute(Plan);
    Assert.AreEqual(3, Gateway.Calls.Count);
  finally
    Controller.Free;
  end;
end;

procedure TOnboardingTests.DemoLoadsThroughTheGatewayAndFinishes;
var
  Gateway: TFakeGateway;
  Controller: TOnboardingController;
  Interface_: IOnboardingGateway;
  Loaded: Boolean;
begin
  Gateway := TFakeGateway.Create;
  Interface_ := Gateway;
  Loaded := False;
  Controller := TOnboardingController.Create(TImmediateRunner.Create,
    function: IOnboardingGateway begin Result := Interface_; end);
  try
    Controller.OnDemoLoaded := procedure begin Loaded := True; end;
    Controller.LoadDemo;
    Assert.AreEqual(1, Gateway.Calls.Count);
    Assert.AreEqual('demo', Gateway.Calls[0]);
    Assert.IsTrue(Loaded);
  finally
    Controller.Free;
  end;
end;

procedure TOnboardingTests.TabletIsCreatedAndPairedAfterTheCards;
var
  Gateway: TFakeGateway;
  Controller: TOnboardingController;
  Interface_: IOnboardingGateway;
  Plan: TOnboardingPlan;
begin
  Gateway := TFakeGateway.Create;
  Interface_ := Gateway;
  Plan := FullPlan;
  Plan.TabletName := 'Tablet mesa 1';
  Controller := TOnboardingController.Create(TImmediateRunner.Create,
    function: IOnboardingGateway begin Result := Interface_; end);
  try
    Controller.Execute(Plan);
    Assert.AreEqual('terminal:Tablet mesa 1', Gateway.Calls[Gateway.Calls.Count - 2]);
    Assert.AreEqual('code:term-1', Gateway.Calls[Gateway.Calls.Count - 1]);
    Assert.AreEqual('4821', Controller.PairingCode);
  finally
    Controller.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TOnboardingTests);

end.
