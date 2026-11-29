unit RhemAliceFood.Desktop.Menus;

// Tela "Cardápios e preços" do estabelecimento selecionado: cardápios por canal,
// itens, preços com vigência e prévia do cardápio resolvido pela API.
// Datas são digitadas no horário local e enviadas em UTC. Valores em centavos inteiros.

interface

uses
  System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  Vcl.ExtCtrls, Vcl.ComCtrls, RhemAliceFood.Desktop.Api, RhemAliceFood.Desktop.Crud;

type
  TMenusFrame = class(TFrame, IDesktopPage)
    PanelPreviewToolbar: TPanel;
    ComboPreviewChannel: TComboBox;
    DateTimePreviewDate: TDateTimePicker;
    DateTimePreviewTime: TDateTimePicker;
    ButtonPreview: TButton;
    ListViewPreview: TListView;
    TabPreview: TTabSheet;
    LabelPreviewChannel: TLabel;
    LabelPreviewAt: TLabel;
    ButtonMenuNew: TButton;
    ButtonMenuSave: TButton;
    ButtonMenuCancel: TButton;
    ButtonMenuRefresh: TButton;
    EditMenuSearch: TEdit;
    CheckMenuActiveOnly: TCheckBox;
    PanelMenuToolbar: TPanel;
    LabelEditMenuName: TLabel;
    EditMenuName: TEdit;
    LabelComboMenuChannel: TLabel;
    ComboMenuChannel: TComboBox;
    CheckMenuActive: TCheckBox;
    GroupBoxMenuEditor: TGroupBox;
    ListViewMenu: TListView;
    TabMenu: TTabSheet;
    ButtonItemNew: TButton;
    ButtonItemSave: TButton;
    ButtonItemCancel: TButton;
    ButtonItemRefresh: TButton;
    PanelItemToolbar: TPanel;
    LabelComboItemMenu: TLabel;
    ComboItemMenu: TComboBox;
    LabelComboItemProduct: TLabel;
    ComboItemProduct: TComboBox;
    LabelEditItemPosition: TLabel;
    EditItemPosition: TEdit;
    CheckItemAvailable: TCheckBox;
    CheckItemActive: TCheckBox;
    GroupBoxItemEditor: TGroupBox;
    ListViewItem: TListView;
    TabItem: TTabSheet;
    ButtonPriceNew: TButton;
    ButtonPriceSave: TButton;
    ButtonPriceCancel: TButton;
    ButtonPriceRefresh: TButton;
    PanelPriceToolbar: TPanel;
    LabelComboPriceProduct: TLabel;
    ComboPriceProduct: TComboBox;
    LabelComboPriceChannel: TLabel;
    ComboPriceChannel: TComboBox;
    LabelDateTimePriceFrom: TLabel;
    DateTimePriceFromDate: TDateTimePicker;
    DateTimePriceFromTime: TDateTimePicker;
    CheckPriceHasEnd: TCheckBox;
    LabelDateTimePriceUntil: TLabel;
    DateTimePriceUntilDate: TDateTimePicker;
    DateTimePriceUntilTime: TDateTimePicker;
    LabelEditPriceAmount: TLabel;
    EditPriceAmount: TEdit;
    CheckPriceActive: TCheckBox;
    GroupBoxPriceEditor: TGroupBox;
    ListViewPrice: TListView;
    TabPrice: TTabSheet;
    PanelHeader: TPanel;
    LabelTitle: TLabel;
    LabelDescription: TLabel;
    PageControlMain: TPageControl;
    PanelFooter: TPanel;
    LabelMessage: TLabel;
    procedure ButtonNewClick(Sender: TObject);
    procedure ButtonSaveClick(Sender: TObject);
    procedure ButtonCancelClick(Sender: TObject);
    procedure ButtonRefreshClick(Sender: TObject);
    procedure EditSearchKeyPress(Sender: TObject; var Key: Char);
    procedure ListViewSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure PageControlMainChange(Sender: TObject);
    procedure CheckPriceHasEndClick(Sender: TObject);
    procedure ButtonPreviewClick(Sender: TObject);
  private
    FSession: TDesktopSession;
    FLookups: TLookups;
    FLookupRunner, FPreviewRunner: TApiRunner;
    FMenus, FItems, FPrices: TCrudController;
    function Controller(Sender: TObject): TCrudController;
    function ControllerAt(const AIndex: Integer): TCrudController;
    function NewController(const AListView: TListView; const AEditor: TWinControl;
      const ANew, ASave, ACancel: TButton; const ASearch: TEdit; const AActive: TCheckBox;
      const AColumns: TArray<string>): TCrudController;
    function EstablishmentPath(const ARoute: string): string;
    procedure ShowStatus(AText: string);
    procedure LoadLookups;
  public
    constructor Create(AOwner: TComponent); override;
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

constructor TMenusFrame.Create(AOwner: TComponent);
begin
  inherited;
  FLookups := TLookups.Create(Self);
  FLookupRunner := TApiRunner.Create(Self);
  FPreviewRunner := TApiRunner.Create(Self);
  DateTimePreviewDate.Date := Date; DateTimePreviewTime.Time := Time;

  // Aba 0: cardápios
  FMenus := NewController(ListViewMenu, GroupBoxMenuEditor, ButtonMenuNew, ButtonMenuSave, ButtonMenuCancel,
    EditMenuSearch, CheckMenuActiveOnly, ['name', 'channel', 'active']);
  FMenus.OnPath := function: string begin Result := EstablishmentPath('menus'); end;
  FMenus.OnFormat := function(const AField: string; const ARow: TJSONObject): string
    begin
      Result := '';
      if AField = 'channel' then Result := ChannelCaption(JsonText(ARow, AField));
    end;
  FMenus.OnClear := procedure
    begin
      EditMenuName.Clear; ComboMenuChannel.ItemIndex := 0; CheckMenuActive.Checked := True;
    end;
  FMenus.OnLoad := procedure(ARow: TJSONObject)
    begin
      EditMenuName.Text := JsonText(ARow, 'name');
      if JsonText(ARow, 'channel') = 'delivery' then ComboMenuChannel.ItemIndex := 1 else ComboMenuChannel.ItemIndex := 0;
      CheckMenuActive.Checked := JsonBool(ARow, 'active');
    end;
  FMenus.OnBuild := function: TJSONObject
    begin
      if Trim(EditMenuName.Text) = '' then raise EInputError.Create('Informe o nome do cardápio.');
      Result := TJSONObject.Create
        .AddPair('name', Trim(EditMenuName.Text))
        .AddPair('channel', ChannelCode(ComboMenuChannel.ItemIndex))
        .AddPair('active', TJSONBool.Create(CheckMenuActive.Checked or FMenus.IsNew));
    end;
  FMenus.OnSaved := procedure begin LoadLookups; end;

  // Aba 1: itens do cardápio
  FItems := NewController(ListViewItem, GroupBoxItemEditor, ButtonItemNew, ButtonItemSave, ButtonItemCancel,
    nil, nil, ['menu_id', 'product_id', 'position', 'available', 'active']);
  FItems.OnPath := function: string begin Result := EstablishmentPath('menu-items'); end;
  FItems.OnFormat := function(const AField: string; const ARow: TJSONObject): string
    begin
      Result := '';
      if AField = 'menu_id' then Result := FLookups.NameOf(ComboItemMenu, JsonText(ARow, AField)) + ' '
      else if AField = 'product_id' then Result := FLookups.NameOf(ComboItemProduct, JsonText(ARow, AField)) + ' ';
    end;
  FItems.OnClear := procedure
    begin
      ComboItemMenu.ItemIndex := -1; ComboItemProduct.ItemIndex := -1; EditItemPosition.Text := '0';
      CheckItemAvailable.Checked := True; CheckItemActive.Checked := True;
    end;
  FItems.OnLoad := procedure(ARow: TJSONObject)
    begin
      FLookups.Select(ComboItemMenu, JsonText(ARow, 'menu_id'));
      FLookups.Select(ComboItemProduct, JsonText(ARow, 'product_id'));
      EditItemPosition.Text := JsonText(ARow, 'position');
      CheckItemAvailable.Checked := JsonBool(ARow, 'available');
      CheckItemActive.Checked := JsonBool(ARow, 'active');
    end;
  FItems.OnBuild := function: TJSONObject
    begin
      if (FLookups.SelectedId(ComboItemMenu) = '') or (FLookups.SelectedId(ComboItemProduct) = '') then
        raise EInputError.Create('Selecione o cardápio e o produto.');
      Result := TJSONObject.Create
        .AddPair('menu_id', FLookups.SelectedId(ComboItemMenu))
        .AddPair('product_id', FLookups.SelectedId(ComboItemProduct))
        .AddPair('position', TJSONNumber.Create(RequirePosition(EditItemPosition)))
        .AddPair('available', TJSONBool.Create(CheckItemAvailable.Checked))
        .AddPair('active', TJSONBool.Create(CheckItemActive.Checked or FItems.IsNew));
    end;

  // Aba 2: preços com vigência
  FPrices := NewController(ListViewPrice, GroupBoxPriceEditor, ButtonPriceNew, ButtonPriceSave, ButtonPriceCancel,
    nil, nil, ['product_id', 'channel', 'valid_from', 'valid_until', 'amount_cents', 'active']);
  FPrices.OnPath := function: string begin Result := EstablishmentPath('prices'); end;
  FPrices.OnFormat := function(const AField: string; const ARow: TJSONObject): string
    begin
      Result := '';
      if AField = 'product_id' then Result := FLookups.NameOf(ComboPriceProduct, JsonText(ARow, AField)) + ' '
      else if AField = 'channel' then Result := ChannelCaption(JsonText(ARow, AField))
      else if AField = 'valid_from' then Result := UtcIsoToLocalText(JsonText(ARow, AField))
      else if AField = 'valid_until' then
      begin
        Result := UtcIsoToLocalText(JsonText(ARow, AField));
        if Result = '' then Result := 'sem fim';
      end
      else if AField = 'amount_cents' then Result := FormatCents(JsonInt(ARow, AField));
    end;
  FPrices.OnClear := procedure
    begin
      ComboPriceProduct.ItemIndex := -1; ComboPriceChannel.ItemIndex := 0;
      DateTimePriceFromDate.Date := Date; DateTimePriceFromTime.Time := EncodeTime(0, 0, 0, 0);
      CheckPriceHasEnd.Checked := False; CheckPriceHasEndClick(nil);
      EditPriceAmount.Clear; CheckPriceActive.Checked := True;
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
    end;
  FPrices.OnBuild := function: TJSONObject
    var Cents: Int64;
    begin
      if FLookups.SelectedId(ComboPriceProduct) = '' then raise EInputError.Create('Selecione o produto.');
      if not ParseCents(EditPriceAmount.Text, Cents) then
        raise EInputError.Create('Valor inválido. Use o formato 12,50 (sem valores negativos).');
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
end;

function TMenusFrame.NewController(const AListView: TListView; const AEditor: TWinControl;
  const ANew, ASave, ACancel: TButton; const ASearch: TEdit; const AActive: TCheckBox;
  const AColumns: TArray<string>): TCrudController;
begin
  Result := TCrudController.Create(Self);
  Result.ListView := AListView; Result.Editor := AEditor;
  Result.NewButton := ANew; Result.SaveButton := ASave; Result.CancelButton := ACancel;
  Result.SearchEdit := ASearch; Result.ActiveOnly := AActive; Result.Columns := AColumns;
  Result.OnStatus := ShowStatus;
end;

function TMenusFrame.Controller(Sender: TObject): TCrudController;
begin
  Result := ControllerAt(TComponent(Sender).Tag); // Tag definido no .dfm = índice da aba
end;

function TMenusFrame.ControllerAt(const AIndex: Integer): TCrudController;
begin
  case AIndex of
    0: Result := FMenus;
    1: Result := FItems;
    2: Result := FPrices;
  else Result := nil; // aba 3: prévia (não é cadastro)
  end;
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

procedure TMenusFrame.AttachSession(ASession: TDesktopSession);
begin
  FSession := ASession;
  FMenus.Session := ASession; FItems.Session := ASession; FPrices.Session := ASession;
end;

procedure TMenusFrame.SessionChanged;
begin
  ListViewPreview.Items.Clear;
  LoadLookups;
end;

procedure TMenusFrame.LoadLookups;
var Token, Base, Products: string; Client: TApiClient;
begin
  Base := EstablishmentPath('');
  if (FSession = nil) or (FSession.Token = '') or (Base = '') then
  begin
    FMenus.Clear; FItems.Clear; FPrices.Clear;
    if (FSession = nil) or (FSession.Token = '') then ShowStatus('Entre na tela Acesso para consultar os cadastros.')
    else ShowStatus('Selecione o estabelecimento no cabeçalho.');
    Exit;
  end;
  Token := FSession.Token; Client := FSession.Client;
  Products := '/v1/companies/' + FSession.CompanyId + '/products?page_size=100&active=true';
  FLookupRunner.Run(
    function: TJSONValue
    var Data: TJSONObject;
    begin
      Data := TJSONObject.Create;
      try
        Data.AddPair('menus', Client.Get(Token, Base + 'menus?page_size=100'));
        Data.AddPair('products', Client.Get(Token, Products));
      except
        Data.Free; raise;
      end;
      Result := Data;
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var Products: TJSONArray;
    begin
      if AError <> '' then begin ShowStatus(AError); Exit; end;
      FLookups.Fill(ComboItemMenu, (TJSONObject(AResult).GetValue('menus') as TJSONObject).GetValue('data') as TJSONArray, ['name']);
      Products := (TJSONObject(AResult).GetValue('products') as TJSONObject).GetValue('data') as TJSONArray;
      FLookups.Fill(ComboItemProduct, Products, ['code', 'description']);
      FLookups.Fill(ComboPriceProduct, Products, ['code', 'description']);
      PageControlMainChange(nil);
    end);
end;

procedure TMenusFrame.CheckPriceHasEndClick(Sender: TObject);
begin
  DateTimePriceUntilDate.Enabled := CheckPriceHasEnd.Checked;
  DateTimePriceUntilTime.Enabled := CheckPriceHasEnd.Checked;
end;

procedure TMenusFrame.ButtonPreviewClick(Sender: TObject);
var Token, Path: string; Client: TApiClient;
begin
  if (FSession = nil) or (FSession.Token = '') or (EstablishmentPath('') = '') then
  begin
    ShowStatus('Entre e selecione o estabelecimento para consultar o cardápio.'); Exit;
  end;
  Token := FSession.Token; Client := FSession.Client;
  Path := EstablishmentPath('menu-view?channel=' + ChannelCode(ComboPreviewChannel.ItemIndex) + '&at=' +
    LocalToUtcIso(DateTimePreviewDate.Date, DateTimePreviewTime.Time));
  FPreviewRunner.Run(
    function: TJSONValue begin Result := Client.Get(Token, Path); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var Items: TJSONArray; Value: TJSONValue; Row: TJSONObject; Item: TListItem; Priced: Integer;
    begin
      ListViewPreview.Items.Clear;
      if AError <> '' then begin ShowStatus(AError); Exit; end;
      Items := TJSONObject(AResult).GetValue('items') as TJSONArray;
      Priced := 0;
      ListViewPreview.Items.BeginUpdate;
      try
        for Value in Items do
        begin
          Row := Value as TJSONObject;
          Item := ListViewPreview.Items.Add;
          Item.Caption := JsonText(Row, 'menu_name');
          Item.SubItems.Add(JsonText(Row, 'code'));
          Item.SubItems.Add(JsonText(Row, 'description'));
          Item.SubItems.Add(JsonText(Row, 'category'));
          Item.SubItems.Add(JsonText(Row, 'unit'));
          if Row.GetValue('amount_cents') is TJSONNumber then
          begin
            Item.SubItems.Add(FormatCents(JsonInt(Row, 'amount_cents'))); Inc(Priced);
          end
          else Item.SubItems.Add('sem preço vigente');
        end;
      finally
        ListViewPreview.Items.EndUpdate;
      end;
      ShowStatus(Format('%d item(ns) no cardápio; %d com preço vigente. Itens sem preço não recebem valor padrão.',
        [Items.Count, Priced]));
    end);
end;

procedure TMenusFrame.PageControlMainChange(Sender: TObject);
begin
  if ControllerAt(PageControlMain.ActivePageIndex) <> nil then
    ControllerAt(PageControlMain.ActivePageIndex).Refresh
  else ButtonPreviewClick(nil);
end;

procedure TMenusFrame.ButtonNewClick(Sender: TObject);
begin
  Controller(Sender).NewRecord;
end;

procedure TMenusFrame.ButtonSaveClick(Sender: TObject);
begin
  Controller(Sender).Save;
end;

procedure TMenusFrame.ButtonCancelClick(Sender: TObject);
begin
  Controller(Sender).Cancel;
end;

procedure TMenusFrame.ButtonRefreshClick(Sender: TObject);
begin
  Controller(Sender).Refresh;
end;

procedure TMenusFrame.EditSearchKeyPress(Sender: TObject; var Key: Char);
begin
  if Key = #13 then
  begin
    Key := #0;
    Controller(Sender).Refresh;
  end;
end;

procedure TMenusFrame.ListViewSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  if Selected then Controller(Sender).SelectionChanged;
end;

procedure TMenusFrame.StartNewMenu;
begin
  PageControlMain.ActivePage := TabMenu;
  PageControlMainChange(nil);
  FMenus.NewRecord;
end;

end.
