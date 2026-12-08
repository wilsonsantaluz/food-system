unit RhemAliceFood.Desktop.Orders.CardController;

// Cobranças de um pedido na maquininha. O servidor decide tudo e continua acompanhando mesmo
// com a janela fechada; aqui só se pede, consulta e mostra.

interface

uses
  System.SysUtils, System.JSON, System.Generics.Collections, RhemAliceFood.Desktop.Core.Tasks,
  RhemAliceFood.Desktop.Orders.Gateway;

type
  TCardController = class
  private
    FTasks, FPollTasks: ITaskRunner;
    FGateway: TFunc<IOrdersGateway>;
    FOrderId, FKey, FSignature: string;
    FRows: TJSONArray;
    FRecorded: TList<string>;
    FLoaded: Boolean;
    procedure Take(const AList: TJSONObject);
    function Row(const AId: string): TJSONObject;
  public
    OnRows: TProc;
    OnStatus: TProc<string>;
    // O servidor aceitou a cobrança pedida nesta janela.
    OnStarted: TProc;
    // Um recebimento entrou ou foi estornado enquanto a janela estava aberta.
    OnRecorded: TProc;
    constructor Create(const ATasks, APollTasks: ITaskRunner; const AGateway: TFunc<IOrdersGateway>;
      const AOrderId: string);
    destructor Destroy; override;
    procedure Refresh;
    // AItems: itens da divisão (JSON) ou ''.
    procedure Start(const AMethodId, ATerminalId, AAmount: string; const AInstallments: Integer;
      const ABalance: Int64; const AItems: string);
    // Pergunta ao provedor sobre as cobranças que ainda podem mudar.
    procedure Poll;
    function CanRun(const AId, AVerb: string): Boolean;
    // AVerb: sync, cancel, record ou refund.
    procedure Command(const AId, AVerb: string);
    property Rows: TJSONArray read FRows;
  end;

function CardStatusText(const AStatus: string): string;
function CardWorking(const AStatus: string): Boolean;

implementation

uses
  RhemAliceFood.Desktop.Core.Api;

function CardStatusText(const AStatus: string): string;
begin
  if AStatus = 'sending' then Result := 'Enviando'
  else if AStatus = 'pending' then Result := 'Aguardando na maquininha'
  else if AStatus = 'processing' then Result := 'Processando'
  else if AStatus = 'unknown' then Result := 'Sem resposta'
  else if AStatus = 'approved' then Result := 'Aprovada, falta lançar'
  else if AStatus = 'recorded' then Result := 'Recebida'
  else if AStatus = 'declined' then Result := 'Recusada'
  else if AStatus = 'cancelled' then Result := 'Cancelada'
  else if AStatus = 'failed' then Result := 'Não enviada'
  else if AStatus = 'refund_pending' then Result := 'Estorno em andamento'
  else if AStatus = 'refunded' then Result := 'Estornada'
  else Result := AStatus;
end;

function CardWorking(const AStatus: string): Boolean;
begin
  Result := (AStatus = 'sending') or (AStatus = 'pending') or (AStatus = 'processing') or
    (AStatus = 'unknown') or (AStatus = 'refund_pending');
end;

constructor TCardController.Create(const ATasks, APollTasks: ITaskRunner; const AGateway: TFunc<IOrdersGateway>;
  const AOrderId: string);
begin
  inherited Create;
  FTasks := ATasks;
  FPollTasks := APollTasks;
  FGateway := AGateway;
  FOrderId := AOrderId;
  FRows := TJSONArray.Create;
  FRecorded := TList<string>.Create;
end;

destructor TCardController.Destroy;
begin
  FTasks := nil;
  FPollTasks := nil;
  FRecorded.Free;
  FRows.Free;
  inherited;
end;

procedure TCardController.Take(const AList: TJSONObject);
var
  Value: TJSONValue;
  Item: TJSONObject;
  Rows: TJSONArray;
  Status, Text, Id: string;
  Recorded: Boolean;
begin
  if not (AList.GetValue('data') is TJSONArray) then
    Exit;
  Rows := TJSONArray.Create;
  Recorded := False;
  for Value in TJSONArray(AList.GetValue('data')) do
  begin
    Item := TJSONObject(Value.Clone);
    Status := JsonText(Item, 'status');
    Text := CardStatusText(Status);
    if JsonText(Item, 'reason') <> '' then
      Text := Text + ' - ' + FriendlyError(JsonText(Item, 'reason'));
    Item.AddPair('status_label', Text);
    Rows.AddElement(Item);
    Id := JsonText(Item, 'id');
    if (Status = 'recorded') and not FRecorded.Contains(Id) then
    begin
      FRecorded.Add(Id);
      // Na primeira carga são recebimentos antigos, já refletidos no pedido.
      Recorded := Recorded or FLoaded;
    end;
    // Estorno também muda o pedido.
    if (Status = 'refunded') and (FRecorded.Remove(Id) >= 0) then
      Recorded := True;
  end;
  FRows.Free;
  FRows := Rows;
  FLoaded := True;
  OnRows();
  if Recorded then
    OnRecorded();
end;

function TCardController.Row(const AId: string): TJSONObject;
var
  Value: TJSONValue;
begin
  for Value in FRows do
    if JsonText(Value as TJSONObject, 'id') = AId then
      Exit(Value as TJSONObject);
  Result := nil;
end;

procedure TCardController.Refresh;
var
  Gateway: IOrdersGateway;
  Data: TJSONObject;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Data := nil;
  FPollTasks.Run(
    procedure
    begin
      Data := Gateway.CardPayments(FOrderId);
    end,
    procedure(AError: string)
    begin
      try
        if AError <> '' then
          OnStatus(AError)
        else
          Take(Data);
      finally
        FreeAndNil(Data);
      end;
    end);
end;

procedure TCardController.Start(const AMethodId, ATerminalId, AAmount: string; const AInstallments: Integer;
  const ABalance: Int64; const AItems: string);
var
  Gateway: IOrdersGateway;
  Cents: Int64;
  Body: TJSONObject;
  Signature, Text: string;
  Data: TJSONObject;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  if ATerminalId = '' then
  begin
    OnStatus('Escolha a maquininha.');
    Exit;
  end;
  if not ParseCents(Trim(AAmount), Cents) or (Cents <= 0) or (Cents > ABalance) then
  begin
    OnStatus('Informe um valor até o que falta pagar (' + FormatCents(ABalance) + ').');
    Exit;
  end;
  // A mesma chave vale até o servidor aceitar: repetir depois de uma falha não cobra duas vezes.
  Signature := Format('%s|%s|%d|%d|%s', [AMethodId, ATerminalId, Cents, AInstallments, AItems]);
  if (FKey = '') or (Signature <> FSignature) then
  begin
    FKey := 'card-' + LowerCase(TGUID.NewGuid.ToString.Substring(1, 36));
    FSignature := Signature;
  end;
  Body := TJSONObject.Create;
  try
    Body.AddPair('payment_method_id', AMethodId);
    Body.AddPair('terminal_id', ATerminalId);
    Body.AddPair('amount_cents', TJSONNumber.Create(Cents));
    Body.AddPair('installments', TJSONNumber.Create(AInstallments));
    Body.AddPair('idempotency_key', FKey);
    if AItems <> '' then
      Body.AddPair('items', TJSONObject.ParseJSONValue(AItems));
    Text := Body.ToJSON;
  finally
    Body.Free;
  end;
  Data := nil;
  if FTasks.Run(
    procedure
    begin
      Gateway.StartCardPayment(FOrderId, Text).Free;
      Data := Gateway.CardPayments(FOrderId);
    end,
    procedure(AError: string)
    begin
      try
        if AError <> '' then
        begin
          OnStatus(AError);
          Refresh;
          Exit;
        end;
        FKey := '';
        // Aprovada já na resposta também conta como recebida agora.
        FLoaded := True;
        OnStatus('Cobrança enviada. Fechar esta janela não cancela.');
        OnStarted();
        Take(Data);
      finally
        FreeAndNil(Data);
      end;
    end) then
    OnStatus('Enviando para a maquininha...');
end;

procedure TCardController.Poll;
var
  Gateway: IOrdersGateway;
  Value: TJSONValue;
  Ids: TArray<string>;
  Data: TJSONObject;
begin
  Ids := nil;
  for Value in FRows do
    if CardWorking(JsonText(Value as TJSONObject, 'status')) then
      Ids := Ids + [JsonText(Value as TJSONObject, 'id')];
  Gateway := FGateway();
  if (Gateway = nil) or (Ids = nil) then
    Exit;
  Data := nil;
  FPollTasks.Run(
    procedure
    var
      Id: string;
    begin
      for Id in Ids do
        Gateway.CardCommand(Id, 'sync').Free;
      Data := Gateway.CardPayments(FOrderId);
    end,
    procedure(AError: string)
    begin
      try
        // Sem resposta agora: a próxima passada tenta de novo.
        if AError = '' then
          Take(Data);
      finally
        FreeAndNil(Data);
      end;
    end);
end;

function TCardController.CanRun(const AId, AVerb: string): Boolean;
var
  Item: TJSONObject;
  Status: string;
begin
  Item := Row(AId);
  if Item = nil then
    Exit(False);
  Status := JsonText(Item, 'status');
  if AVerb = 'cancel' then
    Result := Status = 'pending'
  else if AVerb = 'record' then
    Result := Status = 'approved'
  else if AVerb = 'refund' then
    Result := (Status = 'approved') or (Status = 'recorded')
  else
    Result := True;
end;

procedure TCardController.Command(const AId, AVerb: string);
var
  Gateway: IOrdersGateway;
  Id, Verb: string;
  Data: TJSONObject;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  if not CanRun(AId, AVerb) then
  begin
    OnStatus('Selecione uma cobrança que permita essa ação.');
    Exit;
  end;
  Id := AId;
  Verb := AVerb;
  Data := nil;
  if FTasks.Run(
    procedure
    begin
      Gateway.CardCommand(Id, Verb).Free;
      Data := Gateway.CardPayments(FOrderId);
    end,
    procedure(AError: string)
    begin
      try
        if AError <> '' then
        begin
          OnStatus(AError);
          Refresh;
          Exit;
        end;
        OnStatus('');
        Take(Data);
      finally
        FreeAndNil(Data);
      end;
    end) then
    OnStatus('Consultando...');
end;

end.
