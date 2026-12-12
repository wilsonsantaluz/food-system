unit RhemAliceFood.Desktop.Orders.PaymentController;

// Recebimento de um pedido: fechamento da conta, formas, divisão e finalização.
// A API calcula totais, troco e proporções.

interface

uses
  System.SysUtils, System.JSON, RhemAliceFood.Desktop.Core.Tasks, RhemAliceFood.Desktop.Orders.Gateway,
  RhemAliceFood.Desktop.Orders.EntryControllers;

type
  TPaymentController = class
  private
    FTasks, FCashTasks, FAuxTasks: ITaskRunner;
    FGateway: TFunc<IOrdersGateway>;
    FOrder: TJSONObject;
    FMethods: TJSONArray;
    FPayItems: TJSONArray;
    FCardOptions: TJSONObject;
    FBusy, FCashOpen, FChanged: Boolean;
    procedure SetOrder(const AOrder: TJSONObject);
    procedure Request(const ACall: TFunc<IOrdersGateway, TJSONObject>; const ADone: string);
    procedure Resync(const AError: string);
    procedure Split(const ABody: string; const ADone: TProc<TJSONObject>);
  public
    OnStatus: TProc<string>;
    OnOrder: TProc;
    // Situação do caixa; texto para o rótulo.
    OnCash: TProc<Boolean, string>;
    // Pedido finalizado: a janela fecha.
    OnFinished: TProc;
    // AOrder é copiado; AMethods não muda de dono.
    constructor Create(const ATasks, ACashTasks, AAuxTasks: ITaskRunner; const AGateway: TFunc<IOrdersGateway>;
      const AOrder: TJSONObject; const AMethods: TJSONArray);
    destructor Destroy; override;

    function Status: string;
    function Balance: Int64;
    function CanPay: Boolean;
    function MethodByCode(const ACode: string): TJSONObject;
    // Formas ativas sem botão próprio. O chamador é dono.
    function OtherMethods: TJSONArray;
    // "Total pago" e "quanto falta" para o cartão de totais.
    function PaidText: string;
    function MissingText: string;
    function SummaryRows: TJSONArray;
    function PaymentRows: TJSONArray;
    function ItemRows: TJSONArray;

    // AOfferOpen é chamado quando o caixa está fechado (pode ser nil).
    procedure CheckCash(const AOfferOpen: TProc);
    procedure CashOpened;
    procedure CloseIfOpen;
    procedure CloseAccount(const ABody: string; const AReopen: Boolean);
    procedure Pay(const AEntry: TPaymentEntry; const ACustomerId: string);
    procedure PrintReceipt;
    procedure Finish(const APrint: Boolean);
    procedure SplitParts(const AText: string);
    procedure SplitSelected(const AItems: TArray<TJSONObject>);
    procedure ClearSplit;

    // Integração com maquininha; sem resposta ou desligada, o recebimento segue manual.
    procedure LoadCardOptions(const ADone: TProc);
    // CREDIT, DEBIT, PIX ou VOUCHER quando a forma passa pela maquininha; '' nas demais.
    function CardKind(const AMethodId: string): string;
    function CardEnabled: Boolean;
    function SplitItems: string;
    // Recarrega o pedido depois de um recebimento feito pelo servidor.
    procedure Reload;
    property CardOptions: TJSONObject read FCardOptions;

    property Order: TJSONObject read FOrder;
    property CashOpen: Boolean read FCashOpen;
    property Changed: Boolean read FChanged;
  end;

const
  // Botões fixos (Tag no .dfm) → código da forma pré-cadastrada. Tag 6 = Outros.
  PaymentButtonCodes: array[0..5] of string = ('DIN', 'PIX', 'CRE', 'DEB', 'VR', 'FIADO');

implementation

uses
  RhemAliceFood.Desktop.Core.Api;

constructor TPaymentController.Create(const ATasks, ACashTasks, AAuxTasks: ITaskRunner;
  const AGateway: TFunc<IOrdersGateway>; const AOrder: TJSONObject; const AMethods: TJSONArray);
begin
  inherited Create;
  FTasks := ATasks;
  FCashTasks := ACashTasks;
  FAuxTasks := AAuxTasks;
  FGateway := AGateway;
  FOrder := TJSONObject(AOrder.Clone);
  FMethods := AMethods;
end;

destructor TPaymentController.Destroy;
begin
  FTasks := nil;
  FCashTasks := nil;
  FAuxTasks := nil;
  FCardOptions.Free;
  FPayItems.Free;
  FOrder.Free;
  inherited;
end;

function TPaymentController.Status: string;
begin
  Result := JsonText(FOrder, 'status');
end;

function TPaymentController.Balance: Int64;
begin
  Result := JsonInt(FOrder, 'balance_cents');
end;

function TPaymentController.CanPay: Boolean;
begin
  Result := (Status = 'closing') and (Balance > 0);
end;

function TPaymentController.MethodByCode(const ACode: string): TJSONObject;
var
  Value: TJSONValue;
begin
  for Value in FMethods do
    if SameText(JsonText(Value as TJSONObject, 'code'), ACode) then
      Exit(Value as TJSONObject);
  Result := nil;
end;

function TPaymentController.OtherMethods: TJSONArray;
var
  Value: TJSONValue;
  Code: string;
  Known: Boolean;
  I: Integer;
begin
  Result := TJSONArray.Create;
  for Value in FMethods do
  begin
    Code := JsonText(Value as TJSONObject, 'code');
    Known := False;
    for I := 0 to High(PaymentButtonCodes) do
      if SameText(PaymentButtonCodes[I], Code) then
        Known := True;
    if not Known and not JsonBool(Value as TJSONObject, 'on_account') then
      Result.AddElement(TJSONValue(Value.Clone));
  end;
end;

function TPaymentController.PaidText: string;
begin
  Result := 'Total pago  ' + FormatCents(JsonInt(FOrder, 'paid_cents') - JsonInt(FOrder, 'change_cents'));
end;

function TPaymentController.MissingText: string;
var
  Total, Paid: Int64;
begin
  Total := JsonInt(FOrder, 'total_cents');
  Paid := JsonInt(FOrder, 'paid_cents') - JsonInt(FOrder, 'change_cents');
  if Total > 0 then
    Result := Format('%d%% pago · falta pagar %s', [Paid * 100 div Total, FormatCents(Balance)])
  else
    Result := 'Falta pagar ' + FormatCents(Balance);
end;

function TPaymentController.SummaryRows: TJSONArray;
var
  Rows: TJSONArray;

  procedure Line(const ALabel: string; const ACents: Int64);
  begin
    Rows.AddElement(TJSONObject.Create.AddPair('label', ALabel).AddPair('value_cents', TJSONNumber.Create(ACents)));
  end;

  procedure Optional(const ALabel, AName: string);
  begin
    if JsonInt(FOrder, AName) > 0 then
      Line(ALabel, JsonInt(FOrder, AName));
  end;

begin
  Rows := TJSONArray.Create;
  Line('Total dos itens', JsonInt(FOrder, 'subtotal_cents'));
  Optional('(+) Serviço', 'service_fee_cents');
  Optional('(+) Entrega', 'delivery_fee_cents');
  Optional('(-) Desconto', 'discount_cents');
  Line('Total a pagar', JsonInt(FOrder, 'total_cents'));
  Result := Rows;
end;

function TPaymentController.PaymentRows: TJSONArray;
var
  Value: TJSONValue;
  Row, Payment: TJSONObject;
begin
  // Pago = entregue - troco.
  Result := TJSONArray.Create;
  if not (FOrder.GetValue('payments') is TJSONArray) then
    Exit;
  for Value in TJSONArray(FOrder.GetValue('payments')) do
  begin
    Payment := Value as TJSONObject;
    Row := TJSONObject(Payment.Clone);
    Row.AddPair('paid_cents', TJSONNumber.Create(JsonInt(Payment, 'amount_cents') -
      JsonInt(Payment, 'change_cents')));
    Result.AddElement(Row);
  end;
end;

function TPaymentController.ItemRows: TJSONArray;
var
  Value: TJSONValue;
  Row: TJSONObject;
begin
  Result := TJSONArray.Create;
  for Value in FOrder.GetValue('items') as TJSONArray do
  begin
    Row := Value as TJSONObject;
    if (JsonText(Row, 'kind') = 'product') and (JsonText(Row, 'status') <> 'cancelled') then
      Result.AddElement(TJSONValue(Row.Clone));
  end;
end;

procedure TPaymentController.SetOrder(const AOrder: TJSONObject);
var
  Copy: TJSONObject;
begin
  Copy := TJSONObject(AOrder.Clone);
  FOrder.Free;
  FOrder := Copy;
  FChanged := True;
  OnOrder();
  if (Status = 'paid') and (JsonInt(FOrder, 'change_cents') > 0) then
    OnStatus('Pedido quitado. Troco: ' + FormatCents(JsonInt(FOrder, 'change_cents')) + '. Finalize o pedido.')
  else if Status = 'paid' then
    OnStatus('Pedido quitado. Finalize o pedido.');
end;

procedure TPaymentController.CheckCash(const AOfferOpen: TProc);
var
  Gateway: IOrdersGateway;
  Open: Boolean;
  Offer: TProc;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Offer := AOfferOpen;
  FCashTasks.Run(
    procedure
    begin
      Open := Gateway.HasOpenCash;
    end,
    procedure(AError: string)
    begin
      FCashOpen := (AError = '') and Open;
      if FCashOpen then
        OnCash(True, 'Caixa aberto')
      else if AError <> '' then
        OnCash(False, AError)
      else
      begin
        OnCash(False, 'Caixa fechado');
        if Assigned(Offer) then
          Offer();
      end;
    end);
end;

procedure TPaymentController.CashOpened;
begin
  FCashOpen := True;
  OnCash(True, 'Caixa aberto');
end;

procedure TPaymentController.Request(const ACall: TFunc<IOrdersGateway, TJSONObject>; const ADone: string);
var
  Gateway: IOrdersGateway;
  Call: TFunc<IOrdersGateway, TJSONObject>;
  Done: string;
  Data: TJSONObject;
begin
  Gateway := FGateway();
  if (Gateway = nil) or FBusy then
    Exit;
  Call := ACall;
  Done := ADone;
  Data := nil;
  FBusy := True;
  OnStatus('Enviando...');
  FTasks.Run(
    procedure
    begin
      Data := Call(Gateway);
    end,
    procedure(AError: string)
    begin
      try
        FBusy := False;
        if AError <> '' then
        begin
          OnStatus(AError);
          if AError = FriendlyError('cash_not_open') then
          begin
            FCashOpen := False;
            OnCash(False, 'Caixa fechado');
          end
          else
            Resync(AError); // a tela pode ter ficado diferente do servidor
          Exit;
        end;
        OnStatus(Done);
        SetOrder(Data);
      finally
        FreeAndNil(Data);
      end;
    end);
end;

// Recarrega o pedido depois de uma recusa; se ficou aberto (reabriu e o fechamento foi
// recusado), fecha de novo.
procedure TPaymentController.Resync(const AError: string);
var
  Gateway: IOrdersGateway;
  Data: TJSONObject;
  Error, Id: string;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Error := AError;
  Id := JsonText(FOrder, 'id');
  Data := nil;
  FAuxTasks.Run(
    procedure
    begin
      Data := Gateway.Order(Id);
    end,
    procedure(AFetchError: string)
    begin
      try
        if AFetchError <> '' then
          Exit;
        SetOrder(Data);
        OnStatus(Error);
        if Status = 'open' then
        begin
          OnStatus(Error + ' A conta estava aberta: fechando de novo.');
          CloseIfOpen;
        end;
      finally
        FreeAndNil(Data);
      end;
    end);
end;

procedure TPaymentController.CloseIfOpen;
begin
  if Status <> 'open' then
    Exit;
  // Taxa de serviço no salão.
  if JsonText(FOrder, 'channel') = 'salon' then
    CloseAccount('{"service_fee":true}', False)
  else
    CloseAccount('{}', False);
end;

procedure TPaymentController.CloseAccount(const ABody: string; const AReopen: Boolean);
var
  Body, Id: string;
  Reopen: Boolean;
  Version: Integer;
begin
  Body := ABody;
  Reopen := AReopen;
  Id := JsonText(FOrder, 'id');
  Version := JsonInt(FOrder, 'version');
  Request(
    function(AGateway: IOrdersGateway): TJSONObject
    var
      Reopened: TJSONObject;
    begin
      if Reopen then
      begin
        Reopened := AGateway.Action(Id, '/reopen', '{}', Version);
        try
          Version := JsonInt(Reopened, 'version');
        finally
          Reopened.Free;
        end;
      end;
      Result := AGateway.Action(Id, '/close', Body, Version);
    end, 'Conta fechada. Escolha a forma de pagamento (A, P, C, B, D, F ou O).');
end;

procedure TPaymentController.Pay(const AEntry: TPaymentEntry; const ACustomerId: string);
var
  Body: TJSONObject;
  Id, Text: string;

  procedure Optional(const AName, AValue: string);
  begin
    if AValue <> '' then
      Body.AddPair(AName, AValue);
  end;

begin
  Body := TJSONObject.Create;
  try
    Body.AddPair('payment_method_id', AEntry.MethodId);
    Body.AddPair('amount_cents', TJSONNumber.Create(AEntry.AmountCents));
    Optional('reference', AEntry.Reference);
    Optional('note', AEntry.Note);
    Optional('customer_id', ACustomerId);
    if FPayItems <> nil then
      Body.AddPair('items', TJSONValue(FPayItems.Clone));
    Body.AddPair('idempotency_key', LowerCase(TGUID.NewGuid.ToString.Substring(1, 36)));
    Text := Body.ToJSON;
  finally
    Body.Free;
  end;
  FreeAndNil(FPayItems);
  Id := JsonText(FOrder, 'id');
  Request(
    function(AGateway: IOrdersGateway): TJSONObject
    begin
      Result := AGateway.AddPayment(Id, Text);
    end, 'Pagamento lançado.');
end;

procedure TPaymentController.PrintReceipt;
var
  Gateway: IOrdersGateway;
  Id: string;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Id := JsonText(FOrder, 'id');
  FAuxTasks.Run(
    procedure
    begin
      Gateway.Print(Id, 'receipt');
    end,
    procedure(AError: string)
    begin
      if AError <> '' then
        OnStatus(AError)
      else
        OnStatus('Cupom na fila de impressão (tela Impressão).');
    end);
end;

procedure TPaymentController.Finish(const APrint: Boolean);
var
  Gateway: IOrdersGateway;
  Id, Stage: string;
  Print: Boolean;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  if Status <> 'paid' then
  begin
    OnStatus('Ainda falta pagar ' + FormatCents(Balance) + '.');
    Exit;
  end;
  // Retirada e entrega terminam na última etapa; salão e balcão terminam ao quitar.
  Stage := '';
  if (JsonText(FOrder, 'channel') = 'delivery') and (JsonText(FOrder, 'stage') <> 'delivered') then
    Stage := 'delivered'
  else if (JsonText(FOrder, 'channel') = 'pickup') and (JsonText(FOrder, 'stage') <> 'picked_up') then
    Stage := 'picked_up';
  if not APrint and (Stage = '') then
  begin
    OnFinished();
    Exit;
  end;
  Print := APrint;
  Id := JsonText(FOrder, 'id');
  OnStatus('Finalizando...');
  FAuxTasks.Run(
    procedure
    begin
      if Print then
        Gateway.Print(Id, 'receipt');
      if Stage <> '' then
        Gateway.Action(Id, '/stage', '{"stage":"' + Stage + '"}', 0).Free;
    end,
    procedure(AError: string)
    begin
      if AError <> '' then
      begin
        OnStatus(AError);
        Exit;
      end;
      FChanged := True;
      OnFinished();
    end);
end;

procedure TPaymentController.Split(const ABody: string; const ADone: TProc<TJSONObject>);
var
  Gateway: IOrdersGateway;
  Id, Body: string;
  Done: TProc<TJSONObject>;
  Data: TJSONObject;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Id := JsonText(FOrder, 'id');
  Body := ABody;
  Done := ADone;
  Data := nil;
  FAuxTasks.Run(
    procedure
    begin
      Data := Gateway.Action(Id, '/split', Body, 0);
    end,
    procedure(AError: string)
    begin
      try
        if AError <> '' then
          OnStatus(AError)
        else
          Done(Data);
      finally
        FreeAndNil(Data);
      end;
    end);
end;

procedure TPaymentController.SplitParts(const AText: string);
var
  Parts: Integer;
begin
  if not TryStrToInt(Trim(AText), Parts) or (Parts < 1) or (Parts > 99) then
  begin
    OnStatus('Dividir: informe de 1 a 99 partes.');
    Exit;
  end;
  Split(Format('{"parts":%d}', [Parts]),
    procedure(AData: TJSONObject)
    var
      Value: TJSONValue;
      Text: string;
    begin
      Text := '';
      for Value in AData.GetValue('balance_parts') as TJSONArray do
      begin
        if Text <> '' then
          Text := Text + ' + ';
        Text := Text + FormatCents((Value as TJSONNumber).AsInt64);
      end;
      OnStatus('Cada parte: ' + Text + '. Lance um pagamento por parte.');
    end);
end;

procedure TPaymentController.SplitSelected(const AItems: TArray<TJSONObject>);
var
  Body: TJSONObject;
  Items: TJSONArray;
  Row: TJSONObject;
  Remaining: Integer;
  Text: string;
begin
  Body := TJSONObject.Create;
  try
    Items := TJSONArray.Create;
    Body.AddPair('items', Items);
    for Row in AItems do
    begin
      Remaining := JsonInt(Row, 'quantity') - JsonInt(Row, 'paid_quantity');
      if Remaining > 0 then
        Items.AddElement(TJSONObject.Create.AddPair('item_id', JsonText(Row, 'id'))
          .AddPair('quantity', TJSONNumber.Create(Remaining)));
    end;
    if Items.Count = 0 then
    begin
      OnStatus('Marque os itens (ainda não pagos) que o próximo pagamento quita.');
      Exit;
    end;
    Text := Body.ToJSON;
  finally
    Body.Free;
  end;
  Split(Text,
    procedure(AData: TJSONObject)
    var
      Value: TJSONValue;
    begin
      FreeAndNil(FPayItems);
      FPayItems := TJSONArray.Create;
      for Value in AData.GetValue('items') as TJSONArray do
        FPayItems.AddElement(TJSONObject.Create
          .AddPair('item_id', JsonText(Value as TJSONObject, 'item_id'))
          .AddPair('quantity', TJSONNumber.Create(JsonInt(Value as TJSONObject, 'quantity'))));
      OnStatus(Format('Itens marcados: %s (taxas e desconto proporcionais). Escolha a forma e lance esse valor.',
        [FormatCents(JsonInt(AData, 'suggested_cents'))]));
    end);
end;

procedure TPaymentController.ClearSplit;
begin
  FreeAndNil(FPayItems);
end;

procedure TPaymentController.LoadCardOptions(const ADone: TProc);
var
  Gateway: IOrdersGateway;
  Done: TProc;
  Data: TJSONObject;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Done := ADone;
  Data := nil;
  FAuxTasks.Run(
    procedure
    begin
      Data := Gateway.CardOptions;
    end,
    procedure(AError: string)
    begin
      if AError = '' then
      begin
        FreeAndNil(FCardOptions);
        FCardOptions := Data;
        Data := nil;
      end;
      FreeAndNil(Data);
      Done();
    end);
end;

function TPaymentController.CardEnabled: Boolean;
begin
  Result := (FCardOptions <> nil) and JsonBool(FCardOptions, 'enabled');
end;

function TPaymentController.CardKind(const AMethodId: string): string;
var
  Value: TJSONValue;
begin
  Result := '';
  if CardEnabled and (FCardOptions.GetValue('methods') is TJSONArray) then
    for Value in TJSONArray(FCardOptions.GetValue('methods')) do
      if JsonText(Value as TJSONObject, 'payment_method_id') = AMethodId then
        Exit(JsonText(Value as TJSONObject, 'kind'));
end;

function TPaymentController.SplitItems: string;
begin
  if FPayItems = nil then
    Result := ''
  else
    Result := FPayItems.ToJSON;
end;

procedure TPaymentController.Reload;
begin
  FChanged := True;
  Resync('');
end;

end.
