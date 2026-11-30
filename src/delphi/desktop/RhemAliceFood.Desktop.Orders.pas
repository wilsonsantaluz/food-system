unit RhemAliceFood.Desktop.Orders;

// Tela "Pedidos" da filial selecionada, em abas como no Consumer: cada aba é um pedido em
// andamento (salão, balcão, retirada ou entrega). Abrir pedido (mesa, cliente, endereço,
// região), lançar e cancelar itens, enviar à produção, avançar a etapa, fechar com desconto,
// reabrir, receber pagamentos e cancelar. Layout inteiro no .dfm; as abas são os pedidos (dados).
// Sem regra de negócio aqui: a API valida, calcula totais, taxas e troco.

interface

uses
  System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls,
  Vcl.ComCtrls, RhemAliceFood.Desktop.Api, RhemAliceFood.UI.Controls, RhemAliceFood.UI.DataGrid;

type
  TOrdersFrame = class(TFrame, IDesktopPage)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    ButtonNew: TRhemButton;
    ButtonRefresh: TRhemButton;
    TabsOrders: TTabControl;
    NewCard: TRhemCard;
    NewRow1: TRhemCard;
    FieldChannel: TRhemFormField;
    ComboChannel: TComboBox;
    FieldTable: TRhemFormField;
    ComboTable: TComboBox;
    FieldZone: TRhemFormField;
    ComboZone: TComboBox;
    FieldNote: TRhemFormField;
    EditNote: TEdit;
    NewRow2: TRhemCard;
    FieldCustomerSearch: TRhemFormField;
    EditCustomerSearch: TEdit;
    ButtonCustomerSearch: TRhemButton;
    FieldCustomer: TRhemFormField;
    ComboCustomer: TComboBox;
    FieldAddress: TRhemFormField;
    ComboAddress: TComboBox;
    CheckFinishOnPayment: TCheckBox;
    ButtonCreate: TRhemButton;
    ButtonCancelNew: TRhemButton;
    OrderBody: TRhemCard;
    ActionsScroll: TScrollBox;
    ItemsActions: TPanel;
    ActionsCard: TRhemCard;
    FieldStage: TRhemFormField;
    ComboStage: TComboBox;
    ButtonStage: TRhemButton;
    FieldDiscount: TRhemFormField;
    EditDiscount: TEdit;
    FieldDiscountReason: TRhemFormField;
    EditDiscountReason: TEdit;
    CheckServiceFee: TCheckBox;
    ButtonCloseOrder: TRhemButton;
    ButtonReopen: TRhemButton;
    FieldMethod: TRhemFormField;
    ComboMethod: TComboBox;
    FieldPayAmount: TRhemFormField;
    EditPayAmount: TEdit;
    ButtonPay: TRhemButton;
    ButtonCancelOrder: TRhemButton;
    SplitRow: TRhemCard;
    FieldParts: TRhemFormField;
    EditParts: TEdit;
    ButtonSplit: TRhemButton;
    ButtonItemsValue: TRhemButton;
    LabelSplit: TLabel;
    PrintRow: TRhemCard;
    ButtonPrintBill: TRhemButton;
    ButtonPrintReceipt: TRhemButton;
    MainCard: TRhemCard;
    InfoCard: TRhemCard;
    ItemsRow: TRhemCard;
    FieldProduct: TRhemFormField;
    ComboProduct: TComboBox;
    FieldQuantity: TRhemFormField;
    EditQuantity: TEdit;
    ButtonAddItem: TRhemButton;
    ButtonCancelItem: TRhemButton;
    ButtonSend: TRhemButton;
    OptionsCard: TRhemCard;
    OptionsHeader: TRhemCard;
    ButtonOptionLess: TRhemButton;
    ButtonOptionMore: TRhemButton;
    GridOptions: TRhemDataGrid;
    GridItems: TRhemDataGrid;
    FooterBar: TRhemCard;
    LabelMessage: TLabel;
    procedure ComboProductChange(Sender: TObject);
    procedure ButtonSplitClick(Sender: TObject);
    procedure ButtonItemsValueClick(Sender: TObject);
    procedure ButtonPrintBillClick(Sender: TObject);
    procedure ButtonPrintReceiptClick(Sender: TObject);
    procedure ButtonOptionMoreClick(Sender: TObject);
    procedure ButtonOptionLessClick(Sender: TObject);
    procedure GridOptionsRowActivate(Sender: TObject; ARow: TJSONObject);
    procedure ButtonNewClick(Sender: TObject);
    procedure ButtonRefreshClick(Sender: TObject);
    procedure TabsOrdersChange(Sender: TObject);
    procedure ComboChannelChange(Sender: TObject);
    procedure ButtonCustomerSearchClick(Sender: TObject);
    procedure ComboCustomerChange(Sender: TObject);
    procedure ButtonCreateClick(Sender: TObject);
    procedure ButtonCancelNewClick(Sender: TObject);
    procedure ButtonAddItemClick(Sender: TObject);
    procedure ButtonCancelItemClick(Sender: TObject);
    procedure ButtonSendClick(Sender: TObject);
    procedure ButtonStageClick(Sender: TObject);
    procedure ButtonCloseOrderClick(Sender: TObject);
    procedure ButtonReopenClick(Sender: TObject);
    procedure ButtonPayClick(Sender: TObject);
    procedure ButtonCancelOrderClick(Sender: TObject);
  private
    FSession: TDesktopSession;
    FRunner, FListRunner, FLookupRunner, FCustomerRunner: TApiRunner;
    // Listas "id=texto" dos combos (o índice do combo é o índice da lista).
    FTabIds, FTables, FZones, FMethods, FCustomers, FAddresses, FSalonMenu, FDeliveryMenu, FProducts,
      FStages: TStringList;
    FOptionProduct: string;
    FOptionsGeneration: Integer;
    FOptionsRunner: TApiRunner;
    // Fase 7: cálculo da divisão e impressão; itens que o próximo pagamento quita.
    FSplitRunner: TApiRunner;
    FPayItems: TJSONArray;
    FOnAccount: TStringList; // ids das formas de fiado
    FOrder: TJSONObject;
    FSelectId: string;
    function OrdersPath: string;
    function OrderPath(const ASuffix: string = ''): string;
    procedure ShowStatus(const AText: string);
    procedure ChangeOptionQuantity(const ARow: TJSONObject; const ADelta: Integer);
    procedure ResetOptionQuantities;
    procedure RequestSplit(const ABody: string; const AUseItems: Boolean);
    procedure RequestPrint(const AKind, ADone: string);
    procedure FillCombo(const ACombo: TComboBox; const AList: TStringList; const AEmpty: string = '');
    function SelectedId(const ACombo: TComboBox; const AList: TStringList): string;
    procedure LoadLookups;
    procedure FillMenu(const AData: TJSONObject; const AName: string; const AList: TStringList);
    procedure LoadOrders;
    procedure LoadOrder(const AId: string);
    procedure ShowOrder;
    procedure ShowNoOrder;
    procedure UpdateNewFields;
    // Envia uma ação do pedido atual; a resposta (pedido) atualiza a tela e as abas.
    procedure Act(const AMethod, APath, ABody: string; const AVersion: Integer; const ADone: string);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure ApplyTheme;
    procedure AttachSession(ASession: TDesktopSession);
    procedure SessionChanged;
  end;

implementation

{$R *.dfm}

uses
  System.NetEncoding, Vcl.Dialogs, RhemAliceFood.Desktop.Palette;

const
  Channels: array[0..3] of string = ('salon', 'counter', 'pickup', 'delivery');
  ChannelLabels: array[0..3] of string = ('Salão', 'Balcão', 'Retirada', 'Entrega');
  StageCodes: array[0..5] of string = ('started', 'preparing', 'ready', 'dispatched', 'delivered', 'picked_up');
  StageLabels: array[0..5] of string = ('Iniciado', 'Preparando', 'Pronto', 'Em rota', 'Entregue', 'Retirado');
  StatusCodes: array[0..3] of string = ('open', 'closing', 'paid', 'cancelled');
  StatusLabels: array[0..3] of string = ('Aberto', 'Em fechamento', 'Pago', 'Cancelado');
  ItemStatusCodes: array[0..2] of string = ('pending', 'sent', 'cancelled');
  ItemStatusLabels: array[0..2] of string = ('Pendente', 'Enviado', 'Cancelado');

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
var
  I: Integer;
begin
  inherited;
  FOptionsRunner := TApiRunner.Create(Self);
  FSplitRunner := TApiRunner.Create(Self);
  FRunner := TApiRunner.Create(Self);
  FListRunner := TApiRunner.Create(Self);
  FLookupRunner := TApiRunner.Create(Self);
  FCustomerRunner := TApiRunner.Create(Self);
  FTabIds := TStringList.Create;
  FTables := TStringList.Create;
  FZones := TStringList.Create;
  FMethods := TStringList.Create;
  FCustomers := TStringList.Create;
  FAddresses := TStringList.Create;
  FSalonMenu := TStringList.Create;
  FDeliveryMenu := TStringList.Create;
  FProducts := TStringList.Create;
  FStages := TStringList.Create;
  FOnAccount := TStringList.Create;
  ComboChannel.Items.Clear;
  for I := 0 to High(ChannelLabels) do
    ComboChannel.Items.Add(ChannelLabels[I]);
  ComboChannel.ItemIndex := 0;
  UpdateNewFields;
  NewCard.Visible := False;
  ShowNoOrder;
end;

destructor TOrdersFrame.Destroy;
begin
  FPayItems.Free;
  FOrder.Free;
  FTabIds.Free; FTables.Free; FZones.Free; FMethods.Free; FCustomers.Free; FAddresses.Free;
  FSalonMenu.Free; FDeliveryMenu.Free; FProducts.Free; FStages.Free; FOnAccount.Free;
  inherited;
end;

procedure TOrdersFrame.ApplyTheme;
var Palette: TUiPalette;
begin
  Palette := TUiPalette.Current;
  ItemsActions.Color := Palette.Background;
  ActionsScroll.Color := Palette.Background;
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

procedure TOrdersFrame.FillCombo(const ACombo: TComboBox; const AList: TStringList; const AEmpty: string);
var
  I: Integer;
begin
  ACombo.Items.BeginUpdate;
  try
    ACombo.Items.Clear;
    if AEmpty <> '' then
      ACombo.Items.Add(AEmpty);
    for I := 0 to AList.Count - 1 do
      ACombo.Items.Add(AList.ValueFromIndex[I]);
  finally
    ACombo.Items.EndUpdate;
  end;
  if ACombo.Items.Count > 0 then
    ACombo.ItemIndex := 0;
end;

function TOrdersFrame.SelectedId(const ACombo: TComboBox; const AList: TStringList): string;
var
  Index: Integer;
begin
  // Combos com a linha vazia ("—") deslocam o índice em 1.
  Index := ACombo.ItemIndex - (ACombo.Items.Count - AList.Count);
  if (Index < 0) or (Index >= AList.Count) then
    Exit('');
  Result := AList.Names[Index];
end;

{ ---------- carga ---------- }

procedure TOrdersFrame.SessionChanged;
begin
  FOptionProduct := '';
  Inc(FOptionsGeneration);
  OptionsCard.Visible := False;
  GridOptions.ClearRows;
  FreeAndNil(FOrder);
  FTabIds.Clear;
  TabsOrders.Tabs.Clear;
  NewCard.Visible := False;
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
      FMethods.Clear;
      FOnAccount.Clear;
      for Item in ArrayOf(Data, 'methods') do
      begin
        Row := Item as TJSONObject;
        FMethods.AddPair(JsonText(Row, 'id'), JsonText(Row, 'description'));
        if JsonBool(Row, 'on_account') then
          FOnAccount.Add(JsonText(Row, 'id'));
      end;
      FillMenu(Data, 'salon', FSalonMenu);
      FillMenu(Data, 'delivery', FDeliveryMenu);
      FillCombo(ComboTable, FTables);
      FillCombo(ComboZone, FZones);
      FillCombo(ComboMethod, FMethods);
      if FOrder <> nil then
        ShowOrder;
    end);
end;

procedure TOrdersFrame.FillMenu(const AData: TJSONObject; const AName: string; const AList: TStringList);
var
  Entry: TJSONValue;
  Line: TJSONObject;
begin
  // Só produtos com preço vigente no canal.
  AList.Clear;
  for Entry in (AData.GetValue(AName) as TJSONObject).GetValue('items') as TJSONArray do
  begin
    Line := Entry as TJSONObject;
    if Line.GetValue('amount_cents') is TJSONNumber then
      AList.AddPair(JsonText(Line, 'product_id'), JsonText(Line, 'code') + ' - ' +
        JsonText(Line, 'description') + '  (' + FormatCents(JsonInt(Line, 'amount_cents')) + ')');
  end;
end;

procedure TOrdersFrame.LoadOrders;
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
      Status, Channel, Caption, Keep: string;
      Index: Integer;
    begin
      if AError <> '' then
      begin
        ShowStatus(AError);
        Exit;
      end;
      Keep := FSelectId;
      if (Keep = '') and (FOrder <> nil) then
        Keep := JsonText(FOrder, 'id');
      FTabIds.Clear;
      TabsOrders.Tabs.BeginUpdate;
      try
        TabsOrders.Tabs.Clear;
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
          FTabIds.Add(JsonText(Row, 'id'));
          TabsOrders.Tabs.Add(Caption);
        end;
      finally
        TabsOrders.Tabs.EndUpdate;
      end;
      FSelectId := '';
      Index := FTabIds.IndexOf(Keep);
      if (Index < 0) and (FTabIds.Count > 0) and (FOrder = nil) then
        Index := 0;
      if Index >= 0 then
      begin
        TabsOrders.TabIndex := Index;
        if (FOrder = nil) or (JsonText(FOrder, 'id') <> FTabIds[Index]) then
          LoadOrder(FTabIds[Index]);
      end;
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
  I: Integer;
  Open, Staged: Boolean;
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
  Staged := Stage <> '';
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
  if Staged then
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
      Rows.AddElement(Row);
    end;
    GridItems.SetRows(Rows);
  finally
    Rows.Free;
  end;
  // Produtos do cardápio do canal (retirada e entrega usam o do delivery).
  if (Channel = 'pickup') or (Channel = 'delivery') then
    FProducts.Assign(FDeliveryMenu)
  else
    FProducts.Assign(FSalonMenu);
  FillCombo(ComboProduct, FProducts);
  ComboProductChange(nil);
  // Etapas seguintes do canal.
  FStages.Clear;
  if Staged then
    for I := 1 to High(StageCodes) do
      if ((Channel = 'delivery') and (StageCodes[I] <> 'picked_up')) or
        ((Channel = 'pickup') and (StageCodes[I] <> 'dispatched') and (StageCodes[I] <> 'delivered')) then
        FStages.AddPair(StageCodes[I], StageLabels[I]);
  FillCombo(ComboStage, FStages);
  FieldStage.Visible := Staged;
  ButtonStage.Visible := Staged;
  // Ações conforme a situação.
  ItemsRow.Visible := Open;
  ButtonCloseOrder.Enabled := Open;
  ButtonReopen.Enabled := Status = 'closing';
  CheckServiceFee.Visible := Channel = 'salon';
  ButtonPay.Enabled := Status = 'closing';
  ButtonCancelOrder.Enabled := Open or (Status = 'closing');
  if Status = 'closing' then
    EditPayAmount.Text := FormatCents(JsonInt(FOrder, 'balance_cents'))
  else
    EditPayAmount.Clear;
  // Fase 7: divisão, pagamento por item e impressão.
  FreeAndNil(FPayItems);
  LabelSplit.Caption := '';
  ButtonSplit.Enabled := Open or (Status = 'closing');
  ButtonItemsValue.Enabled := Status = 'closing';
  ButtonPrintBill.Enabled := Status <> 'cancelled';
  ButtonPrintReceipt.Enabled := (FOrder.GetValue('payments') is TJSONArray) and
    (TJSONArray(FOrder.GetValue('payments')).Count > 0);
end;

procedure TOrdersFrame.RequestSplit(const ABody: string; const AUseItems: Boolean);
var
  Token, Path: string;
  Client: TApiClient;
begin
  if (FOrder = nil) or FSplitRunner.Busy then Exit;
  Token := FSession.Token;
  Client := FSession.Client;
  Path := OrderPath('/split');
  FSplitRunner.Run(
    function: TJSONValue begin Result := Client.PostAction(Token, Path, ABody, 0); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var
      Data: TJSONObject;
      Value: TJSONValue;
      Text: string;
    begin
      if AError <> '' then begin ShowStatus(AError); Exit; end;
      Data := AResult as TJSONObject;
      if AUseItems then
      begin
        FreeAndNil(FPayItems);
        FPayItems := TJSONArray.Create;
        for Value in Data.GetValue('items') as TJSONArray do
          FPayItems.AddElement(TJSONObject.Create
            .AddPair('item_id', JsonText(Value as TJSONObject, 'item_id'))
            .AddPair('quantity', TJSONNumber.Create(JsonInt(Value as TJSONObject, 'quantity'))));
        EditPayAmount.Text := FormatCents(JsonInt(Data, 'suggested_cents'));
        LabelSplit.Caption := Format('Itens marcados: %s (com taxas e desconto proporcionais). ' +
          'O próximo pagamento quita esses itens.', [FormatCents(JsonInt(Data, 'suggested_cents'))]);
      end
      else
      begin
        Text := '';
        for Value in Data.GetValue('balance_parts') as TJSONArray do
        begin
          if Text <> '' then Text := Text + ' + ';
          Text := Text + FormatCents((Value as TJSONNumber).AsInt64);
        end;
        LabelSplit.Caption := 'Falta pagar em partes: ' + Text;
        if (Data.GetValue('balance_parts') as TJSONArray).Count > 0 then
          EditPayAmount.Text := FormatCents(((Data.GetValue('balance_parts') as TJSONArray).Items[0] as TJSONNumber).AsInt64);
      end;
    end);
end;

procedure TOrdersFrame.ButtonSplitClick(Sender: TObject);
var Parts: Integer;
begin
  if not TryStrToInt(Trim(EditParts.Text), Parts) or (Parts < 1) or (Parts > 99) then
  begin
    FieldParts.ErrorText := 'De 1 a 99.';
    Exit;
  end;
  FieldParts.ErrorText := '';
  RequestSplit(Format('{"parts":%d}', [Parts]), False);
end;

procedure TOrdersFrame.ButtonItemsValueClick(Sender: TObject);
var
  Row: TJSONObject;
  Items: TJSONArray;
  Body: TJSONObject;
  Remaining: Integer;
begin
  Body := TJSONObject.Create;
  try
    Items := TJSONArray.Create;
    Body.AddPair('items', Items);
    // Itens principais marcados, na quantidade que ainda falta quitar.
    for Row in GridItems.SelectedRows do
    begin
      Remaining := JsonInt(Row, 'quantity') - JsonInt(Row, 'paid_quantity');
      if (JsonText(Row, 'kind') = 'product') and (JsonText(Row, 'status') <> 'cancelled') and (Remaining > 0) then
        Items.AddElement(TJSONObject.Create.AddPair('item_id', JsonText(Row, 'id'))
          .AddPair('quantity', TJSONNumber.Create(Remaining)));
    end;
    if Items.Count = 0 then
    begin
      ShowStatus('Marque na lista os itens (ainda não pagos) que este pagamento quita.');
      Exit;
    end;
    RequestSplit(Body.ToJSON, True);
  finally
    Body.Free;
  end;
end;

procedure TOrdersFrame.RequestPrint(const AKind, ADone: string);
var
  Token, Path, Body: string;
  Client: TApiClient;
begin
  if (FOrder = nil) or FSplitRunner.Busy then Exit;
  Token := FSession.Token;
  Client := FSession.Client;
  Path := OrderPath('/print');
  Body := Format('{"kind":"%s"}', [AKind]);
  FSplitRunner.Run(
    function: TJSONValue begin Result := Client.Post(Token, Path, Body); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then ShowStatus(AError) else ShowStatus(ADone);
    end);
end;

procedure TOrdersFrame.ButtonPrintBillClick(Sender: TObject);
begin
  RequestPrint('bill', 'Pré-conta na fila de impressão (tela Impressão).');
end;

procedure TOrdersFrame.ButtonPrintReceiptClick(Sender: TObject);
begin
  RequestPrint('receipt', 'Comprovante na fila de impressão (tela Impressão).');
end;

procedure TOrdersFrame.TabsOrdersChange(Sender: TObject);
begin
  if (TabsOrders.TabIndex >= 0) and (TabsOrders.TabIndex < FTabIds.Count) then
  begin
    NewCard.Visible := False;
    LoadOrder(FTabIds[TabsOrders.TabIndex]);
  end;
end;

procedure TOrdersFrame.ButtonRefreshClick(Sender: TObject);
begin
  SessionChanged;
end;

{ ---------- novo pedido ---------- }

procedure TOrdersFrame.UpdateNewFields;
var
  Channel: string;
begin
  if ComboChannel.ItemIndex < 0 then
    Exit;
  Channel := Channels[ComboChannel.ItemIndex];
  FieldTable.Visible := Channel = 'salon';
  FieldZone.Visible := Channel = 'delivery';
  FieldAddress.Visible := Channel = 'delivery';
  CheckFinishOnPayment.Visible := (Channel = 'pickup') or (Channel = 'delivery');
end;

procedure TOrdersFrame.ComboChannelChange(Sender: TObject);
begin
  UpdateNewFields;
end;

procedure TOrdersFrame.ButtonNewClick(Sender: TObject);
begin
  if (FSession = nil) or (FSession.EstablishmentId = '') then
    Exit;
  NewCard.Visible := True;
  EditNote.Clear;
  EditCustomerSearch.Clear;
  FCustomers.Clear;
  FAddresses.Clear;
  FillCombo(ComboCustomer, FCustomers, '(sem cliente)');
  FillCombo(ComboAddress, FAddresses);
  CheckFinishOnPayment.Checked := False;
  UpdateNewFields;
  EditCustomerSearch.SetFocus;
end;

procedure TOrdersFrame.ButtonCancelNewClick(Sender: TObject);
begin
  NewCard.Visible := False;
end;

procedure TOrdersFrame.ButtonCustomerSearchClick(Sender: TObject);
var
  Token, Path: string;
  Client: TApiClient;
begin
  if FSession = nil then
    Exit;
  Token := FSession.Token;
  Client := FSession.Client;
  Path := '/v1/companies/' + FSession.CompanyId + '/customers?page_size=50&active=true&q=' +
    TNetEncoding.URL.Encode(Trim(EditCustomerSearch.Text));
  FCustomerRunner.Run(
    function: TJSONValue begin Result := Client.Get(Token, Path); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var
      Item: TJSONValue;
      Row: TJSONObject;
    begin
      if AError <> '' then
      begin
        ShowStatus(AError);
        Exit;
      end;
      FCustomers.Clear;
      for Item in ArrayOf(AResult as TJSONObject, 'data') do
      begin
        Row := Item as TJSONObject;
        FCustomers.AddPair(JsonText(Row, 'id'), JsonText(Row, 'name') + '  ' + JsonText(Row, 'phone'));
      end;
      FillCombo(ComboCustomer, FCustomers, '(sem cliente)');
      if FCustomers.Count > 0 then
        ComboCustomer.ItemIndex := 1;
      ComboCustomerChange(nil);
      ShowStatus(Format('%d cliente(s) encontrado(s).', [FCustomers.Count]));
    end);
end;

procedure TOrdersFrame.ComboCustomerChange(Sender: TObject);
var
  Token, Path, Customer: string;
  Client: TApiClient;
begin
  FAddresses.Clear;
  FillCombo(ComboAddress, FAddresses);
  Customer := SelectedId(ComboCustomer, FCustomers);
  if Customer = '' then
    Exit;
  Token := FSession.Token;
  Client := FSession.Client;
  Path := '/v1/companies/' + FSession.CompanyId + '/customer-addresses?page_size=50&active=true&customer_id=' + Customer;
  FCustomerRunner.Run(
    function: TJSONValue begin Result := Client.Get(Token, Path); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var
      Item: TJSONValue;
      Row: TJSONObject;
    begin
      if AError <> '' then
      begin
        ShowStatus(AError);
        Exit;
      end;
      FAddresses.Clear;
      for Item in ArrayOf(AResult as TJSONObject, 'data') do
      begin
        Row := Item as TJSONObject;
        FAddresses.AddPair(JsonText(Row, 'id'), JsonText(Row, 'street') + ', ' + JsonText(Row, 'number') + ' - ' +
          JsonText(Row, 'district'));
      end;
      FillCombo(ComboAddress, FAddresses);
    end);
end;

procedure TOrdersFrame.ButtonCreateClick(Sender: TObject);
var
  Body: TJSONObject;
  Channel, Id: string;
begin
  if ComboChannel.ItemIndex < 0 then
    Exit;
  Channel := Channels[ComboChannel.ItemIndex];
  Body := TJSONObject.Create;
  try
    Body.AddPair('channel', Channel);
    if Channel = 'salon' then
      Body.AddPair('table_id', SelectedId(ComboTable, FTables));
    Id := SelectedId(ComboCustomer, FCustomers);
    if Id <> '' then
      Body.AddPair('customer_id', Id);
    if Channel = 'delivery' then
    begin
      Id := SelectedId(ComboAddress, FAddresses);
      if Id <> '' then
        Body.AddPair('address_id', Id);
      Id := SelectedId(ComboZone, FZones);
      if Id <> '' then
        Body.AddPair('delivery_zone_id', Id);
    end;
    if Trim(EditNote.Text) <> '' then
      Body.AddPair('note', Trim(EditNote.Text));
    if CheckFinishOnPayment.Visible and CheckFinishOnPayment.Checked then
      Body.AddPair('finish_on_payment', TJSONBool.Create(True));
    Act('POST', OrdersPath, Body.ToJSON, -1, 'Pedido aberto.');
  finally
    Body.Free;
  end;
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
      NewCard.Visible := False;
      FSelectId := JsonText(FOrder, 'id');
      ShowOrder;
      LoadOrders;
      ShowStatus(ADone);
    end);
end;

procedure TOrdersFrame.ChangeOptionQuantity(const ARow: TJSONObject; const ADelta: Integer);
var Quantity, Limit: Integer;
begin
  if ARow = nil then
  begin
    ShowStatus('Selecione uma escolha na lista.');
    Exit;
  end;
  Quantity := JsonInt(ARow, 'quantity') + ADelta;
  Limit := JsonInt(ARow, 'max_quantity');
  if Quantity < 0 then Quantity := 0;
  if (Limit > 0) and (Quantity > Limit) then
  begin
    Quantity := Limit;
    ShowStatus(Format('No máximo %d unidade(s) nesta pergunta.', [Limit]));
  end;
  ARow.RemovePair('quantity').Free;
  ARow.AddPair('quantity', TJSONNumber.Create(Quantity));
  GridOptions.Rebuild;
end;

procedure TOrdersFrame.ButtonOptionMoreClick(Sender: TObject);
begin
  ChangeOptionQuantity(GridOptions.FocusedRow, 1);
end;

procedure TOrdersFrame.ButtonOptionLessClick(Sender: TObject);
begin
  ChangeOptionQuantity(GridOptions.FocusedRow, -1);
end;

procedure TOrdersFrame.GridOptionsRowActivate(Sender: TObject; ARow: TJSONObject);
begin
  ChangeOptionQuantity(ARow, 1);
end;

procedure TOrdersFrame.ResetOptionQuantities;
var Row: TJSONObject;
begin
  for Row in GridOptions.Model.Rows do
  begin
    Row.RemovePair('quantity').Free;
    Row.AddPair('quantity', TJSONNumber.Create(0));
  end;
  GridOptions.Rebuild;
end;

procedure TOrdersFrame.ComboProductChange(Sender: TObject);
var
  Product, Token, Path: string;
  Client: TApiClient;
  Generation: Integer;
begin
  Inc(FOptionsGeneration);
  Generation := FOptionsGeneration;
  FOptionProduct := '';
  GridOptions.ClearRows;
  OptionsCard.Visible := False;
  ButtonAddItem.Enabled := False;
  Product := SelectedId(ComboProduct, FProducts);
  if (Product = '') or (FSession = nil) or (FOrder = nil) then Exit;
  Token := FSession.Token;
  Client := FSession.Client;
  Path := '/v1/establishments/' + FSession.EstablishmentId + '/order-options/' + Product;
  FOptionsRunner.Run(
    function: TJSONValue begin Result := Client.Get(Token, Path); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var
      GroupValue, OptionValue: TJSONValue;
      Group, Option, Row: TJSONObject;
      Rows: TJSONArray;
    begin
      if FOrder = nil then Exit;
      if Generation <> FOptionsGeneration then
      begin
        ComboProductChange(nil);
        Exit;
      end;
      if AError <> '' then begin ShowStatus(AError); Exit; end;
      Rows := TJSONArray.Create;
      try
        for GroupValue in ArrayOf(AResult as TJSONObject, 'data') do
        begin
          Group := GroupValue as TJSONObject;
          for OptionValue in Group.GetValue('options') as TJSONArray do
          begin
            Option := OptionValue as TJSONObject;
            Row := TJSONObject.Create;
            Rows.AddElement(Row);
            Row.AddPair('id', JsonText(Option, 'id'));
            Row.AddPair('question', JsonText(Group, 'question'));
            Row.AddPair('limits', Format('%d a %d resposta(s); %d a %d un.', [
              JsonInt(Group, 'min_answers'), JsonInt(Group, 'max_answers'),
              JsonInt(Group, 'min_quantity'), JsonInt(Group, 'max_quantity')]));
            Row.AddPair('description', JsonText(Option, 'description'));
            if JsonText(Group, 'pricing') = 'average' then
              Row.AddPair('price_label', 'Média dos sabores')
            else if JsonInt(Option, 'additional_cents') = 0 then
              Row.AddPair('price_label', 'Incluso')
            else
              Row.AddPair('price_label', '+ ' + FormatCents(JsonInt(Option, 'additional_cents')));
            Row.AddPair('max_quantity', TJSONNumber.Create(JsonInt(Group, 'max_quantity')));
            Row.AddPair('quantity', TJSONNumber.Create(0));
          end;
        end;
        GridOptions.SetRows(Rows);
        OptionsCard.Visible := Rows.Count > 0;
      finally
        Rows.Free;
      end;
      FOptionProduct := Product;
      ButtonAddItem.Enabled := JsonText(FOrder, 'status') = 'open';
    end);
end;

procedure TOrdersFrame.ButtonAddItemClick(Sender: TObject);
var
  Quantity, Chosen: Integer;
  Body, Option, Row: TJSONObject;
  Options: TJSONArray;
begin
  if FOrder = nil then
    Exit;
  if SelectedId(ComboProduct, FProducts) = '' then
  begin
    ShowStatus('Escolha o produto.');
    Exit;
  end;
  if not TryStrToInt(Trim(EditQuantity.Text), Quantity) or (Quantity < 1) then
  begin
    ShowStatus('Quantidade inválida.');
    Exit;
  end;
  if FOptionProduct <> SelectedId(ComboProduct, FProducts) then Exit;
  Body := TJSONObject.Create;
  try
    Options := TJSONArray.Create;
    Body.AddPair('options', Options);
    for Row in GridOptions.Model.Rows do
    begin
      Chosen := JsonInt(Row, 'quantity');
      if Chosen <= 0 then Continue;
      Option := TJSONObject.Create;
      Options.AddElement(Option);
      Option.AddPair('option_id', JsonText(Row, 'id'));
      Option.AddPair('quantity', TJSONNumber.Create(Chosen));
    end;
    Body.AddPair('product_id', SelectedId(ComboProduct, FProducts));
    Body.AddPair('quantity', TJSONNumber.Create(Quantity));
    Act('POST', OrderPath('/items'), Body.ToJSON, -1, 'Item lançado.');
  finally
    Body.Free;
  end;
  EditQuantity.Text := '1';
  ResetOptionQuantities;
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
    if not InputQuery('Cancelar item', 'Motivo (item já enviado à produção):', Reason) then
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
var
  Stage: string;
begin
  Stage := SelectedId(ComboStage, FStages);
  if (FOrder <> nil) and (Stage <> '') then
    Act('POST', OrderPath('/stage'), '{"stage":"' + Stage + '"}', 0, 'Etapa atualizada.');
end;

procedure TOrdersFrame.ButtonCloseOrderClick(Sender: TObject);
var
  Body: TJSONObject;
  Discount: Int64;
begin
  if FOrder = nil then
    Exit;
  Discount := 0;
  if (Trim(EditDiscount.Text) <> '') and not ParseCents(Trim(EditDiscount.Text), Discount) then
  begin
    ShowStatus('Desconto inválido.');
    Exit;
  end;
  Body := TJSONObject.Create;
  try
    if CheckServiceFee.Visible then
      Body.AddPair('service_fee', TJSONBool.Create(CheckServiceFee.Checked));
    if Discount > 0 then
    begin
      Body.AddPair('discount_cents', TJSONNumber.Create(Discount));
      Body.AddPair('discount_reason', Trim(EditDiscountReason.Text));
    end;
    Act('POST', OrderPath('/close'), Body.ToJSON, JsonInt(FOrder, 'version'), 'Pedido fechado: receba o pagamento.');
  finally
    Body.Free;
  end;
  EditDiscount.Clear;
  EditDiscountReason.Clear;
end;

procedure TOrdersFrame.ButtonReopenClick(Sender: TObject);
begin
  if FOrder <> nil then
    Act('POST', OrderPath('/reopen'), '{}', JsonInt(FOrder, 'version'), 'Pedido reaberto.');
end;

procedure TOrdersFrame.ButtonPayClick(Sender: TObject);
var
  Body: TJSONObject;
  Amount: Int64;
  Method: string;
begin
  if FOrder = nil then
    Exit;
  Method := SelectedId(ComboMethod, FMethods);
  if Method = '' then
  begin
    ShowStatus('Escolha a forma de pagamento.');
    Exit;
  end;
  if not ParseCents(Trim(EditPayAmount.Text), Amount) or (Amount <= 0) then
  begin
    ShowStatus('Valor do pagamento inválido.');
    Exit;
  end;
  Body := TJSONObject.Create;
  try
    Body.AddPair('payment_method_id', Method);
    Body.AddPair('amount_cents', TJSONNumber.Create(Amount));
    // Fiado vai para a conta do cliente do pedido.
    if (FOnAccount.IndexOf(Method) >= 0) and (JsonText(FOrder, 'customer_id') <> '') then
      Body.AddPair('customer_id', JsonText(FOrder, 'customer_id'));
    // Fase 7: quita os itens marcados em "Valor dos itens marcados".
    if FPayItems <> nil then
      Body.AddPair('items', FPayItems.Clone as TJSONArray);
    Body.AddPair('idempotency_key', LowerCase(TGUID.NewGuid.ToString.Substring(1, 36)));
    Act('POST', OrderPath('/payments'), Body.ToJSON, 0, 'Pagamento registrado.');
  finally
    Body.Free;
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
  if not InputQuery('Cancelar pedido', 'Motivo do cancelamento:', Reason) then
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
