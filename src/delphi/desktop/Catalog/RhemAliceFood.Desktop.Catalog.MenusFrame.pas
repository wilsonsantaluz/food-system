unit RhemAliceFood.Desktop.Catalog.MenusFrame;

// Tela "Cardápios e preços" do estabelecimento selecionado: cardápios por canal, itens,
// preços com vigência e prévia do cardápio resolvido pela API. Layout no .dfm.
// Datas são digitadas no horário local e enviadas em UTC. Valores em centavos inteiros.

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.Generics.Collections, Vcl.Forms, Vcl.Controls,
  Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Menus, Vcl.WinXPanels,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Core.Crud, RhemAliceFood.Desktop.Core.Fields,
  RhemAliceFood.Desktop.Catalog.MenusController,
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
    PopupZoneActions: TPopupMenu;
    MenuZoneEdit: TMenuItem;
    MenuZoneDeactivate: TMenuItem;
    MenuZoneActivate: TMenuItem;
    CardZones: TCard;
    ZonesBody: TRhemCard;
    ZoneEditor: TRhemCard;
    ZoneEditorActions: TRhemCard;
    ButtonZoneSave: TRhemButton;
    ButtonZoneCancel: TRhemButton;
    FieldZoneDescription: TRhemFormField;
    EditZoneDescription: TEdit;
    FieldZoneFee: TRhemFormField;
    EditZoneFee: TEdit;
    FieldZoneMinutes: TRhemFormField;
    EditZoneMinutes: TEdit;
    CheckZoneActive: TCheckBox;
    ZoneList: TRhemCard;
    ZoneToolbar: TRhemCard;
    SearchZone: TRhemSearchBox;
    StatusZone: TRhemTabBar;
    ButtonZoneRefresh: TRhemButton;
    ButtonZoneExport: TRhemButton;
    ButtonZoneColumns: TRhemButton;
    ButtonZoneFilter: TRhemButton;
    PagerZone: TRhemPagination;
    GridZone: TRhemDataGrid;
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
    FController: TMenusController;
    FMenus, FItems, FPrices, FZones: TGridCrudController;
    procedure ShowStatus(AText: string);
    procedure BrowseChrome(const AEditing: Boolean);
    procedure BindController;
    procedure LoadLookups;
    procedure ApplyMenuCounts;
    procedure FillLookups(const AMenus, AProducts: TJSONArray; const AMetrics: TMenuMetrics);
    function BuildMenu: TJSONObject;
    function BuildItem: TJSONObject;
    function BuildZone: TJSONObject;
    function BuildPrice: TJSONObject;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure AttachSession(ASession: TDesktopSession);
    procedure SessionChanged;
    // Atalho do dashboard: abre a aba e inicia um novo registro.
    procedure StartNewMenu;
  end;

implementation

{$R *.dfm}

uses
  System.DateUtils, RhemAliceFood.Desktop.Core.Tasks, RhemAliceFood.Desktop.Catalog.Gateway,
  RhemAliceFood.Desktop.Catalog.MenusGateway;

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
  FController := TMenusController.Create(NewLookupRunner, NewLookupRunner,
    function: IMenusGateway
    begin
      Result := NewMenusGateway(FSession);
    end);
  BindController;
  DateTimePreviewDate.Date := Date; DateTimePreviewTime.Time := Time;
  ComboPreviewChannel.ItemIndex := 0;
  FScreen := TCrudScreen.Create(Self);
  FScreen.Tabs := TabsMain; FScreen.HeaderNew := ButtonHeaderNew; FScreen.OnStatus := ShowStatus;

  // Aba 0: cardápios
  FMenus := NewController(Self, GridMenu, MenuEditor, ButtonMenuSave, ButtonMenuCancel, 'Novo cardápio', 'Dados do cardápio');
  FMenus.OnEditorState := function: string begin Result := CaptureEditorState([CheckMenuActive, ComboMenuChannel, EditMenuName]); end;
  FMenus.OnPath := function: string begin Result := EstablishmentPath(FSession, 'menus'); end;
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
  FMenus.OnBuild := function: TJSONObject begin Result := BuildMenu; end;
  FMenus.OnSaved := procedure begin LoadLookups; end;
  FMenus.OnRowsLoaded := procedure begin ApplyMenuCounts; end;
  FScreen.Add(0, FMenus, 'Novo cardápio', EditMenuName);

  // Aba 1: itens do cardápio
  FItems := NewController(Self, GridItem, ItemEditor, ButtonItemSave, ButtonItemCancel, 'Novo item', 'Item do cardápio');
  FItems.OnEditorState := function: string begin Result := (CaptureEditorState([CheckItemActive, CheckItemAvailable, EditItemPosition]) + #0 + FLookups.SelectedId(ComboItemMenu) + #0 + FLookups.SelectedId(ComboItemProduct)); end;
  FItems.OnPath := function: string begin Result := EstablishmentPath(FSession, 'menu-items'); end;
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
  FItems.OnBuild := function: TJSONObject begin Result := BuildItem; end;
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
  FPrices.OnPath := function: string begin Result := EstablishmentPath(FSession, 'prices'); end;
  FPrices.OnClear := procedure
    begin
      ComboPriceProduct.ItemIndex := -1; ComboPriceChannel.ItemIndex := 0;
      DateTimePriceFromDate.Date := Date; DateTimePriceFromTime.Time := EncodeTime(0, 0, 0, 0);
      CheckPriceHasEnd.Checked := False; CheckPriceHasEndClick(nil);
      EditPriceAmount.Clear; CheckPriceActive.Checked := True;
      FieldPriceProduct.ErrorText := ''; FieldPriceAmount.ErrorText := ''; FieldPriceUntilDate.ErrorText := '';
    end;
  FPrices.OnLoad := procedure(ARow: TJSONObject)
    var Value: TDateTime;
    begin
      FLookups.Select(ComboPriceProduct, JsonText(ARow, 'product_id'));
      if JsonText(ARow, 'channel') = 'delivery' then ComboPriceChannel.ItemIndex := 1 else ComboPriceChannel.ItemIndex := 0;
      Value := UtcIsoToLocal(JsonText(ARow, 'valid_from'), Now);
      DateTimePriceFromDate.Date := DateOf(Value); DateTimePriceFromTime.Time := TimeOf(Value);
      CheckPriceHasEnd.Checked := JsonText(ARow, 'valid_until') <> '';
      if CheckPriceHasEnd.Checked then
      begin
        Value := UtcIsoToLocal(JsonText(ARow, 'valid_until'), Now);
        DateTimePriceUntilDate.Date := DateOf(Value); DateTimePriceUntilTime.Time := TimeOf(Value);
      end;
      CheckPriceHasEndClick(nil);
      EditPriceAmount.Text := FormatCents(JsonInt(ARow, 'amount_cents'));
      CheckPriceActive.Checked := JsonBool(ARow, 'active');
      FieldPriceProduct.ErrorText := ''; FieldPriceAmount.ErrorText := ''; FieldPriceUntilDate.ErrorText := '';
    end;
  FPrices.OnBuild := function: TJSONObject begin Result := BuildPrice; end;
  FPrices.OnSaved := procedure begin LoadLookups; end;
  FScreen.Add(2, FPrices, 'Novo preço', ComboPriceProduct);

  // Aba 4: regiões de entrega da filial (exigidas pelos pedidos de entrega)
  FZones := NewController(Self, GridZone, ZoneEditor, ButtonZoneSave, ButtonZoneCancel, 'Nova região', 'Região de entrega');
  FZones.OnEditorState := function: string
    begin
      Result := CaptureEditorState([CheckZoneActive, EditZoneDescription, EditZoneFee, EditZoneMinutes]);
    end;
  FZones.OnPath := function: string begin Result := EstablishmentPath(FSession, 'delivery-zones'); end;
  FZones.OnClear := procedure
    begin
      EditZoneDescription.Clear; EditZoneFee.Clear; EditZoneMinutes.Clear; CheckZoneActive.Checked := True;
      FieldZoneDescription.ErrorText := ''; FieldZoneFee.ErrorText := '';
    end;
  FZones.OnLoad := procedure(ARow: TJSONObject)
    begin
      EditZoneDescription.Text := JsonText(ARow, 'description');
      EditZoneFee.Text := FormatCents(JsonInt(ARow, 'fee_cents'));
      EditZoneMinutes.Text := JsonText(ARow, 'estimated_minutes');
      CheckZoneActive.Checked := JsonBool(ARow, 'active');
      FieldZoneDescription.ErrorText := ''; FieldZoneFee.ErrorText := '';
    end;
  FZones.OnBuild := function: TJSONObject begin Result := BuildZone; end;
  FScreen.Add(4, FZones, 'Nova região', EditZoneDescription);

  // Aba 3: prévia (consulta, não é cadastro)
  FMenus.OnEditingChanged := procedure(AEditing: Boolean) begin BrowseChrome(AEditing); end;
  FItems.OnEditingChanged := procedure(AEditing: Boolean) begin BrowseChrome(AEditing); end;
  FPrices.OnEditingChanged := procedure(AEditing: Boolean) begin BrowseChrome(AEditing); end;
  FZones.OnEditingChanged := procedure(AEditing: Boolean) begin BrowseChrome(AEditing); end;
  FScreen.AddView(3, procedure begin ButtonPreviewClick(nil); end);
end;

destructor TMenusFrame.Destroy;
begin
  // O controller espera as chamadas em andamento antes de os controles sumirem.
  FreeAndNil(FController);
  inherited;
end;

procedure TMenusFrame.BindController;
begin
  FController.OnStatus := procedure(AText: string) begin ShowStatus(AText); end;
  FController.OnLookups := procedure(AMenus, AProducts: TJSONArray; AMetrics: TMenuMetrics)
    begin
      FillLookups(AMenus, AProducts, AMetrics);
    end;
  FController.OnItems := procedure(AItems: TJSONArray)
    begin
      FController.ApplyItemCounts(GridMenu.Model.Rows.ToArray, AItems);
      GridMenu.Rebuild;
    end;
  FController.OnPreviewLoading := procedure begin GridPreview.ShowLoading('Consultando o cardápio...'); end;
  FController.OnPreview := procedure(AItems: TJSONArray)
    begin
      if AItems = nil then GridPreview.ClearRows
      else GridPreview.SetRows(AItems);
    end;
  FController.OnPreviewFailed := procedure(AText: string) begin GridPreview.ShowError(AText); end;
end;

function TMenusFrame.BuildMenu: TJSONObject;
var Form: TMenuForm;
begin
  Form.Name := EditMenuName.Text;
  Form.Channel := ChannelCode(ComboMenuChannel.ItemIndex);
  Form.Active := CheckMenuActive.Checked;
  FieldMenuName.ErrorText := '';
  try
    Result := FController.MenuBody(Form, FMenus.IsNew);
  except
    on E: EFieldError do
    begin
      FieldMenuName.ErrorText := E.HintFor('name');
      raise EInputError.Create(E.Message);
    end;
  end;
end;

function TMenusFrame.BuildItem: TJSONObject;
var Form: TMenuItemForm;
begin
  Form.MenuId := FLookups.SelectedId(ComboItemMenu);
  Form.ProductId := FLookups.SelectedId(ComboItemProduct);
  Form.Position := EditItemPosition.Text;
  Form.Available := CheckItemAvailable.Checked;
  Form.Active := CheckItemActive.Checked;
  FieldItemMenu.ErrorText := ''; FieldItemProduct.ErrorText := '';
  try
    Result := FController.ItemBody(Form, FItems.IsNew);
  except
    on E: EFieldError do
    begin
      FieldItemMenu.ErrorText := E.HintFor('menu');
      FieldItemProduct.ErrorText := E.HintFor('product');
      raise EInputError.Create(E.Message);
    end;
  end;
end;

function TMenusFrame.BuildZone: TJSONObject;
var Form: TZoneForm;
begin
  Form.Description := EditZoneDescription.Text;
  Form.Fee := EditZoneFee.Text;
  Form.Minutes := EditZoneMinutes.Text;
  Form.Active := CheckZoneActive.Checked;
  FieldZoneDescription.ErrorText := ''; FieldZoneFee.ErrorText := '';
  try
    Result := FController.ZoneBody(Form, FZones.IsNew);
  except
    on E: EFieldError do
    begin
      FieldZoneDescription.ErrorText := E.HintFor('description');
      FieldZoneFee.ErrorText := E.HintFor('fee');
      raise EInputError.Create(E.Message);
    end;
  end;
end;

function TMenusFrame.BuildPrice: TJSONObject;
var Form: TPriceForm;
begin
  Form.ProductId := FLookups.SelectedId(ComboPriceProduct);
  Form.Channel := ChannelCode(ComboPriceChannel.ItemIndex);
  Form.Amount := EditPriceAmount.Text;
  Form.ValidFrom := DateOf(DateTimePriceFromDate.Date) + TimeOf(DateTimePriceFromTime.Time);
  Form.ValidUntil := DateOf(DateTimePriceUntilDate.Date) + TimeOf(DateTimePriceUntilTime.Time);
  Form.HasEnd := CheckPriceHasEnd.Checked;
  Form.Active := CheckPriceActive.Checked;
  FieldPriceProduct.ErrorText := ''; FieldPriceAmount.ErrorText := ''; FieldPriceUntilDate.ErrorText := '';
  try
    Result := FController.PriceBody(Form, FPrices.IsNew);
  except
    on E: EFieldError do
    begin
      FieldPriceProduct.ErrorText := E.HintFor('product');
      FieldPriceAmount.ErrorText := E.HintFor('amount');
      FieldPriceUntilDate.ErrorText := E.HintFor('until');
      raise EInputError.Create(E.Message);
    end;
  end;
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
  FZones.Session := ASession;
end;

procedure TMenusFrame.SessionChanged;
begin
  GridPreview.ClearRows;
  // Nada da filial anterior pode continuar selecionável: a gravação vai para a filial atual.
  FScreen.ClearAll;
  FLookups.Clear(ComboItemMenu); FLookups.Clear(ComboItemProduct); FLookups.Clear(ComboPriceProduct);
  LoadLookups;
end;

procedure TMenusFrame.LoadLookups;
begin
  if (FSession = nil) or (FSession.Token = '') or (FSession.EstablishmentId = '') then
  begin
    FScreen.ClearAll;
    if (FSession = nil) or (FSession.Token = '') then ShowStatus('Entre no sistema para consultar os cadastros.')
    else ShowStatus('Selecione o estabelecimento no cabeçalho.');
    Exit;
  end;
  FController.LoadLookups(Now);
end;

procedure TMenusFrame.FillLookups(const AMenus, AProducts: TJSONArray; const AMetrics: TMenuMetrics);
begin
  FLookups.Fill(ComboItemMenu, AMenus, ['name']);
  FLookups.Fill(ComboItemProduct, AProducts, ['code', 'description']);
  FLookups.Fill(ComboPriceProduct, AProducts, ['code', 'description']);
  MetricMenus.Title := IntToStr(AMetrics.ActiveMenus);
  MetricItems.Title := IntToStr(AMetrics.Items);
  MetricPrices.Title := IntToStr(AMetrics.Prices);
  MetricUnpriced.Title := IntToStr(AMetrics.Unpriced);
  FScreen.TabChanged;
end;

procedure TMenusFrame.ApplyMenuCounts;
begin
  // Coluna calculada "Itens" (ordenável): consulta os itens do estabelecimento uma vez.
  FController.LoadItemCounts;
end;

procedure TMenusFrame.GridLookupText(Sender: TObject; ARow: TJSONObject; AColumn: TRhemGridColumn; var AText: string);
begin
  if (AColumn.FieldName = 'menu_id') or (AColumn.FieldName = 'product_id') then
  begin
    AText := FController.NameOf(JsonText(ARow, AColumn.FieldName));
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
var From: TDateTime;
begin
  // O seletor de fim não pode oferecer uma data anterior ao início (a API recusa).
  From := DateOf(DateTimePriceFromDate.Date) + TimeOf(DateTimePriceFromTime.Time);
  if CheckPriceHasEnd.Checked and
    (DateOf(DateTimePriceUntilDate.Date) + TimeOf(DateTimePriceUntilTime.Time) <= From) then
  begin
    DateTimePriceUntilDate.Date := IncYear(DateOf(From));
    DateTimePriceUntilTime.Time := TimeOf(From);
  end;
  FieldPriceUntilDate.Enabled := CheckPriceHasEnd.Checked;
  FieldPriceUntilTime.Enabled := CheckPriceHasEnd.Checked;
  EditorChanged(Sender);
end;

procedure TMenusFrame.ButtonPreviewClick(Sender: TObject);
begin
  FController.Preview(ChannelCode(ComboPreviewChannel.ItemIndex),
    DateOf(DateTimePreviewDate.Date) + TimeOf(DateTimePreviewTime.Time));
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
  if FZones <> nil then FZones.UpdateActions;
end;


end.
