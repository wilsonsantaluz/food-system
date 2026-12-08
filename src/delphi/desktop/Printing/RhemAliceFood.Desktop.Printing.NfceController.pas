unit RhemAliceFood.Desktop.Printing.NfceController;

// NFC-e da filial: lista, detalhe e comandos junto à SEFAZ (executados pela API).

interface

uses
  System.SysUtils, System.JSON, RhemAliceFood.Desktop.Core.Tasks, RhemAliceFood.Desktop.Printing.Gateway;

type
  TNfceDetail = record
    Title, Description, Info: string;
    CanRetransmit, CanConsult, CanCancel, CanPrint: Boolean;
  end;

  TNfceController = class
  private
    FTasks: ITaskRunner;
    FGateway: TFunc<IPrintingGateway>;
    procedure Send(const APath, ABody, ADone: string; const ACreated: Boolean = False);
  public
    OnStatus: TProc<string>;
    OnDocuments: TProc<TJSONArray>;
    // Um comando terminou: recarregar a lista e a fila.
    OnChanged: TProc;
    constructor Create(const ATasks: ITaskRunner; const AGateway: TFunc<IPrintingGateway>);
    destructor Destroy; override;
    procedure Load(const AFilter: Integer);
    procedure Retransmit(const AId: string);
    procedure Consult(const AId: string);
    procedure Print(const AId: string);
    procedure Cancel(const AId, AReason: string);
    procedure RetransmitPending;
    // Valores: série, número inicial, número final e justificativa.
    procedure Invalidate(const AValues: TArray<string>);
  end;

// nil = nada selecionado.
function NfceDetailOf(const ADocument: TJSONObject): TNfceDetail;
procedure LabelNfceRows(const ARows: TJSONArray);

implementation

uses
  RhemAliceFood.Desktop.Core.Api;

const
  NfceFilters: array[0..4] of string = ('open', 'rejected', 'authorized', 'cancelled', '');

function NfceStatusLabel(const ADocument: TJSONObject): string;
var
  Status: string;
begin
  Status := JsonText(ADocument, 'status');
  if Status = 'pending' then Result := 'Pendente'
  else if Status = 'contingency' then Result := 'Contingência (enviar)'
  else if Status = 'authorized' then Result := 'Autorizada'
  else if Status = 'rejected' then Result := 'Rejeitada'
  else if Status = 'denied' then Result := 'Denegada'
  else if Status = 'cancelled' then Result := 'Cancelada'
  else Result := Status;
  if (Status = 'authorized') and (JsonText(ADocument, 'emission_type') = 'offline_contingency') then
    Result := 'Autorizada (contingência)';
end;

procedure LabelNfceRows(const ARows: TJSONArray);
var
  Item: TJSONValue;
  Row: TJSONObject;
  Reason: string;
begin
  for Item in ARows do
  begin
    Row := Item as TJSONObject;
    Row.AddPair('status_label', NfceStatusLabel(Row));
    Reason := JsonText(Row, 'status_reason');
    if JsonInt(Row, 'status_code') > 0 then
      Reason := IntToStr(JsonInt(Row, 'status_code')) + ' ' + Reason;
    Row.AddPair('reason_label', Reason);
  end;
end;

function NfceDetailOf(const ADocument: TJSONObject): TNfceDetail;
var
  Status: string;
begin
  Result := Default(TNfceDetail);
  if ADocument = nil then
  begin
    Result.Title := 'NFC-e';
    Result.Description := 'Selecione uma nota na lista.';
    Exit;
  end;
  Status := JsonText(ADocument, 'status');
  Result.Title := Format('NFC-e %d · série %d', [JsonInt(ADocument, 'number'), JsonInt(ADocument, 'series')]);
  Result.Description := NfceStatusLabel(ADocument) + ' · pedido ' + IntToStr(JsonInt(ADocument, 'order_number'));
  Result.Info := 'Chave: ' + JsonText(ADocument, 'access_key') + sLineBreak +
    'Protocolo: ' + JsonText(ADocument, 'protocol') + sLineBreak +
    'Retorno: ' + JsonText(ADocument, 'reason_label') + sLineBreak +
    Format('Tentativas: %d', [JsonInt(ADocument, 'attempts')]);
  if JsonText(ADocument, 'environment') = 'homologation' then
    Result.Info := Result.Info + sLineBreak + 'Ambiente de homologação (sem valor fiscal).';
  if JsonText(ADocument, 'contingency_at') <> '' then
    Result.Info := Result.Info + sLineBreak + 'Emitida em contingência offline: transmitir em até 24 horas.';
  if JsonText(ADocument, 'cancel_protocol') <> '' then
    Result.Info := Result.Info + sLineBreak + 'Cancelamento: ' + JsonText(ADocument, 'cancel_protocol') + ' - ' +
      JsonText(ADocument, 'cancel_reason');
  Result.CanRetransmit := (Status = 'pending') or (Status = 'contingency') or (Status = 'rejected');
  Result.CanConsult := JsonText(ADocument, 'access_key') <> '';
  Result.CanCancel := Status = 'authorized';
  Result.CanPrint := (Status = 'authorized') or (Status = 'contingency');
end;

constructor TNfceController.Create(const ATasks: ITaskRunner; const AGateway: TFunc<IPrintingGateway>);
begin
  inherited Create;
  FTasks := ATasks;
  FGateway := AGateway;
end;

destructor TNfceController.Destroy;
begin
  FTasks := nil;
  inherited;
end;

procedure TNfceController.Load(const AFilter: Integer);
var
  Gateway: IPrintingGateway;
  Status: string;
  Data: TJSONObject;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Status := NfceFilters[AFilter];
  Data := nil;
  FTasks.Run(
    procedure
    begin
      Data := Gateway.Documents(Status);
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
        LabelNfceRows(Rows);
        OnDocuments(Rows);
        OnStatus(Format('%d NFC-e na lista.', [Rows.Count]));
      finally
        FreeAndNil(Data);
      end;
    end);
end;

procedure TNfceController.Send(const APath, ABody, ADone: string; const ACreated: Boolean);
var
  Gateway: IPrintingGateway;
  Path, Body, Done: string;
  Created: Boolean;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Path := APath;
  Body := ABody;
  if Body = '' then
    Body := '{}';
  Done := ADone;
  Created := ACreated;
  OnStatus('Comunicando com a SEFAZ...');
  FTasks.Run(
    procedure
    begin
      Gateway.Fiscal(Path, Body, Created);
    end,
    procedure(AError: string)
    begin
      if AError <> '' then
        OnStatus(AError)
      else
        OnStatus(Done);
      OnChanged();
    end);
end;

procedure TNfceController.Retransmit(const AId: string);
begin
  Send('documents/' + AId + '/retransmit', '', 'NFC-e retransmitida.');
end;

procedure TNfceController.Consult(const AId: string);
begin
  Send('documents/' + AId + '/consult', '', 'Consulta feita.');
end;

procedure TNfceController.Print(const AId: string);
begin
  Send('documents/' + AId + '/print', '', 'DANFE na fila (aba Fila).', True);
end;

procedure TNfceController.Cancel(const AId, AReason: string);
var
  Body: TJSONObject;
begin
  Body := TJSONObject.Create.AddPair('reason', Trim(AReason));
  try
    Send('documents/' + AId + '/cancel', Body.ToJSON, 'NFC-e cancelada.');
  finally
    Body.Free;
  end;
end;

procedure TNfceController.RetransmitPending;
begin
  Send('documents/retransmit-pending', '', 'Pendentes e contingências retransmitidas.');
end;

procedure TNfceController.Invalidate(const AValues: TArray<string>);
var
  Series, First, Last: Integer;
  Body: TJSONObject;
begin
  if not TryStrToInt(Trim(AValues[0]), Series) or not TryStrToInt(Trim(AValues[1]), First) then
  begin
    OnStatus('Informe série e número inicial.');
    Exit;
  end;
  if not TryStrToInt(Trim(AValues[2]), Last) then
    Last := First;
  Body := TJSONObject.Create.AddPair('series', TJSONNumber.Create(Series))
    .AddPair('first_number', TJSONNumber.Create(First)).AddPair('last_number', TJSONNumber.Create(Last))
    .AddPair('reason', Trim(AValues[3]));
  try
    Send('invalidations', Body.ToJSON, 'Inutilização enviada.', True);
  finally
    Body.Free;
  end;
end;

end.
