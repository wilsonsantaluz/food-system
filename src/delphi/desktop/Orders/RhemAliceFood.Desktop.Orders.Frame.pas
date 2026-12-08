unit RhemAliceFood.Desktop.Orders.Frame;

// Tela "Pedidos" da filial selecionada, em abas como no Consumer: cada aba é um pedido em
// andamento (salão, balcão, retirada ou entrega). A tela só mostra o pedido e os itens; cada
// tarefa abre a sua janela modal, para não misturar tudo numa tela:
//  - Novo pedido (F2): TNewOrderForm (tipo, mesa, cliente pesquisado, endereço);
//  - Lançar item (F3): TItemPickerForm (pesquisa no cardápio em grade, complementos);
//  - Receber (F9): TPaymentForm (taxas e descontos, formas com atalho, troco, divisão);
//    com o caixa fechado, a própria modal oferece abrir o caixa.
// Sem regra de negócio aqui: a API valida, calcula totais, taxas e troco.
// Fase 9.4: itens pedidos pelo tablet da mesa entram na mesma comanda (coluna Origem). A tela
// se atualiza sozinha a cada 15 s (TimerRefresh), só quando está visível, sem janela modal aberta
// e sem ação em andamento; não troca a aba nem a mensagem do rodapé e preserva o item focado.

interface

uses
  System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls,
  Vcl.ComCtrls, RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Orders.Controller,
  RhemAliceFood.Desktop.Orders.View, RhemAliceFood.UI.Controls, RhemAliceFood.UI.DataGrid;

type
  TOrdersFrame = class(TFrame, IDesktopPage)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    ButtonNew: TRhemButton;
    ButtonRefresh: TRhemButton;
    TabsOrders: TTabControl;
    FooterBar: TRhemCard;
    LabelMessage: TLabel;
    OrderBody: TRhemCard;
    InfoCard: TRhemCard;
    ActionBar: TRhemCard;
    ButtonAddItem: TRhemButton;
    ButtonSend: TRhemButton;
    ButtonCancelItem: TRhemButton;
    ButtonPrintBill: TRhemButton;
    ButtonStage: TRhemButton;
    ButtonCancelOrder: TRhemButton;
    ButtonPay: TRhemButton;
    GridItems: TRhemDataGrid;
    TimerRefresh: TTimer;
    procedure ButtonNewClick(Sender: TObject);
    procedure ButtonRefreshClick(Sender: TObject);
    procedure TabsOrdersChange(Sender: TObject);
    procedure ButtonAddItemClick(Sender: TObject);
    procedure ButtonCancelItemClick(Sender: TObject);
    procedure ButtonSendClick(Sender: TObject);
    procedure ButtonStageClick(Sender: TObject);
    procedure ButtonPrintBillClick(Sender: TObject);
    procedure ButtonPayClick(Sender: TObject);
    procedure ButtonCancelOrderClick(Sender: TObject);
    procedure TimerRefreshTimer(Sender: TObject);
  private
    FSession: TDesktopSession;
    FController: TOrdersController;
    procedure ShowStatus(const AText: string);
    procedure ShowTabs(const ATabs: TArray<TOrderTab>; const AIndex: Integer);
    procedure ShowOrder(const AOrder: TJSONObject);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure ApplyTheme;
    procedure AttachSession(ASession: TDesktopSession);
    procedure SessionChanged;
    // Teclas da tela (chamado pelo formulário principal). True = tecla tratada.
    function HandleShortcut(const AKey: Word; const AShift: TShiftState): Boolean;
    // Vindos do mapa de mesas do dashboard: mostra o pedido ou abre um pedido na mesa livre.
    procedure SelectOrder(const AOrderId: string);
    procedure OpenTable(const ATableId: string);
  end;

implementation

{$R *.dfm}

uses
  Winapi.Windows, RhemAliceFood.Desktop.Orders.NewOrderForm, RhemAliceFood.Desktop.Orders.ItemPickerForm,
  RhemAliceFood.UI.Dialog, RhemAliceFood.Desktop.Orders.PaymentForm, RhemAliceFood.Desktop.Core.Tasks,
  RhemAliceFood.Desktop.Orders.Gateway;

constructor TOrdersFrame.Create(AOwner: TComponent);
begin
  inherited;
  FController := TOrdersController.Create(NewTaskRunner, NewLookupRunner, NewLookupRunner, NewTaskRunner,
    function: IOrdersGateway
    begin
      Result := NewOrdersGateway(FSession);
    end);
  FController.OnStatus := procedure(AText: string) begin ShowStatus(AText); end;
  FController.OnTabs := procedure(ATabs: TArray<TOrderTab>; AIndex: Integer) begin ShowTabs(ATabs, AIndex); end;
  FController.OnOrder := procedure(AOrder: TJSONObject) begin ShowOrder(AOrder); end;
  ShowOrder(nil);
end;

destructor TOrdersFrame.Destroy;
begin
  // O controller espera as chamadas em andamento antes de os controles sumirem.
  FreeAndNil(FController);
  inherited;
end;

procedure TOrdersFrame.ApplyTheme;
begin
  // Os componentes Rhem seguem o tema sozinhos.
end;

procedure TOrdersFrame.AttachSession(ASession: TDesktopSession);
begin
  FSession := ASession;
end;

procedure TOrdersFrame.SessionChanged;
begin
  FController.Reload;
end;

procedure TOrdersFrame.ShowStatus(const AText: string);
begin
  LabelMessage.Caption := AText;
end;

procedure TOrdersFrame.ShowTabs(const ATabs: TArray<TOrderTab>; const AIndex: Integer);
var
  Tab: TOrderTab;
begin
  TabsOrders.Tabs.BeginUpdate;
  try
    TabsOrders.Tabs.Clear;
    for Tab in ATabs do
      TabsOrders.Tabs.Add(Tab.Caption);
  finally
    TabsOrders.Tabs.EndUpdate;
  end;
  if AIndex >= 0 then
    TabsOrders.TabIndex := AIndex;
end;

procedure TOrdersFrame.ShowOrder(const AOrder: TJSONObject);
var
  Rows: TJSONArray;
  Commands: TOrderCommands;
  Stage: string;
begin
  OrderBody.Visible := AOrder <> nil;
  if AOrder = nil then
  begin
    GridItems.ClearRows;
    Exit;
  end;
  InfoCard.Title := OrderTitle(AOrder);
  InfoCard.Description := OrderInfo(AOrder);
  Rows := OrderItemRows(AOrder);
  try
    GridItems.SetRows(Rows);
  finally
    Rows.Free;
  end;
  Stage := NextStage(JsonText(AOrder, 'channel'), JsonText(AOrder, 'stage'));
  ButtonStage.Visible := Stage <> '';
  if Stage <> '' then
    ButtonStage.Caption := StageLabel(Stage);
  Commands := OrderCommands(JsonText(AOrder, 'status'));
  ButtonAddItem.Enabled := Commands.AddItem;
  ButtonSend.Enabled := Commands.Send;
  ButtonCancelItem.Enabled := Commands.CancelItem;
  ButtonPay.Enabled := Commands.Pay;
  ButtonCancelOrder.Enabled := Commands.CancelOrder;
  ButtonPrintBill.Enabled := Commands.PrintBill;
end;

function TOrdersFrame.HandleShortcut(const AKey: Word; const AShift: TShiftState): Boolean;
begin
  Result := AShift = [];
  if not Result then
    Exit;
  case AKey of
    VK_F2: ButtonNewClick(nil);
    VK_F3: if ButtonAddItem.Enabled then ButtonAddItemClick(nil);
    VK_F4: if ButtonSend.Enabled then ButtonSendClick(nil);
    VK_F9: if ButtonPay.Enabled then ButtonPayClick(nil);
  else
    Result := False;
  end;
end;

procedure TOrdersFrame.TabsOrdersChange(Sender: TObject);
begin
  FController.SelectTab(TabsOrders.TabIndex);
end;

procedure TOrdersFrame.TimerRefreshTimer(Sender: TObject);
var
  Host: TCustomForm;
begin
  // Pedidos de outros dispositivos aparecem sem clicar em Atualizar.
  Host := GetParentForm(Self);
  if (FSession = nil) or (FSession.Token = '') or (FSession.EstablishmentId = '') or not Showing or
    (Host = nil) or (Screen.ActiveForm <> Host) or not FController.Idle then
    Exit;
  FController.LoadOrders(True);
end;

procedure TOrdersFrame.ButtonRefreshClick(Sender: TObject);
begin
  SessionChanged;
end;

procedure TOrdersFrame.SelectOrder(const AOrderId: string);
begin
  FController.SelectOrder(AOrderId);
end;

procedure TOrdersFrame.OpenTable(const ATableId: string);
begin
  FController.OpenTable(ATableId);
end;

procedure TOrdersFrame.ButtonNewClick(Sender: TObject);
var
  Body: string;
begin
  if (FSession = nil) or (FSession.EstablishmentId = '') then
    Exit;
  Body := TNewOrderForm.Execute(FSession, FController.Tables, FController.Zones);
  if Body <> '' then
    FController.CreateOrder(Body);
end;

procedure TOrdersFrame.ButtonAddItemClick(Sender: TObject);
begin
  if FController.Order = nil then
    Exit;
  if TItemPickerForm.Execute(FSession, FController.CurrentMenu, FController.OrderId, InfoCard.Title) > 0 then
  begin
    FController.LoadOrder(FController.OrderId);
    ShowStatus('Itens lançados. Envie à produção (F4).');
  end;
end;

procedure TOrdersFrame.ButtonCancelItemClick(Sender: TObject);
var
  Row: TJSONObject;
  ItemId, Reason: string;
begin
  Row := GridItems.FocusedRow;
  if (FController.Order = nil) or (Row = nil) then
  begin
    ShowStatus('Selecione o item na lista.');
    Exit;
  end;
  ItemId := JsonText(Row, 'id');
  Reason := '';
  if JsonText(Row, 'status') = 'sent' then
  begin
    if not TRhemDialog.AskText('Cancelar item', 'Motivo (item já enviado à produção):', '',
      Reason, False, 'Cancelar item', 'Motivo') then
      Exit;
  end
  else if not TRhemDialog.Confirm('Cancelar item',
    'Cancelar o item "' + JsonText(Row, 'description') + '"?', rdkWarning, 'Cancelar item', 'Voltar') then
    Exit;
  FController.CancelItem(ItemId, Reason);
end;

procedure TOrdersFrame.ButtonSendClick(Sender: TObject);
begin
  FController.SendToProduction;
end;

procedure TOrdersFrame.ButtonStageClick(Sender: TObject);
begin
  FController.AdvanceStage;
end;

procedure TOrdersFrame.ButtonPrintBillClick(Sender: TObject);
begin
  FController.PrintBill;
end;

procedure TOrdersFrame.ButtonPayClick(Sender: TObject);
begin
  if (FController.Order <> nil) and TPaymentForm.Execute(FSession, FController.Order, FController.Methods) then
    FController.AfterPayment;
end;

procedure TOrdersFrame.ButtonCancelOrderClick(Sender: TObject);
var
  Reason: string;
begin
  if FController.Order = nil then
    Exit;
  Reason := '';
  if TRhemDialog.AskText('Cancelar pedido', 'Motivo do cancelamento:', '', Reason,
    False, 'Cancelar pedido', 'Motivo') then
    FController.CancelOrder(Reason);
end;

end.
