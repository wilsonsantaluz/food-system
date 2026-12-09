unit RhemAliceFood.Desktop.Printing.Tests;

interface

uses
  DUnitX.TestFramework, System.SysUtils, System.JSON, RhemAliceFood.Desktop.Printing.Gateway,
  RhemAliceFood.Desktop.Printing.QueueController, RhemAliceFood.Desktop.Printing.NfceController,
  RhemAliceFood.Desktop.Printing.Registry;

type
  [TestFixture]
  TPrintingControllerTests = class
  public
    [Test] procedure JobWithoutPrinterIsNotReported;
    [Test] procedure CashJobGoesToTheStationPrinter;
    [Test] procedure OnlyAuthorizedNoteCanBeCancelled;
    [Test] procedure CriticalTimeMustExceedAttention;
    [Test] procedure DocumentPrintersAreNotSentRawEscPos;
  end;

implementation

uses
  RhemAliceFood.Desktop.Core.Fields, RhemAliceFood.Desktop.TestSupport, RhemAliceFood.Desktop.Printing.EscPos;

type
  TFakeGateway = class(TInterfacedObject, IPrintingGateway)
  public
    Reported: string;
    function Lookups: TJSONObject;
    function Jobs(const AStatus: string): TJSONObject;
    procedure ReportJob(const AJobId, ABody: string);
    procedure Reprint(const AJobId: string);
    function DocumentXml(const ADocumentId: string): string;
    function TryLogo(out ALogo: TBytes): Boolean;
    function Documents(const AStatus: string): TJSONObject;
    procedure Fiscal(const APath, ABody: string; const ACreated: Boolean);
  end;

  TFakeOutput = class(TInterfacedObject, IPrinterOutput)
  public
    Printer: string;
    procedure SendText(const APrinter, AContent: string);
    procedure SendNetworkText(const AHost: string; const APort: Integer; const AContent: string);
    procedure PrintDanfe(const AXml: string; const ALogo: TBytes; const AMediaType, APrinter: string);
  end;

function TFakeGateway.Lookups: TJSONObject;
begin
  Result := TJSONObject.Create;
end;

function TFakeGateway.Jobs(const AStatus: string): TJSONObject;
begin
  Result := TJSONObject.Create.AddPair('data', TJSONArray.Create);
end;

procedure TFakeGateway.ReportJob(const AJobId, ABody: string);
begin
  Reported := AJobId + ' ' + ABody;
end;

procedure TFakeGateway.Reprint(const AJobId: string);
begin
end;

function TFakeGateway.DocumentXml(const ADocumentId: string): string;
begin
  Result := '';
end;

function TFakeGateway.TryLogo(out ALogo: TBytes): Boolean;
begin
  ALogo := nil;
  Result := False;
end;

function TFakeGateway.Documents(const AStatus: string): TJSONObject;
begin
  Result := TJSONObject.Create.AddPair('data', TJSONArray.Create);
end;

procedure TFakeGateway.Fiscal(const APath, ABody: string; const ACreated: Boolean);
begin
end;

procedure TFakeOutput.SendText(const APrinter, AContent: string);
begin
  Printer := APrinter;
end;

procedure TFakeOutput.SendNetworkText(const AHost: string; const APort: Integer; const AContent: string);
begin
  Printer := AHost;
end;

procedure TFakeOutput.PrintDanfe(const AXml: string; const ALogo: TBytes; const AMediaType, APrinter: string);
begin
  Printer := APrinter;
end;

procedure RunPrint(const ACashPrinter: string; out AReported, APrinter: string);
var
  Gateway: TFakeGateway;
  Output: TFakeOutput;
  KeepGateway: IPrintingGateway;
  KeepOutput: IPrinterOutput;
  Controller: TQueueController;
  Job: TJSONValue;
begin
  Gateway := TFakeGateway.Create;
  KeepGateway := Gateway;
  Output := TFakeOutput.Create;
  KeepOutput := Output;
  Controller := TQueueController.Create(TImmediateRunner.Create, TImmediateRunner.Create,
    function: IPrintingGateway
    begin
      Result := KeepGateway;
    end, KeepOutput);
  Job := TJSONObject.ParseJSONValue('{"id":"j1","kind":"bill","content":"x"}');
  try
    Controller.OnStatus := procedure(AText: string) begin end;
    Controller.OnChanged := procedure begin end;
    Controller.CashPrinter := ACashPrinter;
    Controller.Print(Job as TJSONObject);
    AReported := Gateway.Reported;
    APrinter := Output.Printer;
  finally
    Job.Free;
    Controller.Free;
  end;
end;

procedure TPrintingControllerTests.JobWithoutPrinterIsNotReported;
var
  Reported, Printer: string;
begin
  RunPrint('', Reported, Printer);
  Assert.AreEqual('', Reported);
  Assert.AreEqual('', Printer);
end;

procedure TPrintingControllerTests.CashJobGoesToTheStationPrinter;
var
  Reported, Printer: string;
begin
  RunPrint('Caixa', Reported, Printer);
  Assert.AreEqual('Caixa', Printer);
  Assert.AreEqual('j1 {"status":"printed"}', Reported);
end;

procedure TPrintingControllerTests.OnlyAuthorizedNoteCanBeCancelled;
var
  Note: TJSONValue;
begin
  Note := TJSONObject.ParseJSONValue('{"status":"rejected"}');
  try
    Assert.IsFalse(NfceDetailOf(Note as TJSONObject).CanCancel);
    Assert.IsTrue(NfceDetailOf(Note as TJSONObject).CanRetransmit);
  finally
    Note.Free;
  end;
end;

procedure TPrintingControllerTests.DocumentPrintersAreNotSentRawEscPos;
begin
  // Chamado #4: ESC/POS cru em "Microsoft Print to PDF" gerava PDF inválido.
  Assert.IsTrue(TEscPos.IsDocumentPrinter('Microsoft Print to PDF'));
  Assert.IsTrue(TEscPos.IsDocumentPrinter('Microsoft XPS Document Writer'));
  Assert.IsFalse(TEscPos.IsDocumentPrinter('EPSON TM-T20'));
end;

procedure TPrintingControllerTests.CriticalTimeMustExceedAttention;
var
  Form: TSectorForm;
begin
  Form := Default(TSectorForm);
  Form.Name := 'Cozinha';
  Form.Columns := '48';
  Form.Attention := '20';
  Form.Critical := '10';
  try
    SectorBody(Form).Free;
    Assert.Fail('esperava erro de limite');
  except
    on E: EFieldError do
      Assert.AreNotEqual('', E.HintFor('critical'));
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TPrintingControllerTests);

end.
