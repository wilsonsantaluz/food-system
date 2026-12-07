unit RhemAliceFood.Desktop.Orders.PaymentForm;

// Modal "Pagamento" do pedido, no modelo do Consumer:
//  - em cima: "Conferir e rachar a conta" (itens marcados ou divisão igual) e a situação do caixa;
//  - à esquerda: botões das formas com atalho (A Dinheiro, P Pix, C Crédito, B Débito,
//    D V. Refeição, F Fiado, O Outros). Cada um abre a sua janela (TPaymentEntryForm ou, no
//    fiado, TCustomerPickerForm);
//  - à direita: resumo dos totais, pagamentos lançados, total pago e quanto falta;
//  - embaixo: Taxas e descontos, Imprimir cupom, Voltar, Finalizar e imprimir, Finalizar pedido.
// Ao abrir com o pedido em aberto, a conta é fechada (com a taxa de serviço) para receber.
// Com o caixa fechado, oferece abrir o caixa. Sem regra de negócio: a API calcula e valida.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.UI.Controls, RhemAliceFood.UI.DataGrid;

type
  TPaymentForm = class(TForm)
    PageBody: TRhemCard;
    TopBar: TRhemCard;
    CheckSplit: TCheckBox;
    ButtonOpenCash: TRhemButton;
    LabelCash: TLabel;
    FooterCard: TRhemCard;
    ButtonFees: TRhemButton;
    ButtonReceipt: TRhemButton;
    LabelMessage: TLabel;
    ButtonBack: TRhemButton;
    ButtonFinishPrint: TRhemButton;
    ButtonFinish: TRhemButton;
    SplitCard: TRhemCard;
    SplitBar: TRhemCard;
    EditParts: TEdit;
    ButtonSplit: TRhemButton;
    ButtonItemsValue: TRhemButton;
    GridItems: TRhemDataGrid;
    MethodsCard: TRhemCard;
    ButtonCash: TRhemButton;
    ButtonPix: TRhemButton;
    ButtonCredit: TRhemButton;
    ButtonDebit: TRhemButton;
    ButtonMeal: TRhemButton;
    ButtonOnAccount: TRhemButton;
    ButtonOther: TRhemButton;
    RightArea: TRhemCard;
    SummaryCard: TRhemCard;
    GridSummary: TRhemDataGrid;
    PaymentsCard: TRhemCard;
    GridPayments: TRhemDataGrid;
    TotalCard: TRhemCard;
    procedure FormShow(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure FormKeyPress(Sender: TObject; var Key: Char);
    procedure CheckSplitClick(Sender: TObject);
    procedure ButtonOpenCashClick(Sender: TObject);
    procedure ButtonMethodClick(Sender: TObject);
    procedure ButtonFeesClick(Sender: TObject);
    procedure ButtonReceiptClick(Sender: TObject);
    procedure ButtonFinishClick(Sender: TObject);
    procedure ButtonFinishPrintClick(Sender: TObject);
    procedure ButtonSplitClick(Sender: TObject);
    procedure ButtonItemsValueClick(Sender: TObject);
  private
    FSession: TDesktopSession;
    FOrder: TJSONObject;
    FMethods: TJSONArray;
    FOrderPath: string;
    FRunner, FCashRunner, FAuxRunner: TApiRunner;
    FPayItems: TJSONArray;
    FCashOpen, FChanged: Boolean;
    function Balance: Int64;
    function Status: string;
    function MethodByCode(const ACode: string): TJSONObject;
    function OtherMethods: TJSONArray;
    procedure ShowOrder;
    procedure CheckCash(const AOfferOpen: Boolean);
    function OfferOpenCash: Boolean;
    procedure Request(const AWork: TApiWork; const ADone: string);
    procedure CloseAccount(const ABody: string; const AReopen: Boolean);
    procedure Resync(const AError: string);
    function DefaultCloseBody: string;
    procedure Pay(const AMethodId: string; const AAmount: Int64; const AReference, ANote, ACustomerId: string);
    procedure Finish(const APrint: Boolean);
    procedure UpdateButtons;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // AOrder e AMethods não mudam de dono. Devolve True se o pedido mudou (recarregar a tela).
    class function Execute(ASession: TDesktopSession; const AOrder: TJSONObject; const AMethods: TJSONArray;
      const AOrderPath: string): Boolean;
  end;

implementation

{$R *.dfm}

uses
  RhemAliceFood.Desktop.Cash.OpenForm, RhemAliceFood.Desktop.Orders.PaymentEntryForm, RhemAliceFood.Desktop.Customers.PickerForm,
  RhemAliceFood.Desktop.Orders.FeesForm;

const
  // Botões fixos (Tag no .dfm) → código da forma pré-cadastrada. Tag 6 = Outros (demais formas).
  ButtonCodes: array[0..5] of string = ('DIN', 'PIX', 'CRE', 'DEB', 'VR', 'FIADO');

constructor TPaymentForm.Create(AOwner: TComponent);
begin
  inherited;
  FRunner := TApiRunner.Create(Self);
  FCashRunner := TApiRunner.Create(Self);
  FAuxRunner := TApiRunner.Create(Self);
end;

destructor TPaymentForm.Destroy;
begin
  FPayItems.Free;
  FOrder.Free;
  inherited;
end;

class function TPaymentForm.Execute(ASession: TDesktopSession; const AOrder: TJSONObject;
  const AMethods: TJSONArray; const AOrderPath: string): Boolean;
var
  Form: TPaymentForm;
begin
  Form := TPaymentForm.Create(nil);
  try
    Form.FSession := ASession;
    Form.FOrder := TJSONObject(AOrder.Clone);
    Form.FMethods := AMethods;
    Form.FOrderPath := AOrderPath;
    Form.Caption := 'Pagamento · Pedido ' + JsonText(AOrder, 'number');
    if JsonText(AOrder, 'table_identification') <> '' then
      Form.Caption := 'Pagamento · Mesa ' + JsonText(AOrder, 'table_identification') + ', pedido ' +
        JsonText(AOrder, 'number');
    // Formas sem cadastro ativo somem.
    Form.ButtonCash.Visible := Form.MethodByCode('DIN') <> nil;
    Form.ButtonPix.Visible := Form.MethodByCode('PIX') <> nil;
    Form.ButtonCredit.Visible := Form.MethodByCode('CRE') <> nil;
    Form.ButtonDebit.Visible := Form.MethodByCode('DEB') <> nil;
    Form.ButtonMeal.Visible := Form.MethodByCode('VR') <> nil;
    Form.ButtonOnAccount.Visible := Form.MethodByCode('FIADO') <> nil;
    Form.SplitCard.Visible := False;
    Form.ShowOrder;
    Form.ShowModal;
    Result := Form.FChanged;
  finally
    Form.Free;
  end;
end;

{ ---------- dados ---------- }

function TPaymentForm.Balance: Int64;
begin
  Result := JsonInt(FOrder, 'balance_cents');
end;

function TPaymentForm.Status: string;
begin
  Result := JsonText(FOrder, 'status');
end;

function TPaymentForm.MethodByCode(const ACode: string): TJSONObject;
var
  Value: TJSONValue;
begin
  for Value in FMethods do
    if SameText(JsonText(Value as TJSONObject, 'code'), ACode) then
      Exit(Value as TJSONObject);
  Result := nil;
end;

function TPaymentForm.OtherMethods: TJSONArray;
var
  Value: TJSONValue;
  Code: string;
  Known: Boolean;
  I: Integer;
begin
  // Formas ativas sem botão próprio (VA, cheque, transferência...). Fiado tem botão.
  Result := TJSONArray.Create;
  for Value in FMethods do
  begin
    Code := JsonText(Value as TJSONObject, 'code');
    Known := False;
    for I := 0 to High(ButtonCodes) do
      if SameText(ButtonCodes[I], Code) then
        Known := True;
    if not Known and not JsonBool(Value as TJSONObject, 'on_account') then
      Result.AddElement(Value.Clone as TJSONObject);
  end;
end;

{ ---------- exibição ---------- }

procedure TPaymentForm.ShowOrder;
var
  Rows: TJSONArray;
  Value: TJSONValue;
  Row, Payment: TJSONObject;
  Total, Paid: Int64;
  Count: Integer;

  procedure AddLine(const ALabel: string; const ACents: Int64);
  begin
    Rows.AddElement(TJSONObject.Create.AddPair('label', ALabel).AddPair('value_cents', TJSONNumber.Create(ACents)));
  end;

begin
  // Resumo dos totais.
  Rows := TJSONArray.Create;
  try
    AddLine('Total dos itens', JsonInt(FOrder, 'subtotal_cents'));
    if JsonInt(FOrder, 'service_fee_cents') > 0 then
      AddLine('(+) Serviço', JsonInt(FOrder, 'service_fee_cents'));
    if JsonInt(FOrder, 'delivery_fee_cents') > 0 then
      AddLine('(+) Entrega', JsonInt(FOrder, 'delivery_fee_cents'));
    if JsonInt(FOrder, 'discount_cents') > 0 then
      AddLine('(-) Desconto', JsonInt(FOrder, 'discount_cents'));
    AddLine('Total a pagar', JsonInt(FOrder, 'total_cents'));
    GridSummary.SetRows(Rows);
  finally
    Rows.Free;
  end;
  // Pagamentos lançados: entregue, pago (entregue - troco) e troco.
  Rows := TJSONArray.Create;
  Count := 0;
  try
    if FOrder.GetValue('payments') is TJSONArray then
      for Value in TJSONArray(FOrder.GetValue('payments')) do
      begin
        Payment := Value as TJSONObject;
        Row := TJSONObject(Payment.Clone);
        Row.AddPair('paid_cents', TJSONNumber.Create(JsonInt(Payment, 'amount_cents') -
          JsonInt(Payment, 'change_cents')));
        Rows.AddElement(Row);
        Inc(Count);
      end;
    GridPayments.SetRows(Rows);
  finally
    Rows.Free;
  end;
  PaymentsCard.Title := Format('Pagamentos lançados (%d)', [Count]);
  // Itens para conferir e rachar.
  Rows := TJSONArray.Create;
  try
    for Value in FOrder.GetValue('items') as TJSONArray do
    begin
      Row := Value as TJSONObject;
      if (JsonText(Row, 'kind') = 'product') and (JsonText(Row, 'status') <> 'cancelled') then
        Rows.AddElement(Row.Clone as TJSONObject);
    end;
    GridItems.SetRows(Rows);
  finally
    Rows.Free;
  end;
  Total := JsonInt(FOrder, 'total_cents');
  Paid := JsonInt(FOrder, 'paid_cents') - JsonInt(FOrder, 'change_cents');
  TotalCard.Title := 'Total pago  ' + FormatCents(Paid);
  if Total > 0 then
    TotalCard.Description := Format('%d%% pago · falta pagar %s', [Paid * 100 div Total, FormatCents(Balance)])
  else
    TotalCard.Description := 'Falta pagar ' + FormatCents(Balance);
  if (Status = 'paid') and (JsonInt(FOrder, 'change_cents') > 0) then
    LabelMessage.Caption := 'Pedido quitado. Troco: ' + FormatCents(JsonInt(FOrder, 'change_cents')) +
      '. Finalize o pedido.'
  else if Status = 'paid' then
    LabelMessage.Caption := 'Pedido quitado. Finalize o pedido.';
  UpdateButtons;
end;

procedure TPaymentForm.UpdateButtons;
var
  CanPay: Boolean;
begin
  CanPay := (Status = 'closing') and (Balance > 0);
  ButtonCash.Enabled := CanPay;
  ButtonPix.Enabled := CanPay;
  ButtonCredit.Enabled := CanPay;
  ButtonDebit.Enabled := CanPay;
  ButtonMeal.Enabled := CanPay;
  ButtonOnAccount.Enabled := CanPay;
  ButtonOther.Enabled := CanPay;
  ButtonFees.Enabled := (Status = 'open') or (Status = 'closing');
  ButtonFinish.Enabled := Status = 'paid';
  ButtonFinishPrint.Enabled := Status = 'paid';
  ButtonReceipt.Enabled := GridPayments.Model.Rows.Count > 0;
  ButtonItemsValue.Enabled := Status = 'closing';
end;

{ ---------- caixa ---------- }

procedure TPaymentForm.CheckCash(const AOfferOpen: Boolean);
var
  Token, Path: string;
  Client: TApiClient;
begin
  Token := FSession.Token;
  Client := FSession.Client;
  Path := '/v1/establishments/' + FSession.EstablishmentId + '/cash-sessions/current';
  FCashRunner.Run(
    function: TJSONValue begin Result := Client.TryGet(Token, Path); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      FCashOpen := (AError = '') and (AResult <> nil);
      ButtonOpenCash.Visible := not FCashOpen;
      if FCashOpen then
        LabelCash.Caption := 'Caixa aberto'
      else if AError = '' then
      begin
        LabelCash.Caption := 'Caixa fechado';
        if AOfferOpen then
          OfferOpenCash;
      end
      else
        LabelCash.Caption := AError;
    end);
end;

function TPaymentForm.OfferOpenCash: Boolean;
begin
  Result := TCashOpenForm.Execute(FSession, 'Seu caixa está fechado. Abra o caixa para receber este pedido.');
  if Result then
  begin
    FCashOpen := True;
    ButtonOpenCash.Visible := False;
    LabelCash.Caption := 'Caixa aberto';
  end;
end;

procedure TPaymentForm.ButtonOpenCashClick(Sender: TObject);
begin
  OfferOpenCash;
end;

{ ---------- API ---------- }

procedure TPaymentForm.Request(const AWork: TApiWork; const ADone: string);
begin
  if FRunner.Busy then
    Exit;
  LabelMessage.Caption := 'Enviando...';
  FRunner.Run(AWork,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then
      begin
        LabelMessage.Caption := AError;
        if AError = FriendlyError('cash_not_open') then
        begin
          FCashOpen := False;
          ButtonOpenCash.Visible := True;
          LabelCash.Caption := 'Caixa fechado';
        end
        else
          Resync(AError); // a tela pode ter ficado diferente do servidor (ex.: reabriu e não fechou)
        Exit;
      end;
      FChanged := True;
      FOrder.Free;
      FOrder := TJSONObject(AResult.Clone);
      LabelMessage.Caption := ADone;
      ShowOrder;
    end);
end;

procedure TPaymentForm.CloseAccount(const ABody: string; const AReopen: Boolean);
var
  Token, Path: string;
  Client: TApiClient;
  Version: Integer;
begin
  Token := FSession.Token;
  Client := FSession.Client;
  Path := FOrderPath;
  Version := JsonInt(FOrder, 'version');
  Request(
    function: TJSONValue
    var
      Reopened: TJSONObject;
    begin
      if AReopen then
      begin
        Reopened := Client.PostAction(Token, Path + '/reopen', '{}', Version);
        try
          Version := JsonInt(Reopened, 'version');
        finally
          Reopened.Free;
        end;
      end;
      Result := Client.PostAction(Token, Path + '/close', ABody, Version);
    end, 'Conta fechada. Escolha a forma de pagamento (A, P, C, B, D, F ou O).');
end;

function TPaymentForm.DefaultCloseBody: string;
begin
  if JsonText(FOrder, 'channel') = 'salon' then Result := '{"service_fee":true}' else Result := '{}';
end;

procedure TPaymentForm.Resync(const AError: string);
var
  Token, Path: string;
  Client: TApiClient;
begin
  // Recarrega o pedido do servidor depois de uma recusa. Se ele ficou aberto (por exemplo, a conta
  // foi reaberta para mudar o desconto e o novo fechamento foi recusado), fecha de novo.
  Token := FSession.Token;
  Client := FSession.Client;
  Path := FOrderPath;
  FAuxRunner.Run(
    function: TJSONValue begin Result := Client.Get(Token, Path); end,
    procedure(const AResult: TJSONValue; const AFetchError: string; const AStatus: Integer)
    begin
      if AFetchError <> '' then
        Exit;
      FChanged := True;
      FOrder.Free;
      FOrder := TJSONObject(AResult.Clone);
      ShowOrder;
      LabelMessage.Caption := AError;
      if Status = 'open' then
      begin
        LabelMessage.Caption := AError + ' A conta estava aberta: fechando de novo.';
        CloseAccount(DefaultCloseBody, False);
      end;
    end);
end;

procedure TPaymentForm.Pay(const AMethodId: string; const AAmount: Int64; const AReference, ANote,
  ACustomerId: string);
var
  Body: TJSONObject;
  Token, Path, Text: string;
  Client: TApiClient;
begin
  Body := TJSONObject.Create;
  try
    Body.AddPair('payment_method_id', AMethodId);
    Body.AddPair('amount_cents', TJSONNumber.Create(AAmount));
    if AReference <> '' then
      Body.AddPair('reference', AReference);
    if ANote <> '' then
      Body.AddPair('note', ANote);
    if ACustomerId <> '' then
      Body.AddPair('customer_id', ACustomerId);
    if FPayItems <> nil then
      Body.AddPair('items', FPayItems.Clone as TJSONArray);
    Body.AddPair('idempotency_key', LowerCase(TGUID.NewGuid.ToString.Substring(1, 36)));
    Text := Body.ToJSON;
  finally
    Body.Free;
  end;
  FreeAndNil(FPayItems);
  Token := FSession.Token;
  Client := FSession.Client;
  Path := FOrderPath + '/payments';
  Request(function: TJSONValue begin Result := Client.Post(Token, Path, Text); end, 'Pagamento lançado.');
end;

{ ---------- eventos ---------- }

procedure TPaymentForm.FormShow(Sender: TObject);
begin
  CheckCash(True);
  // Pedido ainda aberto: fecha a conta (taxa de serviço no salão) para já receber.
  if Status = 'open' then
    CloseAccount(DefaultCloseBody, False);
end;

procedure TPaymentForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    ModalResult := mrCancel;
  end;
end;

procedure TPaymentForm.FormKeyPress(Sender: TObject; var Key: Char);
var
  Button: TRhemButton;
begin
  if ActiveControl is TEdit then
    Exit;
  case UpCase(Key) of
    'A': Button := ButtonCash;
    'P': Button := ButtonPix;
    'C': Button := ButtonCredit;
    'B': Button := ButtonDebit;
    'D': Button := ButtonMeal;
    'F': Button := ButtonOnAccount;
    'O': Button := ButtonOther;
  else
    Exit;
  end;
  Key := #0;
  if Button.Visible and Button.Enabled then
    ButtonMethodClick(Button);
end;

procedure TPaymentForm.ButtonMethodClick(Sender: TObject);
var
  Tag: Integer;
  Method: TJSONObject;
  Others: TJSONArray;
  Entry: TPaymentEntry;
  Kind: TPaymentEntryKind;
  Customer: string;
begin
  if not FCashOpen and not OfferOpenCash then
    Exit;
  if (Status <> 'closing') or (Balance <= 0) then
    Exit;
  Tag := (Sender as TComponent).Tag;
  // Fiado: escolhe o cliente e lança o que falta na conta dele.
  if Tag = 5 then
  begin
    Customer := TCustomerPickerForm.Execute(FSession, Balance, JsonText(FOrder, 'customer_id'));
    if Customer <> '' then
      Pay(JsonText(MethodByCode('FIADO'), 'id'), Balance, '', 'Fiado', Customer);
    Exit;
  end;
  Others := nil;
  try
    if Tag = 6 then
    begin
      Method := nil;
      Others := OtherMethods;
      Kind := pekOther;
    end
    else
    begin
      Method := MethodByCode(ButtonCodes[Tag]);
      case Tag of
        0: Kind := pekCash;
        1: Kind := pekPix;
      else
        Kind := pekCard;
      end;
    end;
    if TPaymentEntryForm.Execute(Kind, Method, Others, Balance, Entry) then
      Pay(Entry.MethodId, Entry.AmountCents, Entry.Reference, Entry.Note, '');
  finally
    Others.Free;
  end;
end;

procedure TPaymentForm.ButtonFeesClick(Sender: TObject);
var
  Body: string;
begin
  if GridPayments.Model.Rows.Count > 0 then
  begin
    LabelMessage.Caption := 'Já há pagamento lançado: taxas e descontos não podem mais mudar.';
    Exit;
  end;
  Body := TOrderFeesForm.Execute(JsonText(FOrder, 'channel') = 'salon', JsonInt(FOrder, 'service_fee_cents') > 0,
    JsonInt(FOrder, 'discount_cents'), JsonText(FOrder, 'discount_reason'));
  if Body <> '' then
    CloseAccount(Body, Status = 'closing');
end;

procedure TPaymentForm.ButtonReceiptClick(Sender: TObject);
var
  Token, Path: string;
  Client: TApiClient;
begin
  Token := FSession.Token;
  Client := FSession.Client;
  Path := FOrderPath + '/print';
  FAuxRunner.Run(
    function: TJSONValue begin Result := Client.Post(Token, Path, '{"kind":"receipt"}'); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then
        LabelMessage.Caption := AError
      else
        LabelMessage.Caption := 'Cupom na fila de impressão (tela Impressão).';
    end);
end;

procedure TPaymentForm.Finish(const APrint: Boolean);
var
  Token, Path, Stage, Body: string;
  Client: TApiClient;
begin
  if Status <> 'paid' then
  begin
    LabelMessage.Caption := 'Ainda falta pagar ' + FormatCents(Balance) + '.';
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
    ModalResult := mrOk;
    Exit;
  end;
  Token := FSession.Token;
  Client := FSession.Client;
  Path := FOrderPath;
  Body := '{"stage":"' + Stage + '"}';
  LabelMessage.Caption := 'Finalizando...';
  FAuxRunner.Run(
    function: TJSONValue
    begin
      if APrint then
        Client.Post(Token, Path + '/print', '{"kind":"receipt"}').Free;
      if Stage <> '' then
        Client.PostAction(Token, Path + '/stage', Body, 0).Free;
      Result := nil;
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then
      begin
        LabelMessage.Caption := AError;
        Exit;
      end;
      FChanged := True;
      ModalResult := mrOk;
    end);
end;

procedure TPaymentForm.ButtonFinishClick(Sender: TObject);
begin
  Finish(False);
end;

procedure TPaymentForm.ButtonFinishPrintClick(Sender: TObject);
begin
  Finish(True);
end;

procedure TPaymentForm.CheckSplitClick(Sender: TObject);
begin
  SplitCard.Visible := CheckSplit.Checked;
  if not CheckSplit.Checked then
    FreeAndNil(FPayItems);
end;

procedure TPaymentForm.ButtonSplitClick(Sender: TObject);
var
  Parts: Integer;
  Token, Path, Body: string;
  Client: TApiClient;
begin
  if not TryStrToInt(Trim(EditParts.Text), Parts) or (Parts < 1) or (Parts > 99) then
  begin
    LabelMessage.Caption := 'Dividir: informe de 1 a 99 partes.';
    Exit;
  end;
  Token := FSession.Token;
  Client := FSession.Client;
  Path := FOrderPath + '/split';
  Body := Format('{"parts":%d}', [Parts]);
  FAuxRunner.Run(
    function: TJSONValue begin Result := Client.PostAction(Token, Path, Body, 0); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var
      Value: TJSONValue;
      Text: string;
    begin
      if AError <> '' then begin LabelMessage.Caption := AError; Exit; end;
      Text := '';
      for Value in (AResult as TJSONObject).GetValue('balance_parts') as TJSONArray do
      begin
        if Text <> '' then Text := Text + ' + ';
        Text := Text + FormatCents((Value as TJSONNumber).AsInt64);
      end;
      LabelMessage.Caption := 'Cada parte: ' + Text + '. Lance um pagamento por parte.';
    end);
end;

procedure TPaymentForm.ButtonItemsValueClick(Sender: TObject);
var
  Row, Body: TJSONObject;
  Items: TJSONArray;
  Remaining: Integer;
  Token, Path, Text: string;
  Client: TApiClient;
begin
  Body := TJSONObject.Create;
  try
    Items := TJSONArray.Create;
    Body.AddPair('items', Items);
    for Row in GridItems.SelectedRows do
    begin
      Remaining := JsonInt(Row, 'quantity') - JsonInt(Row, 'paid_quantity');
      if Remaining > 0 then
        Items.AddElement(TJSONObject.Create.AddPair('item_id', JsonText(Row, 'id'))
          .AddPair('quantity', TJSONNumber.Create(Remaining)));
    end;
    if Items.Count = 0 then
    begin
      LabelMessage.Caption := 'Marque os itens (ainda não pagos) que o próximo pagamento quita.';
      Exit;
    end;
    Text := Body.ToJSON;
  finally
    Body.Free;
  end;
  Token := FSession.Token;
  Client := FSession.Client;
  Path := FOrderPath + '/split';
  FAuxRunner.Run(
    function: TJSONValue begin Result := Client.PostAction(Token, Path, Text, 0); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var
      Data: TJSONObject;
      Value: TJSONValue;
    begin
      if AError <> '' then begin LabelMessage.Caption := AError; Exit; end;
      Data := AResult as TJSONObject;
      FreeAndNil(FPayItems);
      FPayItems := TJSONArray.Create;
      for Value in Data.GetValue('items') as TJSONArray do
        FPayItems.AddElement(TJSONObject.Create
          .AddPair('item_id', JsonText(Value as TJSONObject, 'item_id'))
          .AddPair('quantity', TJSONNumber.Create(JsonInt(Value as TJSONObject, 'quantity'))));
      LabelMessage.Caption := Format('Itens marcados: %s (taxas e desconto proporcionais). Escolha a forma ' +
        'e lance esse valor.', [FormatCents(JsonInt(Data, 'suggested_cents'))]);
    end);
end;

end.
