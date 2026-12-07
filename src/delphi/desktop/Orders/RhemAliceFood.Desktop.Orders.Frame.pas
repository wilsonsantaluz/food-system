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
  Vcl.ComCtrls, RhemAliceFood.Desktop.Core.Api, RhemAliceFood.UI.Controls, RhemAliceFood.UI.DataGrid;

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
    FRunner, FListRunner, FLookupRunner, FPrintRunner: TApiRunner;
    FTabIds, FTables, FZones: TStringList;
    // Cadastros carregados da API (linhas JSON).
    FMethods, FSalonMenu, FDeliveryMenu: TJSONArray;
    FOrder: TJSONObject;
    FSelectId, FNextStage: string;
    function OrdersPath: string;
    function OrderPath(const ASuffix: string = ''): string;
    procedure ShowStatus(const AText: string);
    procedure LoadLookups;
    function MenuRows(const AData: TJSONObject; const AName: string): TJSONArray;
    // AQuiet (atualização periódica): só reconstrói as abas se mudaram, recarrega o pedido
    // mostrado só se a versão mudou e não escreve no rodapé.
    procedure LoadOrders(const AQuiet: Boolean = False);
    procedure LoadOrder(const AId: string);
    procedure ShowOrder;
    procedure ShowNoOrder;
    // Envia uma ação do pedido atual; a resposta (pedido) atualiza a tela e as abas.
    procedure Act(const AMethod, APath, ABody: string; const AVersion: Integer; const ADone: string);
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
  Winapi.Windows, Vcl.Dialogs, RhemAliceFood.Desktop.Orders.NewOrderForm, RhemAliceFood.Desktop.Orders.ItemPickerForm, RhemAliceFood.UI.Dialog,
  RhemAliceFood.Desktop.Orders.PaymentForm;

const
  Channels: array[0..3] of string = ('salon', 'counter', 'pickup', 'delivery');
  ChannelLabels: array[0..3] of string = ('Salão', 'Balcão', 'Retirada', 'Entrega');
  StageCodes: array[0..5] of string = ('started', 'preparing', 'ready', 'dispatched', 'delivered', 'picked_up');
  StageLabels: array[0..5] of string = ('Iniciado', 'Preparando', 'Pronto', 'Em rota', 'Entregue', 'Retirado');
  StatusCodes: array[0..3] of string = ('open', 'closing', 'paid', 'cancelled');
  StatusLabels: array[0..3] of string = ('Aberto', 'Em fechamento', 'Pago', 'Cancelado');
  ItemStatusCodes: array[0..2] of string = ('pending', 'sent', 'cancelled');
  ItemStatusLabels: array[0..2] of string = ('Pendente', 'Enviado', 'Cancelado');
  OriginCodes: array[0..1] of string = ('staff', 'tablet');
  OriginLabels: array[0..1] of string = ('Atendente', 'Tablet');

function LabelOf(const ACode: string; const ACodes, ALabels: array of string): string;
var
  I: Integer;
begin
  for I := 0 to High(ACodes) do
    if ACodes[I] = ACode then
      Exit(ALabels[I]);
  Result := ACode;
end;

function ArrayOf(const AObject: TJSONObject; const AName: string): TJSONArray;
var
  Value: TJSONValue;
begin
  Value := AObject.GetValue(AName);
  if Value is TJSONObject then
    Value := TJSONObject(Value).GetValue('data');
  if Value is TJSONArray then
    Result := TJSONArray(Value)
  else
    Result := nil;
end;

constructor TOrdersFrame.Create(AOwner: TComponent);
begin
  inherited;
  FRunner := TApiRunner.Create(Self);
  FListRunner := TApiRunner.Create(Self);
  FLookupRunner := TApiRunner.Create(Self);
  FPrintRunner := TApiRunner.Create(Self);
  FTabIds := TStringList.Create;
  FTables := TStringList.Create;
  FZones := TStringList.Create;
  FMethods := TJSONArray.Create;
  FSalonMenu := TJSONArray.Create;
  FDeliveryMenu := TJSONArray.Create;
  ShowNoOrder;
end;

destructor TOrdersFrame.Destroy;
begin
  FOrder.Free;
  FTabIds.Free; FTables.Free; FZones.Free;
  FMethods.Free; FSalonMenu.Free; FDeliveryMenu.Free;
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

function TOrdersFrame.OrdersPath: string;
begin
  Result := '/v1/establishments/' + FSession.EstablishmentId + '/orders';
end;

function TOrdersFrame.OrderPath(const ASuffix: string): string;
begin
  Result := OrdersPath + '/' + JsonText(FOrder, 'id') + ASuffix;
end;

procedure TOrdersFrame.ShowStatus(const AText: string);
begin
  LabelMessage.Caption := AText;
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

{ ---------- carga ---------- }

procedure TOrdersFrame.SessionChanged;
begin
  FreeAndNil(FOrder);
  FTabIds.Clear;
  TabsOrders.Tabs.Clear;
  ShowNoOrder;
  if (FSession = nil) or (FSession.Token = '') or (FSession.EstablishmentId = '') then
  begin
    ShowStatus('Entre no sistema e escolha a filial para ver os pedidos.');
    Exit;
  end;
  LoadLookups;
  LoadOrders;
end;

procedure TOrdersFrame.LoadLookups;
var
  Token, Base, CompanyBase: string;
  Client: TApiClient;
begin
  Token := FSession.Token;
  Client := FSession.Client;
  Base := '/v1/establishments/' + FSession.EstablishmentId;
  CompanyBase := '/v1/companies/' + FSession.CompanyId;
  FLookupRunner.Run(
    function: TJSONValue
    var
      Data: TJSONObject;
    begin
      Data := TJSONObject.Create;
      try
        Data.AddPair('tables', Client.Get(Token, Base + '/tables?page_size=100&active=true'));
        Data.AddPair('zones', Client.Get(Token, Base + '/delivery-zones?page_size=100&active=true'));
        Data.AddPair('methods', Client.Get(Token, CompanyBase + '/payment-methods?page_size=100&active=true'));
        Data.AddPair('salon', Client.Get(Token, Base + '/menu-view?channel=salon'));
        Data.AddPair('delivery', Client.Get(Token, Base + '/menu-view?channel=delivery'));
      except
        Data.Free;
        raise;
      end;
      Result := Data;
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var
      Data, Row: TJSONObject;
      Item: TJSONValue;
    begin
      if AError <> '' then
      begin
        ShowStatus('Cadastros não carregados: ' + AError);
        Exit;
      end;
      Data := AResult as TJSONObject;
      FTables.Clear;
      for Item in ArrayOf(Data, 'tables') do
        FTables.AddPair(JsonText(Item as TJSONObject, 'id'), 'Mesa ' + JsonText(Item as TJSONObject, 'identification'));
      FZones.Clear;
      for Item in ArrayOf(Data, 'zones') do
      begin
        Row := Item as TJSONObject;
        FZones.AddPair(JsonText(Row, 'id'), JsonText(Row, 'description') + '  (' +
          FormatCents(JsonInt(Row, 'fee_cents')) + ')');
      end;
      FMethods.Free;
      FMethods := TJSONArray.Create;
      for Item in ArrayOf(Data, 'methods') do
        FMethods.AddElement(Item.Clone as TJSONObject);
      FSalonMenu.Free;
      FSalonMenu := MenuRows(Data, 'salon');
      FDeliveryMenu.Free;
      FDeliveryMenu := MenuRows(Data, 'delivery');
    end);
end;

function TOrdersFrame.MenuRows(const AData: TJSONObject; const AName: string): TJSONArray;
var
  Entry: TJSONValue;
  Line: TJSONObject;
begin
  // Só produtos com preço vigente no canal.
  Result := TJSONArray.Create;
  for Entry in (AData.GetValue(AName) as TJSONObject).GetValue('items') as TJSONArray do
  begin
    Line := Entry as TJSONObject;
    if Line.GetValue('amount_cents') is TJSONNumber then
      Result.AddElement(Line.Clone as TJSONObject);
  end;
end;

procedure TOrdersFrame.LoadOrders(const AQuiet: Boolean);
var
  Token, Path: string;
  Client: TApiClient;
begin
  Token := FSession.Token;
  Client := FSession.Client;
  Path := OrdersPath;
  FListRunner.Run(
    function: TJSONValue begin Result := Client.Get(Token, Path); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var
      Item: TJSONValue;
      Row: TJSONObject;
      Status, Channel, Caption, Keep, ShownVersion: string;
      Index: Integer;
      Ids, Captions: TStringList;
    begin
      if AError <> '' then
      begin
        // Na atualização periódica uma falha momentânea não apaga a mensagem do funcionário.
        if not AQuiet then
          ShowStatus(AError);
        Exit;
      end;
      Keep := FSelectId;
      if (Keep = '') and (FOrder <> nil) then
        Keep := JsonText(FOrder, 'id');
      ShownVersion := '';
      Ids := TStringList.Create;
      Captions := TStringList.Create;
      try
        // Abas: pedidos em andamento, mais retirada/entrega pagas que ainda não terminaram.
        for Item in ArrayOf(AResult as TJSONObject, 'data') do
        begin
          Row := Item as TJSONObject;
          Status := JsonText(Row, 'status');
          Channel := JsonText(Row, 'channel');
          if not ((Status = 'open') or (Status = 'closing') or ((Status = 'paid') and
            (JsonText(Row, 'stage') <> '') and (JsonText(Row, 'stage') <> 'delivered') and
            (JsonText(Row, 'stage') <> 'picked_up'))) then
            Continue;
          Caption := '#' + JsonText(Row, 'number') + ' ';
          if JsonText(Row, 'table_identification') <> '' then
            Caption := Caption + 'Mesa ' + JsonText(Row, 'table_identification')
          else
            Caption := Caption + LabelOf(Channel, Channels, ChannelLabels);
          if JsonText(Row, 'customer_name') <> '' then
            Caption := Caption + ' · ' + JsonText(Row, 'customer_name');
          Ids.Add(JsonText(Row, 'id'));
          Captions.Add(Caption);
          if JsonText(Row, 'id') = Keep then
            ShownVersion := JsonText(Row, 'version');
        end;
        // Atualização periódica sem mudança nas abas: não mexe na tela, só no pedido mostrado.
        if AQuiet and (Ids.Text = FTabIds.Text) and (Captions.Text = TabsOrders.Tabs.Text) then
        begin
          if (FOrder <> nil) and (ShownVersion <> '') and (ShownVersion <> JsonText(FOrder, 'version')) then
            LoadOrder(JsonText(FOrder, 'id'));
          Exit;
        end;
        FTabIds.Assign(Ids);
        TabsOrders.Tabs.BeginUpdate;
        try
          TabsOrders.Tabs.Assign(Captions);
        finally
          TabsOrders.Tabs.EndUpdate;
        end;
      finally
        Captions.Free;
        Ids.Free;
      end;
      FSelectId := '';
      Index := FTabIds.IndexOf(Keep);
      if (Index < 0) and (FTabIds.Count > 0) then
        Index := 0;
      if Index >= 0 then
      begin
        TabsOrders.TabIndex := Index;
        if (FOrder = nil) or (JsonText(FOrder, 'id') <> FTabIds[Index]) or
          (AQuiet and (ShownVersion <> '') and (ShownVersion <> JsonText(FOrder, 'version'))) then
          LoadOrder(FTabIds[Index]);
      end
      else
      begin
        // O pedido mostrado terminou (pago e finalizado, ou cancelado).
        FreeAndNil(FOrder);
        ShowNoOrder;
      end;
      if not AQuiet then
        ShowStatus(Format('%d pedido(s) em andamento.', [FTabIds.Count]));
    end);
end;

procedure TOrdersFrame.LoadOrder(const AId: string);
var
  Token, Path: string;
  Client: TApiClient;
begin
  Token := FSession.Token;
  Client := FSession.Client;
  Path := OrdersPath + '/' + AId;
  FRunner.Run(
    function: TJSONValue begin Result := Client.Get(Token, Path); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then
      begin
        ShowStatus(AError);
        Exit;
      end;
      FOrder.Free;
      FOrder := TJSONObject(AResult.Clone);
      ShowOrder;
    end);
end;

{ ---------- exibição ---------- }

procedure TOrdersFrame.ShowNoOrder;
begin
  OrderBody.Visible := False;
  GridItems.ClearRows;
end;

procedure TOrdersFrame.ShowOrder;
var
  Channel, Status, Stage, Info, Address: string;
  Rows: TJSONArray;
  Item: TJSONValue;
  Row, Place: TJSONObject;
  I, Current: Integer;
  Open, Closing: Boolean;
begin
  if FOrder = nil then
  begin
    ShowNoOrder;
    Exit;
  end;
  OrderBody.Visible := True;
  Channel := JsonText(FOrder, 'channel');
  Status := JsonText(FOrder, 'status');
  Stage := JsonText(FOrder, 'stage');
  Open := Status = 'open';
  Closing := Status = 'closing';
  InfoCard.Title := 'Pedido ' + JsonText(FOrder, 'number') + ' · ' + LabelOf(Channel, Channels, ChannelLabels) +
    ' · ' + LabelOf(Status, StatusCodes, StatusLabels);
  Info := '';
  if JsonText(FOrder, 'table_identification') <> '' then
    Info := 'Mesa ' + JsonText(FOrder, 'table_identification') + '   ';
  if JsonText(FOrder, 'call_number') <> '' then
    Info := Info + 'Senha ' + JsonText(FOrder, 'call_number') + '   ';
  if JsonText(FOrder, 'customer_name') <> '' then
    Info := Info + 'Cliente: ' + JsonText(FOrder, 'customer_name') + ' ' + JsonText(FOrder, 'customer_phone') + '   ';
  if FOrder.GetValue('delivery_address') is TJSONObject then
  begin
    Place := FOrder.GetValue('delivery_address') as TJSONObject;
    Address := JsonText(Place, 'street') + ', ' + JsonText(Place, 'number') + ' ' + JsonText(Place, 'district') +
      ' - ' + JsonText(Place, 'city');
    Info := Info + 'Entrega: ' + Address + ' (' + JsonText(FOrder, 'delivery_zone_description') + ')   ';
  end;
  if Stage <> '' then
    Info := Info + 'Etapa: ' + LabelOf(Stage, StageCodes, StageLabels) + '   ';
  if JsonText(FOrder, 'note') <> '' then
    Info := Info + 'Obs.: ' + JsonText(FOrder, 'note') + '   ';
  Info := Info + sLineBreak + Format('Subtotal %s   Serviço %s   Entrega %s   Desconto %s   Total %s   Pago %s   ' +
    'Falta %s', [FormatCents(JsonInt(FOrder, 'subtotal_cents')), FormatCents(JsonInt(FOrder, 'service_fee_cents')),
    FormatCents(JsonInt(FOrder, 'delivery_fee_cents')), FormatCents(JsonInt(FOrder, 'discount_cents')),
    FormatCents(JsonInt(FOrder, 'total_cents')), FormatCents(JsonInt(FOrder, 'paid_cents') -
    JsonInt(FOrder, 'change_cents')), FormatCents(JsonInt(FOrder, 'balance_cents'))]);
  InfoCard.Description := Info;
  // Itens com a situação em português.
  Rows := TJSONArray.Create;
  try
    for Item in FOrder.GetValue('items') as TJSONArray do
    begin
      Row := TJSONObject(Item.Clone);
      Row.AddPair('status_label', LabelOf(JsonText(Row, 'status'), ItemStatusCodes, ItemStatusLabels));
      Row.AddPair('origin_label', LabelOf(JsonText(Row, 'origin'), OriginCodes, OriginLabels));
      Rows.AddElement(Row);
    end;
    GridItems.SetRows(Rows);
  finally
    Rows.Free;
  end;
  // Próxima etapa do canal (retirada: ... Pronto → Retirado; entrega: ... Em rota → Entregue).
  FNextStage := '';
  Current := -1;
  for I := 0 to High(StageCodes) do
    if StageCodes[I] = Stage then
      Current := I;
  if Current >= 0 then
    for I := Current + 1 to High(StageCodes) do
      if ((Channel = 'delivery') and (StageCodes[I] <> 'picked_up')) or
        ((Channel = 'pickup') and (StageCodes[I] <> 'dispatched') and (StageCodes[I] <> 'delivered')) then
      begin
        FNextStage := StageCodes[I];
        Break;
      end;
  ButtonStage.Visible := FNextStage <> '';
  if FNextStage <> '' then
    ButtonStage.Caption := LabelOf(FNextStage, StageCodes, StageLabels);
  ButtonAddItem.Enabled := Open;
  ButtonSend.Enabled := Open;
  ButtonCancelItem.Enabled := Open;
  ButtonPay.Enabled := Open or Closing;
  ButtonCancelOrder.Enabled := Open or Closing;
  ButtonPrintBill.Enabled := Status <> 'cancelled';
end;

procedure TOrdersFrame.TabsOrdersChange(Sender: TObject);
begin
  if (TabsOrders.TabIndex >= 0) and (TabsOrders.TabIndex < FTabIds.Count) then
    LoadOrder(FTabIds[TabsOrders.TabIndex]);
end;

procedure TOrdersFrame.TimerRefreshTimer(Sender: TObject);
var
  Host: TCustomForm;
begin
  // Pedidos de outros dispositivos (tablet da mesa, outro caixa) aparecem sem clicar em Atualizar.
  Host := GetParentForm(Self);
  if (FSession = nil) or (FSession.Token = '') or (FSession.EstablishmentId = '') or not Showing or
    (Host = nil) or (Screen.ActiveForm <> Host) or FRunner.Busy or FListRunner.Busy then
    Exit;
  LoadOrders(True);
end;

procedure TOrdersFrame.ButtonRefreshClick(Sender: TObject);
begin
  SessionChanged;
end;

{ ---------- ações do pedido ---------- }

procedure TOrdersFrame.Act(const AMethod, APath, ABody: string; const AVersion: Integer; const ADone: string);
var
  Token: string;
  Client: TApiClient;
begin
  if (FSession = nil) or FRunner.Busy then
    Exit;
  Token := FSession.Token;
  Client := FSession.Client;
  ShowStatus('Enviando...');
  FRunner.Run(
    function: TJSONValue
    begin
      // AVersion: -1 = cria (201); 0 = ação sem If-Match (200); > 0 = ação com If-Match (200).
      if AVersion < 0 then
        Result := Client.Post(Token, APath, ABody)
      else
        Result := Client.PostAction(Token, APath, ABody, AVersion);
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then
      begin
        ShowStatus(AError);
        Exit;
      end;
      FOrder.Free;
      FOrder := TJSONObject(AResult.Clone);
      FSelectId := JsonText(FOrder, 'id');
      ShowOrder;
      LoadOrders;
      ShowStatus(ADone);
    end);
end;

procedure TOrdersFrame.SelectOrder(const AOrderId: string);
begin
  FSelectId := AOrderId;
  LoadOrder(AOrderId);
end;

procedure TOrdersFrame.OpenTable(const ATableId: string);
begin
  if (FSession = nil) or (FSession.EstablishmentId = '') then
    Exit;
  Act('POST', OrdersPath, '{"channel":"salon","table_id":"' + ATableId + '"}', -1,
    'Pedido aberto na mesa. Lance os itens (F3).');
end;

procedure TOrdersFrame.ButtonNewClick(Sender: TObject);
var
  Body: string;
begin
  if (FSession = nil) or (FSession.EstablishmentId = '') then
    Exit;
  Body := TNewOrderForm.Execute(FSession, FTables, FZones);
  if Body <> '' then
    Act('POST', OrdersPath, Body, -1, 'Pedido aberto. Lance os itens (F3).');
end;

procedure TOrdersFrame.ButtonAddItemClick(Sender: TObject);
var
  Menu: TJSONArray;
  Channel: string;
begin
  if FOrder = nil then
    Exit;
  // Retirada e entrega usam o cardápio do delivery.
  Channel := JsonText(FOrder, 'channel');
  if (Channel = 'pickup') or (Channel = 'delivery') then
    Menu := FDeliveryMenu
  else
    Menu := FSalonMenu;
  if TItemPickerForm.Execute(FSession, Menu, OrderPath('/items'), InfoCard.Title) > 0 then
  begin
    LoadOrder(JsonText(FOrder, 'id'));
    ShowStatus('Itens lançados. Envie à produção (F4).');
  end;
end;

procedure TOrdersFrame.ButtonCancelItemClick(Sender: TObject);
var
  Row, Body: TJSONObject;
  Reason: string;
begin
  Row := GridItems.FocusedRow;
  if (FOrder = nil) or (Row = nil) then
  begin
    ShowStatus('Selecione o item na lista.');
    Exit;
  end;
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
  Body := TJSONObject.Create;
  try
    if Reason <> '' then
      Body.AddPair('reason', Reason);
    Act('POST', OrderPath('/items/' + JsonText(Row, 'id') + '/cancel'), Body.ToJSON, 0, 'Item cancelado.');
  finally
    Body.Free;
  end;
end;

procedure TOrdersFrame.ButtonSendClick(Sender: TObject);
begin
  if FOrder <> nil then
    Act('POST', OrderPath('/send'), '{}', 0, 'Itens enviados à produção.');
end;

procedure TOrdersFrame.ButtonStageClick(Sender: TObject);
begin
  if (FOrder <> nil) and (FNextStage <> '') then
    Act('POST', OrderPath('/stage'), '{"stage":"' + FNextStage + '"}', 0, 'Etapa atualizada.');
end;

procedure TOrdersFrame.ButtonPrintBillClick(Sender: TObject);
var
  Token, Path: string;
  Client: TApiClient;
begin
  if FOrder = nil then
    Exit;
  Token := FSession.Token;
  Client := FSession.Client;
  Path := OrderPath('/print');
  FPrintRunner.Run(
    function: TJSONValue begin Result := Client.Post(Token, Path, '{"kind":"bill"}'); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then
        ShowStatus(AError)
      else
        ShowStatus('Pré-conta na fila de impressão (tela Impressão).');
    end);
end;

procedure TOrdersFrame.ButtonPayClick(Sender: TObject);
begin
  if FOrder = nil then
    Exit;
  if TPaymentForm.Execute(FSession, FOrder, FMethods, OrderPath) then
  begin
    // Recarrega as abas; o pedido quitado e finalizado sai delas.
    FSelectId := JsonText(FOrder, 'id');
    FreeAndNil(FOrder);
    ShowNoOrder;
    LoadOrders;
  end;
end;

procedure TOrdersFrame.ButtonCancelOrderClick(Sender: TObject);
var
  Reason: string;
  Body: TJSONObject;
begin
  if FOrder = nil then
    Exit;
  Reason := '';
  if not TRhemDialog.AskText('Cancelar pedido', 'Motivo do cancelamento:', '', Reason,
    False, 'Cancelar pedido', 'Motivo') then
    Exit;
  Body := TJSONObject.Create;
  try
    Body.AddPair('reason', Reason);
    Act('POST', OrderPath('/cancel'), Body.ToJSON, JsonInt(FOrder, 'version'), 'Pedido cancelado.');
  finally
    Body.Free;
  end;
end;

end.
