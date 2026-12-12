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
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Orders.PaymentController,
  RhemAliceFood.UI.Controls, RhemAliceFood.UI.DataGrid;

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
    ButtonTerminal: TRhemButton;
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
    procedure ButtonTerminalClick(Sender: TObject);
  private
    FSession: TDesktopSession;
    FController: TPaymentController;
    procedure Bind(const AOrder: TJSONObject; const AMethods: TJSONArray);
    procedure ShowOrder;
    procedure UpdateButtons;
    procedure ShowCash(const AOpen: Boolean; const AText: string);
    function OfferOpenCash: Boolean;
    // True quando o operador escolheu lançar sem a maquininha.
    function ChargeOnTerminal(const AMethodId, AMethodName: string; const AAmount: Int64): Boolean;
  public
    destructor Destroy; override;
    // AOrder e AMethods não mudam de dono. Devolve True se o pedido mudou (recarregar a tela).
    class function Execute(ASession: TDesktopSession; const AOrder: TJSONObject;
      const AMethods: TJSONArray): Boolean;
  end;

implementation

{$R *.dfm}

uses
  RhemAliceFood.Desktop.Cash.OpenForm, RhemAliceFood.Desktop.Orders.PaymentEntryForm,
  RhemAliceFood.Desktop.Customers.PickerForm, RhemAliceFood.Desktop.Orders.FeesForm,
  RhemAliceFood.Desktop.Orders.EntryControllers, RhemAliceFood.Desktop.Orders.Gateway,
  RhemAliceFood.Desktop.Core.Tasks, RhemAliceFood.Desktop.Orders.CardForm;

procedure TPaymentForm.Bind(const AOrder: TJSONObject; const AMethods: TJSONArray);
begin
  FController := TPaymentController.Create(NewTaskRunner, NewTaskRunner, NewTaskRunner,
    function: IOrdersGateway
    begin
      Result := NewOrdersGateway(FSession);
    end, AOrder, AMethods);
  FController.OnStatus := procedure(AText: string) begin LabelMessage.Caption := AText; end;
  FController.OnOrder := procedure begin ShowOrder; end;
  FController.OnCash := procedure(AOpen: Boolean; AText: string) begin ShowCash(AOpen, AText); end;
  FController.OnFinished := procedure begin ModalResult := mrOk; end;
end;

destructor TPaymentForm.Destroy;
begin
  FreeAndNil(FController);
  inherited;
end;

class function TPaymentForm.Execute(ASession: TDesktopSession; const AOrder: TJSONObject;
  const AMethods: TJSONArray): Boolean;
var
  Form: TPaymentForm;
begin
  Form := TPaymentForm.Create(nil);
  try
    Form.FSession := ASession;
    Form.Bind(AOrder, AMethods);
    Form.Caption := 'Pagamento · Pedido ' + JsonText(AOrder, 'number');
    if JsonText(AOrder, 'table_identification') <> '' then
      Form.Caption := 'Pagamento · Mesa ' + JsonText(AOrder, 'table_identification') + ', pedido ' +
        JsonText(AOrder, 'number');
    // Formas sem cadastro ativo somem.
    Form.ButtonCash.Visible := Form.FController.MethodByCode('DIN') <> nil;
    Form.ButtonPix.Visible := Form.FController.MethodByCode('PIX') <> nil;
    Form.ButtonCredit.Visible := Form.FController.MethodByCode('CRE') <> nil;
    Form.ButtonDebit.Visible := Form.FController.MethodByCode('DEB') <> nil;
    Form.ButtonMeal.Visible := Form.FController.MethodByCode('VR') <> nil;
    Form.ButtonOnAccount.Visible := Form.FController.MethodByCode('FIADO') <> nil;
    Form.SplitCard.Visible := False;
    Form.ShowOrder;
    Form.ShowModal;
    Result := Form.FController.Changed;
  finally
    Form.Free;
  end;
end;

procedure TPaymentForm.ShowOrder;

  procedure Fill(const AGrid: TRhemDataGrid; const ARows: TJSONArray);
  begin
    try
      AGrid.SetRows(ARows);
    finally
      ARows.Free;
    end;
  end;

begin
  Fill(GridSummary, FController.SummaryRows);
  Fill(GridPayments, FController.PaymentRows);
  PaymentsCard.Title := Format('Pagamentos lançados (%d)', [GridPayments.Model.Rows.Count]);
  Fill(GridItems, FController.ItemRows);
  TotalCard.Title := FController.PaidText;
  TotalCard.Description := FController.MissingText;
  UpdateButtons;
end;

procedure TPaymentForm.UpdateButtons;
var
  CanPay: Boolean;
  Status: string;
begin
  Status := FController.Status;
  CanPay := FController.CanPay;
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

procedure TPaymentForm.ShowCash(const AOpen: Boolean; const AText: string);
begin
  ButtonOpenCash.Visible := not AOpen;
  LabelCash.Caption := AText;
end;

function TPaymentForm.OfferOpenCash: Boolean;
begin
  Result := TCashOpenForm.Execute(FSession, 'Seu caixa está fechado. Abra o caixa para receber este pedido.');
  if Result then
    FController.CashOpened;
end;

procedure TPaymentForm.ButtonOpenCashClick(Sender: TObject);
begin
  OfferOpenCash;
end;

procedure TPaymentForm.FormShow(Sender: TObject);
begin
  FController.CheckCash(
    procedure
    begin
      OfferOpenCash;
    end);
  FController.LoadCardOptions(
    procedure
    begin
      ButtonTerminal.Visible := FController.CardEnabled;
      // Pedido ainda aberto: fecha a conta para já receber.
      FController.CloseIfOpen;
    end);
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
    'M': Button := ButtonTerminal;
  else
    Exit;
  end;
  Key := #0;
  if Button.Visible and Button.Enabled then
    Button.OnClick(Button);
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
  if not FController.CashOpen and not OfferOpenCash then
    Exit;
  if not FController.CanPay then
    Exit;
  Tag := (Sender as TComponent).Tag;
  // Fiado: escolhe o cliente e lança o que falta na conta dele.
  if Tag = 5 then
  begin
    Customer := TCustomerPickerForm.Execute(FSession, FController.Balance,
      JsonText(FController.Order, 'customer_id'));
    if Customer <> '' then
    begin
      Entry := Default(TPaymentEntry);
      Entry.MethodId := JsonText(FController.MethodByCode('FIADO'), 'id');
      Entry.AmountCents := FController.Balance;
      Entry.Note := 'Fiado';
      FController.Pay(Entry, Customer);
    end;
    Exit;
  end;
  Others := nil;
  try
    if Tag = 6 then
    begin
      Method := nil;
      Others := FController.OtherMethods;
      Kind := pekOther;
    end
    else
    begin
      Method := FController.MethodByCode(PaymentButtonCodes[Tag]);
      case Tag of
        0: Kind := pekCash;
        1: Kind := pekPix;
      else
        Kind := pekCard;
      end;
    end;
    // Forma integrada: quem confirma é a maquininha.
    if (Method <> nil) and (FController.CardKind(JsonText(Method, 'id')) <> '') and
      not ChargeOnTerminal(JsonText(Method, 'id'), JsonText(Method, 'description'), FController.Balance) then
      Exit;
    if TPaymentEntryForm.Execute(Kind, Method, Others, FController.Balance, Entry) then
    begin
      if (Method <> nil) or (FController.CardKind(Entry.MethodId) = '') or
        ChargeOnTerminal(Entry.MethodId, 'Outros', Entry.AmountCents) then
        FController.Pay(Entry, '');
    end;
  finally
    Others.Free;
  end;
end;

function TPaymentForm.ChargeOnTerminal(const AMethodId, AMethodName: string; const AAmount: Int64): Boolean;
var
  Request: TCardChargeRequest;
  Recorded: Boolean;
begin
  Request := Default(TCardChargeRequest);
  Request.OrderId := JsonText(FController.Order, 'id');
  Request.MethodId := AMethodId;
  Request.MethodName := AMethodName;
  Request.Kind := FController.CardKind(AMethodId);
  Request.Amount := AAmount;
  Request.Balance := FController.Balance;
  if AMethodId <> '' then
    Request.Items := FController.SplitItems;
  Request.AllowManual := (AMethodId <> '') and not JsonBool(FController.CardOptions, 'block_manual');
  if TCardForm.Execute(FSession, FController.CardOptions, Request, Recorded, Result) and (AMethodId <> '') then
    FController.ClearSplit;
  if Recorded or ((AMethodId <> '') and not Result) then
    FController.Reload;
end;

procedure TPaymentForm.ButtonTerminalClick(Sender: TObject);
begin
  ChargeOnTerminal('', '', 0);
end;

procedure TPaymentForm.ButtonFeesClick(Sender: TObject);
var
  Order: TJSONObject;
  Body: string;
begin
  if GridPayments.Model.Rows.Count > 0 then
  begin
    LabelMessage.Caption := 'Já há pagamento lançado: taxas e descontos não podem mais mudar.';
    Exit;
  end;
  Order := FController.Order;
  Body := TOrderFeesForm.Execute(JsonText(Order, 'channel') = 'salon', JsonInt(Order, 'service_fee_cents') > 0,
    JsonInt(Order, 'discount_cents'), JsonText(Order, 'discount_reason'));
  if Body <> '' then
    FController.CloseAccount(Body, FController.Status = 'closing');
end;

procedure TPaymentForm.ButtonReceiptClick(Sender: TObject);
begin
  FController.PrintReceipt;
end;

procedure TPaymentForm.ButtonFinishClick(Sender: TObject);
begin
  FController.Finish(False);
end;

procedure TPaymentForm.ButtonFinishPrintClick(Sender: TObject);
begin
  FController.Finish(True);
end;

procedure TPaymentForm.CheckSplitClick(Sender: TObject);
begin
  SplitCard.Visible := CheckSplit.Checked;
  if not CheckSplit.Checked and (FController <> nil) then
    FController.ClearSplit;
end;

procedure TPaymentForm.ButtonSplitClick(Sender: TObject);
begin
  FController.SplitParts(EditParts.Text);
end;

procedure TPaymentForm.ButtonItemsValueClick(Sender: TObject);
begin
  FController.SplitSelected(GridItems.SelectedRows);
end;

end.
