unit RhemAliceFood.Desktop.Catalog.MenusFrame;

// Tela "Cardápios e preços" do estabelecimento selecionado: cardápios por canal, itens,
// preços com vigência e prévia do cardápio resolvido pela API. Layout no .dfm.
// Datas são digitadas no horário local e enviadas em UTC. Valores em centavos inteiros.

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.Generics.Collections, Vcl.Forms, Vcl.Controls,
  Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Menus, Vcl.WinXPanels,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Core.Crud,
  RhemAliceFood.UI.Theme, RhemAliceFood.UI.Controls, RhemAliceFood.UI.DataGrid;

type
  TMenusFrame = class(TFrame, IDesktopPage)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    ButtonHeaderNew: TRhemButton;
    MetricsRow: TRhemCard;
    MetricMenus: TRhemCard;
    MetricItems: TRhemCard;
    MetricPrices: TRhemCard;
    MetricUnpriced: TRhemCard;
    TabsMain: TRhemTabBar;
    CardPanelMain: TCardPanel;
    FooterBar: TRhemCard;
    LabelMessage: TLabel;
    // Cardápios
    CardMenus: TCard;
    MenusBody: TRhemCard;
    MenuEditor: TRhemCard;
    FieldMenuName: TRhemFormField;
    EditMenuName: TEdit;
    FieldMenuChannel: TRhemFormField;
    ComboMenuChannel: TComboBox;
    CheckMenuActive: TCheckBox;
    MenuEditorActions: TRhemCard;
    ButtonMenuSave: TRhemButton;
    ButtonMenuCancel: TRhemButton;
    MenuList: TRhemCard;
    MenuToolbar: TRhemCard;
    SearchMenu: TRhemSearchBox;
    StatusMenu: TRhemTabBar;
    ButtonMenuRefresh: TRhemButton;
    ButtonMenuExport: TRhemButton;
    ButtonMenuColumns: TRhemButton;
    ButtonMenuFilter: TRhemButton;
    PagerMenu: TRhemPagination;
    GridMenu: TRhemDataGrid;
    // Itens
    CardItems: TCard;
    ItemsBody: TRhemCard;
    ItemEditor: TRhemCard;
    FieldItemMenu: TRhemFormField;
    ComboItemMenu: TComboBox;
    FieldItemProduct: TRhemFormField;
    ComboItemProduct: TComboBox;
    FieldItemPosition: TRhemFormField;
    EditItemPosition: TEdit;
    CheckItemAvailable: TCheckBox;
    CheckItemActive: TCheckBox;
    ItemEditorActions: TRhemCard;
    ButtonItemSave: TRhemButton;
    ButtonItemCancel: TRhemButton;
    ItemList: TRhemCard;
    ItemToolbar: TRhemCard;
    SearchItem: TRhemSearchBox;
    StatusItem: TRhemTabBar;
    ButtonItemRefresh: TRhemButton;
    ButtonItemExport: TRhemButton;
    ButtonItemColumns: TRhemButton;
    ButtonItemFilter: TRhemButton;
    PagerItem: TRhemPagination;
    GridItem: TRhemDataGrid;
    // Preços
    CardPrices: TCard;
    PricesBody: TRhemCard;
    PriceEditor: TRhemCard;
    PriceRightColumn: TRhemCard;
    PriceFromRow: TRhemCard;
    FieldPriceFromDate: TRhemFormField;
    DateTimePriceFromDate: TDateTimePicker;
    FieldPriceFromTime: TRhemFormField;
    DateTimePriceFromTime: TDateTimePicker;
    CheckPriceHasEnd: TCheckBox;
    PriceUntilRow: TRhemCard;
    FieldPriceUntilDate: TRhemFormField;
    DateTimePriceUntilDate: TDateTimePicker;
    FieldPriceUntilTime: TRhemFormField;
    DateTimePriceUntilTime: TDateTimePicker;
    PriceLeftColumn: TRhemCard;
    FieldPriceProduct: TRhemFormField;
    ComboPriceProduct: TComboBox;
    PriceValueRow: TRhemCard;
    FieldPriceChannel: TRhemFormField;
    ComboPriceChannel: TComboBox;
    FieldPriceAmount: TRhemFormField;
    EditPriceAmount: TEdit;
    CheckPriceActive: TCheckBox;
    PriceEditorActions: TRhemCard;
    ButtonPriceSave: TRhemButton;
    ButtonPriceCancel: TRhemButton;
    PriceList: TRhemCard;
    PriceToolbar: TRhemCard;
    SearchPrice: TRhemSearchBox;
    StatusPrice: TRhemTabBar;
    ButtonPriceRefresh: TRhemButton;
    ButtonPriceExport: TRhemButton;
    ButtonPriceColumns: TRhemButton;
    ButtonPriceFilter: TRhemButton;
    PagerPrice: TRhemPagination;
    GridPrice: TRhemDataGrid;
    // Prévia
    CardPreview: TCard;
    PreviewBody: TRhemCard;
    PreviewList: TRhemCard;
    PreviewToolbar: TRhemCard;
    FieldPreviewChannel: TRhemFormField;
    ComboPreviewChannel: TComboBox;
    FieldPreviewDate: TRhemFormField;
    DateTimePreviewDate: TDateTimePicker;
    FieldPreviewTime: TRhemFormField;
    DateTimePreviewTime: TDateTimePicker;
    ButtonPreview: TRhemButton;
    SearchPreview: TRhemSearchBox;
    ButtonPreviewExport: TRhemButton;
    PagerPreview: TRhemPagination;
    GridPreview: TRhemDataGrid;
    // Ações por registro
    PopupMenuActions: TPopupMenu;
    MenuMenuEdit: TMenuItem;
    MenuMenuDeactivate: TMenuItem;
    MenuMenuActivate: TMenuItem;
    PopupItemActions: TPopupMenu;
    MenuItemEdit: TMenuItem;
    MenuItemDeactivate: TMenuItem;
    MenuItemActivate: TMenuItem;
    PopupPriceActions: TPopupMenu;
    MenuPriceEdit: TMenuItem;
    MenuPriceDeactivate: TMenuItem;
    MenuPriceActivate: TMenuItem;
    procedure ButtonHeaderNewClick(Sender: TObject);
    procedure ButtonSaveClick(Sender: TObject);
    procedure ButtonCancelClick(Sender: TObject);
    procedure ButtonRefreshClick(Sender: TObject);
    procedure ButtonExportClick(Sender: TObject);
    procedure ButtonColumnsClick(Sender: TObject);
    procedure ButtonFilterClick(Sender: TObject);
    procedure MenuEditClick(Sender: TObject);
    procedure MenuDeactivateClick(Sender: TObject);
    procedure MenuActivateClick(Sender: TObject);
    procedure GridRowActivate(Sender: TObject; ARow: TJSONObject);
    procedure GridLookupText(Sender: TObject; ARow: TJSONObject; AColumn: TRhemGridColumn; var AText: string);
    procedure GridPreviewText(Sender: TObject; ARow: TJSONObject; AColumn: TRhemGridColumn; var AText: string);
    procedure TabsMainChange(Sender: TObject);
    procedure CheckPriceHasEndClick(Sender: TObject);
    procedure ButtonPreviewClick(Sender: TObject);
    procedure ButtonPreviewExportClick(Sender: TObject);
    procedure EditorChanged(Sender: TObject);
  private
    FSession: TDesktopSession;
    FScreen: TCrudScreen;
    FLookups: TLookups;
    FLookupRunner, FPreviewRunner: TApiRunner;
    FMenus, FItems, FPrices: TGridCrudController;
    FNames: TDictionary<string, string>;
    function EstablishmentPath(const ARoute: string): string;
    procedure ShowStatus(AText: string);
    procedure BrowseChrome(const AEditing: Boolean);
    procedure LoadLookups;
    procedure ApplyMenuCounts;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure AttachSession(ASession: TDesktopSession);
    procedure SessionChanged;
    // Atalho do dashboard: abre a aba e inicia um novo registro.
    procedure StartNewMenu;
  end;

function ChannelCode(const AIndex: Integer): string;
function ChannelCaption(const ACode: string): string;
function LocalToUtcIso(const ADate, ATime: TDateTime): string;
function UtcIsoToLocalText(const AText: string): string;

implementation

{$R *.dfm}

uses
  System.DateUtils;

function ChannelCode(const AIndex: Integer): string;
begin
  if AIndex = 1 then Result := 'delivery' else Result := 'salon';
end;

function ChannelCaption(const ACode: string): string;
begin
  if ACode = 'delivery' then Result := 'Delivery' else Result := 'Salão';
end;

function LocalToUtcIso(const ADate, ATime: TDateTime): string;
var Local: TDateTime;
begin
  Local := DateOf(ADate) + TimeOf(RecodeMilliSecond(ATime, 0));
  Result := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"', TTimeZone.Local.ToUniversalTime(Local));
end;

function UtcIsoToLocalText(const AText: string): string;
var Value: TDateTime;
begin
  Result := '';
  if (AText <> '') and TryISO8601ToDate(AText, Value, False) then
    Result := FormatDateTime('dd/mm/yyyy hh:nn', Value);
end;

function UtcIsoToLocal(const AText: string): TDateTime;
begin
  if not TryISO8601ToDate(AText, Result, False) then Result := Now;
end;

function RequirePosition(const AEdit: TEdit): Integer;
begin
  if Trim(AEdit.Text) = '' then Exit(0);
  if not TryStrToInt(AEdit.Text, Result) or (Result < 0) or (Result > 9999) then
    raise EInputError.Create('A ordem deve ser um número entre 0 e 9999.');
end;

function NewController(AOwner: TComponent; AGrid: TRhemDataGrid; AEditor: TRhemCard; ASave, ACancel: TRhemButton;
  const ANewTitle, AEditTitle: string): TGridCrudController;
begin
  Result := TGridCrudController.Create(AOwner);
  Result.Grid := AGrid; Result.Editor := AEditor; Result.EditorCard := AEditor;
  Result.SaveButton := ASave; Result.CancelButton := ACancel;
  Result.NewTitle := ANewTitle; Result.EditTitle := AEditTitle;
end;

constructor TMenusFrame.Create(AOwner: TComponent);
begin
  inherited;
  FLookups := TLookups.Create(Self);
  FLookupRunner := TApiRunner.Create(Self);
  FPreviewRunner := TApiRunner.Create(Self);
  FNames := TDictionary<string, string>.Create;
  DateTimePreviewDate.Date := Date; DateTimePreviewTime.Time := Time;
  ComboPreviewChannel.ItemIndex := 0;
  FScreen := TCrudScreen.Create(Self);
  FScreen.Tabs := TabsMain; FScreen.HeaderNew := ButtonHeaderNew; FScreen.OnStatus := ShowStatus;

  // Aba 0: cardápios
  FMenus := NewController(Self, GridMenu, MenuEditor, ButtonMenuSave, ButtonMenuCancel, 'Novo cardápio', 'Dados do cardápio');
  FMenus.OnEditorState := function: string begin Result := CaptureEditorState([CheckMenuActive, ComboMenuChannel, EditMenuName]); end;
  FMenus.OnPath := function: string begin Result := EstablishmentPath('menus'); end;
  FMenus.OnClear := procedure
    begin
      EditMenuName.Clear; ComboMenuChannel.ItemIndex := 0; CheckMenuActive.Checked := True;
      FieldMenuName.ErrorText := '';
    end;
  FMenus.OnLoad := procedure(ARow: TJSONObject)
    begin
      EditMenuName.Text := JsonText(ARow, 'name');
      if JsonText(ARow, 'channel') = 'delivery' then ComboMenuChannel.ItemIndex := 1 else ComboMenuChannel.ItemIndex := 0;
      CheckMenuActive.Checked := JsonBool(ARow, 'active');
      FieldMenuName.ErrorText := '';
    end;
  FMenus.OnBuild := function: TJSONObject
    begin
      if Trim(EditMenuName.Text) = '' then
      begin
        FieldMenuName.ErrorText := 'Informe o nome do cardápio.';
        raise EInputError.Create('Informe o nome do cardápio.');
      end;
      FieldMenuName.ErrorText := '';
      Result := TJSONObject.Create
        .AddPair('name', Trim(EditMenuName.Text))
        .AddPair('channel', ChannelCode(ComboMenuChannel.ItemIndex))
        .AddPair('active', TJSONBool.Create(CheckMenuActive.Checked or FMenus.IsNew));
    end;
  FMenus.OnSaved := procedure begin LoadLookups; end;
  FMenus.OnRowsLoaded := procedure begin ApplyMenuCounts; end;
  FScreen.Add(0, FMenus, 'Novo cardápio', EditMenuName);

  // Aba 1: itens do cardápio
  FItems := NewController(Self, GridItem, ItemEditor, ButtonItemSave, ButtonItemCancel, 'Novo item', 'Item do cardápio');
  FItems.OnEditorState := function: string begin Result := (CaptureEditorState([CheckItemActive, CheckItemAvailable, EditItemPosition]) + #0 + FLookups.SelectedId(ComboItemMenu) + #0 + FLookups.SelectedId(ComboItemProduct)); end;
  FItems.OnPath := function: string begin Result := EstablishmentPath('menu-items'); end;
  FItems.OnClear := procedure
    begin
      ComboItemMenu.ItemIndex := -1; ComboItemProduct.ItemIndex := -1; EditItemPosition.Text := '0';
      CheckItemAvailable.Checked := True; CheckItemActive.Checked := True;
      FieldItemMenu.ErrorText := ''; FieldItemProduct.ErrorText := '';
    end;
  FItems.OnLoad := procedure(ARow: TJSONObject)
    begin
      FLookups.Select(ComboItemMenu, JsonText(ARow, 'menu_id'));
      FLookups.Select(ComboItemProduct, JsonText(ARow, 'product_id'));
      EditItemPosition.Text := JsonText(ARow, 'position');
      CheckItemAvailable.Checked := JsonBool(ARow, 'available');
      CheckItemActive.Checked := JsonBool(ARow, 'active');
      FieldItemMenu.ErrorText := ''; FieldItemProduct.ErrorText := '';
    end;
  FItems.OnBuild := function: TJSONObject
    begin
      FieldItemMenu.ErrorText := ''; FieldItemProduct.ErrorText := '';
      if FLookups.SelectedId(ComboItemMenu) = '' then FieldItemMenu.ErrorText := 'Selecione o cardápio.';
      if FLookups.SelectedId(ComboItemProduct) = '' then FieldItemProduct.ErrorText := 'Selecione o produto.';
      if (FieldItemMenu.ErrorText <> '') or (FieldItemProduct.ErrorText <> '') then
        raise EInputError.Create('Selecione o cardápio e o produto.');
      Result := TJSONObject.Create
        .AddPair('menu_id', FLookups.SelectedId(ComboItemMenu))
        .AddPair('product_id', FLookups.SelectedId(ComboItemProduct))
        .AddPair('position', TJSONNumber.Create(RequirePosition(EditItemPosition)))
        .AddPair('available', TJSONBool.Create(CheckItemAvailable.Checked))
        .AddPair('active', TJSONBool.Create(CheckItemActive.Checked or FItems.IsNew));
    end;
  FItems.OnSaved := procedure begin LoadLookups; end;
  FScreen.Add(1, FItems, 'Novo item', ComboItemMenu);

  // Aba 2: preços com vigência (editor em duas colunas, visível durante a edição)
  FPrices := NewController(Self, GridPrice, PriceEditor, ButtonPriceSave, ButtonPriceCancel, 'Novo preço', 'Preço com vigência');
  FPrices.OnEditorState := function: string
    var Cents: Int64; Amount: string;
    begin
      if ParseCents(EditPriceAmount.Text, Cents) then Amount := IntToStr(Cents)
      else Amount := Trim(EditPriceAmount.Text);
      Result := (CaptureEditorState([CheckPriceActive, CheckPriceHasEnd, ComboPriceChannel, DateTimePriceFromDate, DateTimePriceFromTime]) + #0 + FLookups.SelectedId(ComboPriceProduct)) + #0 + Amount;
      if CheckPriceHasEnd.Checked then
        Result := Result + CaptureEditorState([DateTimePriceUntilDate, DateTimePriceUntilTime]);
    end;
  FPrices.EditorAutoHide := True;
  FPrices.OnPath := function: string begin Result := EstablishmentPath('prices'); end;
  FPrices.OnClear := procedure
    begin
      ComboPriceProduct.ItemIndex := -1; ComboPriceChannel.ItemIndex := 0;
      DateTimePriceFromDate.Date := Date; DateTimePriceFromTime.Time := EncodeTime(0, 0, 0, 0);
      CheckPriceHasEnd.Checked := False; CheckPriceHasEndClick(nil);
      EditPriceAmount.Clear; CheckPriceActive.Checked := True;
      FieldPriceProduct.ErrorText := ''; FieldPriceAmount.ErrorText := '';
    end;
  FPrices.OnLoad := procedure(ARow: TJSONObject)
    var Value: TDateTime;
    begin
      FLookups.Select(ComboPriceProduct, JsonText(ARow, 'product_id'));
      if JsonText(ARow, 'channel') = 'delivery' then ComboPriceChannel.ItemIndex := 1 else ComboPriceChannel.ItemIndex := 0;
      Value := UtcIsoToLocal(JsonText(ARow, 'valid_from'));
      DateTimePriceFromDate.Date := DateOf(Value); DateTimePriceFromTime.Time := TimeOf(Value);
      CheckPriceHasEnd.Checked := JsonText(ARow, 'valid_until') <> '';
      if CheckPriceHasEnd.Checked then
      begin
        Value := UtcIsoToLocal(JsonText(ARow, 'valid_until'));
        DateTimePriceUntilDate.Date := DateOf(Value); DateTimePriceUntilTime.Time := TimeOf(Value);
      end;
      CheckPriceHasEndClick(nil);
      EditPriceAmount.Text := FormatCents(JsonInt(ARow, 'amount_cents'));
      CheckPriceActive.Checked := JsonBool(ARow, 'active');
      FieldPriceProduct.ErrorText := ''; FieldPriceAmount.ErrorText := '';
    end;
  FPrices.OnBuild := function: TJSONObject
    var Cents: Int64;
    begin
      FieldPriceProduct.ErrorText := ''; FieldPriceAmount.ErrorText := '';
      if FLookups.SelectedId(ComboPriceProduct) = '' then FieldPriceProduct.ErrorText := 'Selecione o produto.';
      if not ParseCents(EditPriceAmount.Text, Cents) then FieldPriceAmount.ErrorText := 'Use o formato 12,50.';
      if (FieldPriceProduct.ErrorText <> '') or (FieldPriceAmount.ErrorText <> '') then
        raise EInputError.Create('Revise produto e valor (formato 12,50, sem valores negativos).');
      Result := TJSONObject.Create
        .AddPair('product_id', FLookups.SelectedId(ComboPriceProduct))
        .AddPair('channel', ChannelCode(ComboPriceChannel.ItemIndex))
        .AddPair('valid_from', LocalToUtcIso(DateTimePriceFromDate.Date, DateTimePriceFromTime.Time))
        .AddPair('amount_cents', TJSONNumber.Create(Cents))
        .AddPair('active', TJSONBool.Create(CheckPriceActive.Checked or FPrices.IsNew));
      if CheckPriceHasEnd.Checked then
        Result.AddPair('valid_until', LocalToUtcIso(DateTimePriceUntilDate.Date, DateTimePriceUntilTime.Time))
      else Result.AddPair('valid_until', TJSONNull.Create);
    end;
  FPrices.OnSaved := procedure begin LoadLookups; end;
  FScreen.Add(2, FPrices, 'Novo preço', ComboPriceProduct);

  // Aba 3: prévia (consulta, não é cadastro)
  FMenus.OnEditingChanged := procedure(AEditing: Boolean) begin BrowseChrome(AEditing); end;
  FItems.OnEditingChanged := procedure(AEditing: Boolean) begin BrowseChrome(AEditing); end;
  FPrices.OnEditingChanged := procedure(AEditing: Boolean) begin BrowseChrome(AEditing); end;
  FScreen.AddView(3, procedure begin ButtonPreviewClick(nil); end);
end;

destructor TMenusFrame.Destroy;
begin
  FNames.Free;
  inherited;
end;

function TMenusFrame.EstablishmentPath(const ARoute: string): string;
begin
  Result := '';
  if (FSession <> nil) and (FSession.EstablishmentId <> '') then
    Result := '/v1/establishments/' + FSession.EstablishmentId + '/' + ARoute;
end;

procedure TMenusFrame.ShowStatus(AText: string);
begin
  LabelMessage.Caption := AText;
end;

procedure TMenusFrame.BrowseChrome(const AEditing: Boolean);
begin
  MetricsRow.Visible := not AEditing;
  TabsMain.Visible := not AEditing;
end;

procedure TMenusFrame.AttachSession(ASession: TDesktopSession);
begin
  FSession := ASession;
  FMenus.Session := ASession; FItems.Session := ASession; FPrices.Session := ASession;
end;

procedure TMenusFrame.SessionChanged;
begin
  GridPreview.ClearRows;
  LoadLookups;
end;

procedure TMenusFrame.LoadLookups;
var Token, Base, Products, At: string; Client: TApiClient;
begin
  Base := EstablishmentPath('');
  if (FSession = nil) or (FSession.Token = '') or (Base = '') then
  begin
    FScreen.ClearAll;
    if (FSession = nil) or (FSession.Token = '') then ShowStatus('Entre no sistema para consultar os cadastros.')
    else ShowStatus('Selecione o estabelecimento no cabeçalho.');
    Exit;
  end;
  Token := FSession.Token; Client := FSession.Client;
  Products := '/v1/companies/' + FSession.CompanyId + '/products?page_size=100&active=true';
  At := LocalToUtcIso(Date, Time);
  FLookupRunner.Run(
    function: TJSONValue
    var Data: TJSONObject;
    begin
      Data := TJSONObject.Create;
      try
        Data.AddPair('menus', Client.Get(Token, Base + 'menus?page_size=100'));
        Data.AddPair('products', Client.Get(Token, Products));
        Data.AddPair('items', Client.Get(Token, Base + 'menu-items?page_size=1'));
        Data.AddPair('prices', Client.Get(Token, Base + 'prices?page_size=1'));
        Data.AddPair('salon', Client.Get(Token, Base + 'menu-view?channel=salon&at=' + At));
        Data.AddPair('delivery', Client.Get(Token, Base + 'menu-view?channel=delivery&at=' + At));
      except
        Data.Free; raise;
      end;
      Result := Data;
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var Data: TJSONObject; Menus, Products: TJSONArray; Item: TJSONValue; Active, Unpriced: Integer; Key: string;
    begin
      if AError <> '' then begin ShowStatus(AError); Exit; end;
      Data := TJSONObject(AResult);
      Menus := (Data.GetValue('menus') as TJSONObject).GetValue('data') as TJSONArray;
      Products := (Data.GetValue('products') as TJSONObject).GetValue('data') as TJSONArray;
      FLookups.Fill(ComboItemMenu, Menus, ['name']);
      FLookups.Fill(ComboItemProduct, Products, ['code', 'description']);
      FLookups.Fill(ComboPriceProduct, Products, ['code', 'description']);
      FNames.Clear;
      for Item in Menus do FNames.AddOrSetValue(JsonText(Item as TJSONObject, 'id'), JsonText(Item as TJSONObject, 'name'));
      for Item in Products do
        FNames.AddOrSetValue(JsonText(Item as TJSONObject, 'id'),
          JsonText(Item as TJSONObject, 'description') + ' (' + JsonText(Item as TJSONObject, 'code') + ')');
      // Indicadores reais (API): nada é estimado nem inventado.
      Active := 0;
      for Item in Menus do if JsonBool(Item as TJSONObject, 'active') then Inc(Active);
      MetricMenus.Title := IntToStr(Active);
      MetricItems.Title := IntToStr(JsonInt((Data.GetValue('items') as TJSONObject).GetValue('meta') as TJSONObject, 'total'));
      MetricPrices.Title := IntToStr(JsonInt((Data.GetValue('prices') as TJSONObject).GetValue('meta') as TJSONObject, 'total'));
      Unpriced := 0;
      for Key in ['salon', 'delivery'] do
        for Item in (Data.GetValue(Key) as TJSONObject).GetValue('items') as TJSONArray do
          if not ((Item as TJSONObject).GetValue('amount_cents') is TJSONNumber) then Inc(Unpriced);
      MetricUnpriced.Title := IntToStr(Unpriced);
      FScreen.TabChanged;
    end);
end;

procedure TMenusFrame.ApplyMenuCounts;
var Token, Base: string; Client: TApiClient;
begin
  // Coluna calculada "Itens" (ordenável): consulta os itens do estabelecimento uma vez.
  if (FSession = nil) or (FSession.Token = '') then Exit;
  Token := FSession.Token; Client := FSession.Client; Base := EstablishmentPath('');
  FPreviewRunner.Run(
    function: TJSONValue begin Result := Client.Get(Token, Base + 'menu-items?page_size=100'); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var Counts: TDictionary<string, Integer>; Item: TJSONValue; Count: Integer; Row: TJSONObject;
    begin
      if AError <> '' then Exit;
      Counts := TDictionary<string, Integer>.Create;
      try
        for Item in TJSONObject(AResult).GetValue('data') as TJSONArray do
        begin
          if not Counts.TryGetValue(JsonText(Item as TJSONObject, 'menu_id'), Count) then Count := 0;
          Counts.AddOrSetValue(JsonText(Item as TJSONObject, 'menu_id'), Count + 1);
        end;
        for Row in GridMenu.Model.Rows do
        begin
          if not Counts.TryGetValue(JsonText(Row, 'id'), Count) then Count := 0;
          Row.RemovePair('item_count').Free;
          Row.AddPair('item_count', TJSONNumber.Create(Count));
        end;
      finally
        Counts.Free;
      end;
      GridMenu.Rebuild;
    end);
end;

procedure TMenusFrame.GridLookupText(Sender: TObject; ARow: TJSONObject; AColumn: TRhemGridColumn; var AText: string);
begin
  if (AColumn.FieldName = 'menu_id') or (AColumn.FieldName = 'product_id') then
  begin
    if not FNames.TryGetValue(JsonText(ARow, AColumn.FieldName), AText) then AText := '';
  end
  else if AColumn.FieldName = 'channel' then AText := ChannelCaption(JsonText(ARow, 'channel'))
  else if (AColumn.FieldName = 'valid_until') and (JsonText(ARow, 'valid_until') = '') then AText := 'sem término';
end;

procedure TMenusFrame.GridPreviewText(Sender: TObject; ARow: TJSONObject; AColumn: TRhemGridColumn; var AText: string);
begin
  // Itens sem preço vigente não recebem valor padrão: o texto deixa isso explícito.
  if (AColumn.FieldName = 'amount_cents') and not (ARow.GetValue('amount_cents') is TJSONNumber) then
    AText := 'sem preço vigente';
end;

procedure TMenusFrame.CheckPriceHasEndClick(Sender: TObject);
begin
  FieldPriceUntilDate.Enabled := CheckPriceHasEnd.Checked;
  FieldPriceUntilTime.Enabled := CheckPriceHasEnd.Checked;
  EditorChanged(Sender);
end;

procedure TMenusFrame.ButtonPreviewClick(Sender: TObject);
var Token, Path: string; Client: TApiClient;
begin
  if (FSession = nil) or (FSession.Token = '') or (EstablishmentPath('') = '') then
  begin
    GridPreview.ClearRows;
    ShowStatus('Entre e selecione o estabelecimento para consultar o cardápio.'); Exit;
  end;
  Token := FSession.Token; Client := FSession.Client;
  Path := EstablishmentPath('menu-view?channel=' + ChannelCode(ComboPreviewChannel.ItemIndex) + '&at=' +
    LocalToUtcIso(DateTimePreviewDate.Date, DateTimePreviewTime.Time));
  GridPreview.ShowLoading('Consultando o cardápio...');
  FPreviewRunner.Run(
    function: TJSONValue begin Result := Client.Get(Token, Path); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var Items: TJSONArray; Value: TJSONValue; Priced: Integer;
    begin
      if AError <> '' then begin GridPreview.ShowError(AError); ShowStatus(AError); Exit; end;
      Items := TJSONObject(AResult).GetValue('items') as TJSONArray;
      Priced := 0;
      for Value in Items do
        if (Value as TJSONObject).GetValue('amount_cents') is TJSONNumber then Inc(Priced);
      GridPreview.SetRows(Items);
      ShowStatus(Format('%d item(ns) no cardápio; %d com preço vigente. Itens sem preço não recebem valor padrão.',
        [Items.Count, Priced]));
    end);
end;

procedure TMenusFrame.ButtonPreviewExportClick(Sender: TObject);
begin
  if GridPreview.ExportWithDialog then ShowStatus('Prévia exportada em CSV.');
end;

procedure TMenusFrame.TabsMainChange(Sender: TObject);
begin
  FScreen.TabChanged;
end;

procedure TMenusFrame.ButtonHeaderNewClick(Sender: TObject);
begin
  FScreen.NewRecord;
end;

procedure TMenusFrame.ButtonSaveClick(Sender: TObject);
begin
  FScreen.Save(Sender);
end;

procedure TMenusFrame.ButtonCancelClick(Sender: TObject);
begin
  FScreen.Cancel(Sender);
end;

procedure TMenusFrame.ButtonRefreshClick(Sender: TObject);
begin
  LoadLookups;
end;

procedure TMenusFrame.ButtonExportClick(Sender: TObject);
begin
  FScreen.ExportList(Sender);
end;

procedure TMenusFrame.ButtonColumnsClick(Sender: TObject);
begin
  FScreen.Columns(Sender);
end;

procedure TMenusFrame.ButtonFilterClick(Sender: TObject);
begin
  FScreen.Filter(Sender);
end;

procedure TMenusFrame.MenuEditClick(Sender: TObject);
begin
  FScreen.Edit(Sender);
end;

procedure TMenusFrame.MenuDeactivateClick(Sender: TObject);
begin
  FScreen.Deactivate(Sender);
end;

procedure TMenusFrame.MenuActivateClick(Sender: TObject);
begin
  FScreen.Activate(Sender);
end;

procedure TMenusFrame.GridRowActivate(Sender: TObject; ARow: TJSONObject);
begin
  FScreen.Edit(Sender);
end;

procedure TMenusFrame.StartNewMenu;
begin
  FScreen.StartNew(0);
end;

procedure TMenusFrame.EditorChanged(Sender: TObject);
begin
  if FMenus <> nil then FMenus.UpdateActions;
  if FItems <> nil then FItems.UpdateActions;
  if FPrices <> nil then FPrices.UpdateActions;
end;


end.
