unit RhemAliceFood.Desktop.Printing.QueueController;

// Fila de impressão: lista, escolha da impressora, envio e resultado. O servidor monta o texto.

interface

uses
  System.SysUtils, System.JSON, RhemAliceFood.Desktop.Core.Tasks, RhemAliceFood.Desktop.Printing.Gateway;

type
  IPrinterOutput = interface
    ['{C93F0B1E-2A76-48D5-B4E9-61D7A5C80F32}']
    procedure SendText(const APrinter, AContent: string);
    procedure SendNetworkText(const AHost: string; const APort: Integer; const AContent: string);
    procedure PrintDanfe(const AXml: string; const ALogo: TBytes; const AMediaType, APrinter: string);
  end;

  TQueueController = class
  private
    FListTasks, FActionTasks: ITaskRunner;
    FGateway: TFunc<IPrintingGateway>;
    FOutput: IPrinterOutput;
    procedure Report(const AJobId, AStatus, AError, ADone: string);
    procedure PrintFiscal(const AJob: TJSONObject);
    // False quando não há impressora (AError vazio) ou a impressão falhou (AError).
    function Send(const AJob: TJSONObject; out AError: string): Boolean;
    procedure PrintOne(const AJob: TJSONObject; const ADone: string; const AAutomatic: Boolean);
  public
    OnStatus: TProc<string>;
    // Linhas já com os rótulos.
    OnJobs: TProc<TJSONArray>;
    // A lista precisa ser relida (a tela informa o filtro escolhido).
    OnChanged: TProc;
    OnReprinted: TProc;
    // Impressora do caixa desta estação ('' = nenhuma).
    CashPrinter: string;
    constructor Create(const AListTasks, AActionTasks: ITaskRunner; const AGateway: TFunc<IPrintingGateway>;
      const AOutput: IPrinterOutput);
    destructor Destroy; override;
    // AFilter: índice da aba (Em aberto, Impressos, Todos).
    procedure Load(const AFilter: Integer);
    procedure Print(const AJob: TJSONObject);
    // Um trabalho pendente por vez: o resultado recarrega a fila, que imprime o próximo.
    procedure AutoPrint(const AJobs: TArray<TJSONObject>);
    procedure MarkPrinted(const AJobId: string);
    procedure Reprint(const AJobId: string);
  end;

function JobKindLabel(const AKind: string): string;
// Título e descrição da prévia.
function JobTitle(const AJob: TJSONObject): string;
function JobDestination(const AJob: TJSONObject; const ACashPrinterCaption: string): string;
procedure LabelJobRows(const ARows: TJSONArray);

implementation

uses
  System.NetEncoding, RhemAliceFood.Desktop.Core.Api;

const
  StatusFilters: array[0..2] of string = ('open', 'printed', '');
  NoPrinterMessage = 'Sem impressora configurada: confira a prévia e marque como impresso.';

function JobKindLabel(const AKind: string): string;
begin
  if AKind = 'production' then Result := 'Produção'
  else if AKind = 'bill' then Result := 'Pré-conta'
  else if AKind = 'receipt' then Result := 'Comprovante'
  else if AKind = 'fiscal' then Result := 'NFC-e (DANFE)'
  else Result := AKind;
end;

function JobStatusLabel(const AStatus: string): string;
begin
  if AStatus = 'pending' then Result := 'Pendente'
  else if AStatus = 'printed' then Result := 'Impresso'
  else if AStatus = 'failed' then Result := 'Falhou'
  else Result := AStatus;
end;

function JobTitle(const AJob: TJSONObject): string;
begin
  Result := Format('Pedido %d · %s', [JsonInt(AJob, 'order_number'), JobKindLabel(JsonText(AJob, 'kind'))]);
end;

function JobDestination(const AJob: TJSONObject; const ACashPrinterCaption: string): string;
begin
  if JsonText(AJob, 'printer_name') <> '' then
    Result := 'Impressora: ' + JsonText(AJob, 'printer_name')
  else if JsonText(AJob, 'printer_host') <> '' then
    Result := Format('Impressora de rede: %s:%d', [JsonText(AJob, 'printer_host'), JsonInt(AJob, 'printer_port')])
  else if JsonText(AJob, 'production_sector_id') = '' then
    Result := 'Impressora do caixa: ' + ACashPrinterCaption
  else
    Result := 'Setor sem impressora: só prévia.';
  if JsonText(AJob, 'last_error') <> '' then
    Result := Result + ' · Última falha: ' + JsonText(AJob, 'last_error');
end;

procedure LabelJobRows(const ARows: TJSONArray);
var
  Item: TJSONValue;
  Row: TJSONObject;
  Sector: string;
begin
  for Item in ARows do
  begin
    Row := Item as TJSONObject;
    Row.AddPair('kind_label', JobKindLabel(JsonText(Row, 'kind')));
    Row.AddPair('status_label', JobStatusLabel(JsonText(Row, 'status')));
    Sector := JsonText(Row, 'sector_name');
    if Sector = '' then
      Sector := 'Caixa';
    if JsonBool(Row, 'reprint') then
      Sector := Sector + ' (reimpressão)';
    Row.AddPair('sector_label', Sector);
  end;
end;

function IsDanfe(const AJob: TJSONObject): Boolean;
begin
  Result := (JsonText(AJob, 'kind') = 'fiscal') and (JsonText(AJob, 'fiscal_document_id') <> '');
end;

constructor TQueueController.Create(const AListTasks, AActionTasks: ITaskRunner;
  const AGateway: TFunc<IPrintingGateway>; const AOutput: IPrinterOutput);
begin
  inherited Create;
  FListTasks := AListTasks;
  FActionTasks := AActionTasks;
  FGateway := AGateway;
  FOutput := AOutput;
end;

destructor TQueueController.Destroy;
begin
  FListTasks := nil;
  FActionTasks := nil;
  inherited;
end;

procedure TQueueController.Load(const AFilter: Integer);
var
  Gateway: IPrintingGateway;
  Status: string;
  Data: TJSONObject;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Status := StatusFilters[AFilter];
  Data := nil;
  FListTasks.Run(
    procedure
    begin
      Data := Gateway.Jobs(Status);
    end,
    procedure(AError: string)
    var
      Rows: TJSONArray;
    begin
      try
        if AError <> '' then
        begin
          OnStatus(AError);
          Exit;
        end;
        Rows := Data.GetValue('data') as TJSONArray;
        LabelJobRows(Rows);
        OnStatus(Format('%d trabalho(s) na lista.', [Rows.Count]));
        OnJobs(Rows);
      finally
        FreeAndNil(Data);
      end;
    end);
end;

function TQueueController.Send(const AJob: TJSONObject; out AError: string): Boolean;
begin
  AError := '';
  Result := True;
  try
    if JsonText(AJob, 'printer_name') <> '' then
      FOutput.SendText(JsonText(AJob, 'printer_name'), JsonText(AJob, 'content'))
    else if JsonText(AJob, 'printer_host') <> '' then
      FOutput.SendNetworkText(JsonText(AJob, 'printer_host'), JsonInt(AJob, 'printer_port'),
        JsonText(AJob, 'content'))
    else if (JsonText(AJob, 'production_sector_id') = '') and (CashPrinter <> '') then
      FOutput.SendText(CashPrinter, JsonText(AJob, 'content'))
    else
      Result := False;
  except
    on E: Exception do
    begin
      AError := E.Message;
      Result := False;
    end;
  end;
end;

procedure TQueueController.PrintOne(const AJob: TJSONObject; const ADone: string; const AAutomatic: Boolean);
var
  Error, Id: string;
begin
  Id := JsonText(AJob, 'id');
  if Send(AJob, Error) then
    Report(Id, 'printed', '', ADone)
  else if Error <> '' then
    Report(Id, 'failed', Error, 'Falha na impressão: ' + Error)
  else if not AAutomatic then
    OnStatus(NoPrinterMessage);
end;

procedure TQueueController.Print(const AJob: TJSONObject);
begin
  if AJob = nil then
    Exit;
  if IsDanfe(AJob) then
    PrintFiscal(AJob)
  else
    PrintOne(AJob, 'Impresso.', False);
end;

procedure TQueueController.AutoPrint(const AJobs: TArray<TJSONObject>);
var
  Job: TJSONObject;
begin
  for Job in AJobs do
    if JsonText(Job, 'status') = 'pending' then
    begin
      if not IsDanfe(Job) then
        PrintOne(Job, Format('Pedido %d impresso.', [JsonInt(Job, 'order_number')]), True)
      // Automático só com impressora: a prévia do Fortes pararia a fila esperando o operador.
      else if (JsonText(Job, 'printer_name') <> '') or (CashPrinter <> '') then
        PrintFiscal(Job);
      Exit;
    end;
end;

procedure TQueueController.Report(const AJobId, AStatus, AError, ADone: string);
var
  Gateway: IPrintingGateway;
  Id, Done, Text: string;
  Body: TJSONObject;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Body := TJSONObject.Create;
  try
    Body.AddPair('status', AStatus);
    if AError <> '' then
      Body.AddPair('error', Copy(AError, 1, 250));
    Text := Body.ToJSON;
  finally
    Body.Free;
  end;
  Id := AJobId;
  Done := ADone;
  FActionTasks.Run(
    procedure
    begin
      Gateway.ReportJob(Id, Text);
    end,
    procedure(AFailure: string)
    begin
      if AFailure <> '' then
        OnStatus(AFailure)
      else
        OnStatus(Done);
      OnChanged();
    end);
end;

procedure TQueueController.PrintFiscal(const AJob: TJSONObject);
var
  Gateway: IPrintingGateway;
  JobId, DocumentId, Printer, Xml: string;
  Logo: TBytes;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  JobId := JsonText(AJob, 'id');
  DocumentId := JsonText(AJob, 'fiscal_document_id');
  // A nota sai na impressora do setor (se houver) ou na do caixa; sem nenhuma, prévia do Fortes.
  Printer := JsonText(AJob, 'printer_name');
  if Printer = '' then
    Printer := CashPrinter;
  Logo := nil;
  OnStatus('Preparando o DANFE...');
  FActionTasks.Run(
    procedure
    begin
      Xml := Gateway.DocumentXml(DocumentId);
      if not Gateway.TryLogo(Logo) then
        Logo := nil;
    end,
    procedure(AError: string)
    var
      MediaType: string;
    begin
      if AError <> '' then
      begin
        Report(JobId, 'failed', AError, 'DANFE não impresso: ' + AError);
        Exit;
      end;
      MediaType := '';
      if Length(Logo) > 1 then
        if Logo[0] = $89 then MediaType := 'image/png'
        else if Logo[0] = $FF then MediaType := 'image/jpeg'
        else MediaType := 'image/bmp';
      try
        FOutput.PrintDanfe(Xml, Logo, MediaType, Printer);
      except
        on E: Exception do
        begin
          Report(JobId, 'failed', E.Message, 'Falha no DANFE: ' + E.Message);
          Exit;
        end;
      end;
      if Printer = '' then
        OnStatus('DANFE aberto na prévia. Imprima por lá e marque como impresso.')
      else
        Report(JobId, 'printed', '', 'DANFE impresso.');
    end);
end;

procedure TQueueController.MarkPrinted(const AJobId: string);
begin
  Report(AJobId, 'printed', '', 'Marcado como impresso.');
end;

procedure TQueueController.Reprint(const AJobId: string);
var
  Gateway: IPrintingGateway;
  Id: string;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Id := AJobId;
  FActionTasks.Run(
    procedure
    begin
      Gateway.Reprint(Id);
    end,
    procedure(AError: string)
    begin
      if AError <> '' then
        OnStatus(AError)
      else
        OnStatus('Reimpressão na fila.');
      OnReprinted();
    end);
end;

end.
