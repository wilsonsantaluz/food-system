unit RhemAliceFood.Desktop.Catalog.Frame;

// Tela "Catálogo": produtos (com imagem), categorias e unidades da empresa selecionada e a
// disponibilidade por estabelecimento. Layout no .dfm; cada aba usa um TGridCrudController.
// Imagens: enviadas, consultadas e removidas somente pela API (que valida o conteúdo e grava
// no armazenamento do servidor). O desktop guarda apenas miniaturas em memória.

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.Generics.Collections, Vcl.Forms, Vcl.Controls,
  Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Menus, Vcl.WinXPanels, Vcl.Graphics,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Core.Crud, RhemAliceFood.Desktop.Catalog.OptionsFrame,
  RhemAliceFood.UI.Theme, RhemAliceFood.UI.Controls, RhemAliceFood.UI.DataGrid, RhemAliceFood.UI.ImagePicker;

type
  TCatalogFrame = class(TFrame, IDesktopPage)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    ButtonHeaderNew: TRhemButton;
    MetricsRow: TRhemCard;
    MetricProducts: TRhemCard;
    MetricActiveProducts: TRhemCard;
    MetricImages: TRhemCard;
    MetricCategories: TRhemCard;
    TabsMain: TRhemTabBar;
    CardPanelMain: TCardPanel;
    FooterBar: TRhemCard;
    LabelMessage: TLabel;
    // Produtos
    CardProducts: TCard;
    ProductsBody: TRhemCard;
    ProductEditor: TRhemCard;
    ProductImageColumn: TRhemCard;
    LabelProductImage: TLabel;
    PickerProduct: TRhemImagePicker;
    ProductFieldsColumn: TRhemCard;
    FieldProductDescription: TRhemFormField;
    EditProductDescription: TEdit;
    ProductCodeRow: TRhemCard;
    FieldProductCode: TRhemFormField;
    EditProductCode: TEdit;
    FieldProductUnit: TRhemFormField;
    ComboProductUnit: TComboBox;
    FieldProductCategory: TRhemFormField;
    ComboProductCategory: TComboBox;
    CheckProductActive: TCheckBox;
    CheckProductPreparation: TCheckBox;
    ProductEditorActions: TRhemCard;
    ButtonProductSave: TRhemButton;
    ButtonProductCancel: TRhemButton;
    ProductList: TRhemCard;
    ProductToolbar: TRhemCard;
    SearchProduct: TRhemSearchBox;
    StatusProduct: TRhemTabBar;
    ButtonProductRefresh: TRhemButton;
    ButtonProductExport: TRhemButton;
    ButtonProductColumns: TRhemButton;
    ButtonProductFilter: TRhemButton;
    PagerProduct: TRhemPagination;
    GridProduct: TRhemDataGrid;
    // Categorias
    CardCategories: TCard;
    CategoriesBody: TRhemCard;
    CategoryEditor: TRhemCard;
    FieldCategoryName: TRhemFormField;
    EditCategoryName: TEdit;
    FieldCategoryPosition: TRhemFormField;
    EditCategoryPosition: TEdit;
    CheckCategoryActive: TCheckBox;
    CategoryEditorActions: TRhemCard;
    ButtonCategorySave: TRhemButton;
    ButtonCategoryCancel: TRhemButton;
    CategoryList: TRhemCard;
    CategoryToolbar: TRhemCard;
    SearchCategory: TRhemSearchBox;
    StatusCategory: TRhemTabBar;
    ButtonCategoryRefresh: TRhemButton;
    ButtonCategoryExport: TRhemButton;
    ButtonCategoryColumns: TRhemButton;
    ButtonCategoryFilter: TRhemButton;
    PagerCategory: TRhemPagination;
    GridCategory: TRhemDataGrid;
    // Unidades
    CardUnits: TCard;
    UnitsBody: TRhemCard;
    UnitEditor: TRhemCard;
    FieldUnitCode: TRhemFormField;
    EditUnitCode: TEdit;
    FieldUnitDescription: TRhemFormField;
    EditUnitDescription: TEdit;
    CheckUnitActive: TCheckBox;
    UnitEditorActions: TRhemCard;
    ButtonUnitSave: TRhemButton;
    ButtonUnitCancel: TRhemButton;
    UnitList: TRhemCard;
    UnitToolbar: TRhemCard;
    SearchUnit: TRhemSearchBox;
    StatusUnit: TRhemTabBar;
    ButtonUnitRefresh: TRhemButton;
    ButtonUnitExport: TRhemButton;
    ButtonUnitColumns: TRhemButton;
    ButtonUnitFilter: TRhemButton;
    PagerUnit: TRhemPagination;
    GridUnit: TRhemDataGrid;
    // Disponibilidade
    CardOptions: TCard;
    OptionsEditor: TOptionsFrame;
    CardAvailability: TCard;
    AvailabilityBody: TRhemCard;
    AvailabilityEditor: TRhemCard;
    FieldAvailabilityProduct: TRhemFormField;
    ComboAvailabilityProduct: TComboBox;
    CheckAvailabilityAvailable: TCheckBox;
    CheckAvailabilityActive: TCheckBox;
    AvailabilityEditorActions: TRhemCard;
    ButtonAvailabilitySave: TRhemButton;
    ButtonAvailabilityCancel: TRhemButton;
    AvailabilityList: TRhemCard;
    AvailabilityToolbar: TRhemCard;
    SearchAvailability: TRhemSearchBox;
    StatusAvailability: TRhemTabBar;
    ButtonAvailabilityRefresh: TRhemButton;
    ButtonAvailabilityExport: TRhemButton;
    ButtonAvailabilityColumns: TRhemButton;
    ButtonAvailabilityFilter: TRhemButton;
    PagerAvailability: TRhemPagination;
    GridAvailability: TRhemDataGrid;
    // Menus de ações por registro
    PopupProductActions: TPopupMenu;
    MenuProductEdit: TMenuItem;
    MenuProductDeactivate: TMenuItem;
    MenuProductActivate: TMenuItem;
    PopupCategoryActions: TPopupMenu;
    MenuCategoryEdit: TMenuItem;
    MenuCategoryDeactivate: TMenuItem;
    MenuCategoryActivate: TMenuItem;
    PopupUnitActions: TPopupMenu;
    MenuUnitEdit: TMenuItem;
    MenuUnitDeactivate: TMenuItem;
    MenuUnitActivate: TMenuItem;
    PopupAvailabilityActions: TPopupMenu;
    MenuAvailabilityEdit: TMenuItem;
    MenuAvailabilityDeactivate: TMenuItem;
    MenuAvailabilityActivate: TMenuItem;
    procedure ButtonHeaderNewClick(Sender: TObject);
    procedure ButtonSaveClick(Sender: TObject);
    procedure ButtonCancelClick(Sender: TObject);
    procedure ButtonRefreshClick(Sender: TObject);
    procedure ButtonExportClick(Sender: TObject);
    procedure ButtonColumnsClick(Sender: TObject);
    procedure ButtonFilterClick(Sender: TObject);
    procedure MenuEditClick(Sender: TObject);
    procedure MenuDeactivateClick(Sender: TObject);
    procedure MenuDeleteClick(Sender: TObject);
    procedure MenuActivateClick(Sender: TObject);
    procedure GridRowActivate(Sender: TObject; ARow: TJSONObject);
    procedure GridLookupText(Sender: TObject; ARow: TJSONObject; AColumn: TRhemGridColumn; var AText: string);
    procedure GridProductImage(Sender: TObject; ARow: TJSONObject; AColumn: TRhemGridColumn; var AGraphic: TGraphic);
    procedure TabsMainChange(Sender: TObject);
    procedure PickerProductImageSelected(Sender: TObject; const AImage: TRhemPreparedImage);
    procedure PickerProductRemove(Sender: TObject);
    procedure PickerProductValidationError(Sender: TObject; const AMessage: string);
    procedure EditorChanged(Sender: TObject);
  private
    FSession: TDesktopSession;
    FScreen: TCrudScreen;
    FLookups: TLookups;
    FLookupRunner, FImageRunner, FThumbRunner: TApiRunner;
    FCategories, FUnits, FProducts, FAvailability: TGridCrudController;
    FNames: TDictionary<string, string>;
    FThumbs: TObjectDictionary<string, TGraphic>;
    FNoImage: TDictionary<string, Boolean>;
    FImageId, FPendingImage: string;
    function CompanyPath(const ARoute: string): string;
    function EstablishmentPath(const ARoute: string): string;
    procedure ShowStatus(AText: string);
    procedure LoadLookups;
    procedure LoadProductImage(const AProductId: string);
    procedure LoadThumbnails;
    procedure StoreThumbnail(const AProductId: string; const ABytes: TBytes);
    procedure UpdateMetrics;
    procedure ApplyCategoryCounts;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure AttachSession(ASession: TDesktopSession);
    procedure SessionChanged;
    // Atalho do dashboard: abre a aba e inicia um novo registro.
    procedure StartNewProduct;
  end;

implementation

{$R *.dfm}

uses
  System.Math, Winapi.Windows;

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

constructor TCatalogFrame.Create(AOwner: TComponent);
begin
  inherited;
  FLookups := TLookups.Create(Self);
  FLookupRunner := TApiRunner.Create(Self);
  FImageRunner := TApiRunner.Create(Self);
  FThumbRunner := TApiRunner.Create(Self);
  FNames := TDictionary<string, string>.Create;
  FThumbs := TObjectDictionary<string, TGraphic>.Create([doOwnsValues]);
  FNoImage := TDictionary<string, Boolean>.Create;
  FScreen := TCrudScreen.Create(Self);
  FScreen.Tabs := TabsMain; FScreen.HeaderNew := ButtonHeaderNew; FScreen.OnStatus := ShowStatus;

  // Aba 0: produtos (editor com imagem, visível durante a edição)
  FProducts := NewController(Self, GridProduct, ProductEditor, ButtonProductSave, ButtonProductCancel,
    'Novo produto', 'Dados do produto');
  FProducts.OnEditorState := function: string begin Result := (CaptureEditorState([EditProductCode, EditProductDescription, CheckProductActive, CheckProductPreparation]) + #0 + FLookups.SelectedId(ComboProductCategory) + #0 + FLookups.SelectedId(ComboProductUnit)); end;
  FProducts.EditorAutoHide := True;
  FProducts.OnPath := function: string begin Result := CompanyPath('products'); end;
  FProducts.OnClear := procedure
    begin
      EditProductCode.Clear; EditProductDescription.Clear;
      ComboProductCategory.ItemIndex := -1; ComboProductUnit.ItemIndex := -1;
      CheckProductActive.Checked := True;
      CheckProductPreparation.Checked := False;
      FieldProductDescription.ErrorText := ''; FieldProductCode.ErrorText := '';
      FieldProductCategory.ErrorText := ''; FieldProductUnit.ErrorText := '';
      FImageId := '';
      PickerProduct.ReadOnly := True;
      PickerProduct.EmptyText := 'Salve o produto para adicionar a imagem.';
      PickerProduct.ClearImage('');
    end;
  FProducts.OnLoad := procedure(ARow: TJSONObject)
    begin
      EditProductCode.Text := JsonText(ARow, 'code');
      EditProductDescription.Text := JsonText(ARow, 'description');
      FLookups.Select(ComboProductCategory, JsonText(ARow, 'category_id'));
      FLookups.Select(ComboProductUnit, JsonText(ARow, 'unit_id'));
      CheckProductActive.Checked := JsonBool(ARow, 'active');
      CheckProductPreparation.Checked := JsonBool(ARow, 'requires_preparation');
      FieldProductDescription.ErrorText := ''; FieldProductCode.ErrorText := '';
      FieldProductCategory.ErrorText := ''; FieldProductUnit.ErrorText := '';
      PickerProduct.ReadOnly := False;
      PickerProduct.EmptyText := 'Arraste uma imagem ou clique para selecionar';
      LoadProductImage(JsonText(ARow, 'id'));
    end;
  FProducts.OnBuild := function: TJSONObject
    begin
      FieldProductDescription.ErrorText := ''; FieldProductCode.ErrorText := '';
      FieldProductCategory.ErrorText := ''; FieldProductUnit.ErrorText := '';
      if Trim(EditProductDescription.Text) = '' then FieldProductDescription.ErrorText := 'Informe a descrição.';
      if Trim(EditProductCode.Text) = '' then FieldProductCode.ErrorText := 'Informe o código.';
      if FLookups.SelectedId(ComboProductCategory) = '' then FieldProductCategory.ErrorText := 'Selecione a categoria.';
      if FLookups.SelectedId(ComboProductUnit) = '' then FieldProductUnit.ErrorText := 'Selecione a unidade.';
      if (FieldProductDescription.ErrorText <> '') or (FieldProductCode.ErrorText <> '') or
        (FieldProductCategory.ErrorText <> '') or (FieldProductUnit.ErrorText <> '') then
        raise EInputError.Create('Revise os campos destacados.');
      Result := TJSONObject.Create
        .AddPair('code', Trim(EditProductCode.Text))
        .AddPair('description', Trim(EditProductDescription.Text))
        .AddPair('category_id', FLookups.SelectedId(ComboProductCategory))
        .AddPair('unit_id', FLookups.SelectedId(ComboProductUnit))
        .AddPair('requires_preparation', TJSONBool.Create(CheckProductPreparation.Checked));
      Result.AddPair('active', TJSONBool.Create(CheckProductActive.Checked or FProducts.IsNew));
    end;
  FProducts.OnSaved := procedure begin LoadLookups; end;
  FProducts.OnRowsLoaded := procedure begin UpdateMetrics; LoadThumbnails; end;
  FScreen.AddView(4, procedure begin OptionsEditor.RefreshClick(nil); end);
  FScreen.Add(0, FProducts, 'Novo produto', EditProductDescription);

  // Aba 1: categorias
  FCategories := NewController(Self, GridCategory, CategoryEditor, ButtonCategorySave, ButtonCategoryCancel,
    'Nova categoria', 'Dados da categoria');
  FCategories.OnEditorState := function: string begin Result := CaptureEditorState([EditCategoryName, EditCategoryPosition, CheckCategoryActive]); end;
  FCategories.OnPath := function: string begin Result := CompanyPath('categories'); end;
  FCategories.OnClear := procedure
    begin
      EditCategoryName.Clear; EditCategoryPosition.Text := '0'; CheckCategoryActive.Checked := True;
      FieldCategoryName.ErrorText := '';
    end;
  FCategories.OnLoad := procedure(ARow: TJSONObject)
    begin
      EditCategoryName.Text := JsonText(ARow, 'name');
      EditCategoryPosition.Text := JsonText(ARow, 'position');
      CheckCategoryActive.Checked := JsonBool(ARow, 'active');
      FieldCategoryName.ErrorText := '';
    end;
  FCategories.OnBuild := function: TJSONObject
    begin
      if Trim(EditCategoryName.Text) = '' then
      begin
        FieldCategoryName.ErrorText := 'Informe o nome da categoria.';
        raise EInputError.Create('Informe o nome da categoria.');
      end;
      FieldCategoryName.ErrorText := '';
      Result := TJSONObject.Create
        .AddPair('name', Trim(EditCategoryName.Text))
        .AddPair('position', TJSONNumber.Create(RequirePosition(EditCategoryPosition)))
        .AddPair('active', TJSONBool.Create(CheckCategoryActive.Checked or FCategories.IsNew));
    end;
  FCategories.OnSaved := procedure begin LoadLookups; end;
  FCategories.OnRowsLoaded := procedure begin ApplyCategoryCounts; end;
  FScreen.Add(1, FCategories, 'Nova categoria', EditCategoryName);

  // Aba 2: unidades de medida
  FUnits := NewController(Self, GridUnit, UnitEditor, ButtonUnitSave, ButtonUnitCancel,
    'Nova unidade', 'Dados da unidade');
  FUnits.OnEditorState := function: string begin Result := CaptureEditorState([EditUnitCode, EditUnitDescription, CheckUnitActive]); end;
  FUnits.OnPath := function: string begin Result := CompanyPath('units'); end;
  FUnits.OnClear := procedure
    begin
      EditUnitCode.Clear; EditUnitDescription.Clear; CheckUnitActive.Checked := True;
      FieldUnitCode.ErrorText := ''; FieldUnitDescription.ErrorText := '';
    end;
  FUnits.OnLoad := procedure(ARow: TJSONObject)
    begin
      EditUnitCode.Text := JsonText(ARow, 'code');
      EditUnitDescription.Text := JsonText(ARow, 'description');
      CheckUnitActive.Checked := JsonBool(ARow, 'active');
      FieldUnitCode.ErrorText := ''; FieldUnitDescription.ErrorText := '';
    end;
  FUnits.OnBuild := function: TJSONObject
    begin
      FieldUnitCode.ErrorText := ''; FieldUnitDescription.ErrorText := '';
      if Trim(EditUnitCode.Text) = '' then FieldUnitCode.ErrorText := 'Informe o código.';
      if Trim(EditUnitDescription.Text) = '' then FieldUnitDescription.ErrorText := 'Informe a descrição.';
      if (FieldUnitCode.ErrorText <> '') or (FieldUnitDescription.ErrorText <> '') then
        raise EInputError.Create('Informe código e descrição da unidade.');
      Result := TJSONObject.Create
        .AddPair('code', Trim(EditUnitCode.Text))
        .AddPair('description', Trim(EditUnitDescription.Text))
        .AddPair('active', TJSONBool.Create(CheckUnitActive.Checked or FUnits.IsNew));
    end;
  FUnits.OnSaved := procedure begin LoadLookups; end;
  FScreen.Add(2, FUnits, 'Nova unidade', EditUnitCode);

  // Aba 3: disponibilidade do produto no estabelecimento selecionado
  FAvailability := NewController(Self, GridAvailability, AvailabilityEditor, ButtonAvailabilitySave,
    ButtonAvailabilityCancel, 'Nova disponibilidade', 'Disponibilidade no estabelecimento');
  FAvailability.OnEditorState := function: string begin Result := (CaptureEditorState([CheckAvailabilityActive, CheckAvailabilityAvailable]) + #0 + FLookups.SelectedId(ComboAvailabilityProduct)); end;
  FAvailability.OnPath := function: string begin Result := EstablishmentPath('product-availability'); end;
  FAvailability.OnClear := procedure
    begin
      ComboAvailabilityProduct.ItemIndex := -1; CheckAvailabilityAvailable.Checked := False;
      CheckAvailabilityActive.Checked := True; FieldAvailabilityProduct.ErrorText := '';
    end;
  FAvailability.OnLoad := procedure(ARow: TJSONObject)
    begin
      FLookups.Select(ComboAvailabilityProduct, JsonText(ARow, 'product_id'));
      CheckAvailabilityAvailable.Checked := JsonBool(ARow, 'available');
      CheckAvailabilityActive.Checked := JsonBool(ARow, 'active');
      FieldAvailabilityProduct.ErrorText := '';
    end;
  FAvailability.OnBuild := function: TJSONObject
    begin
      if FLookups.SelectedId(ComboAvailabilityProduct) = '' then
      begin
        FieldAvailabilityProduct.ErrorText := 'Selecione o produto.';
        raise EInputError.Create('Selecione o produto.');
      end;
      FieldAvailabilityProduct.ErrorText := '';
      Result := TJSONObject.Create
        .AddPair('product_id', FLookups.SelectedId(ComboAvailabilityProduct))
        .AddPair('available', TJSONBool.Create(CheckAvailabilityAvailable.Checked))
        .AddPair('active', TJSONBool.Create(CheckAvailabilityActive.Checked or FAvailability.IsNew));
    end;
  FScreen.Add(3, FAvailability, 'Nova disponibilidade', ComboAvailabilityProduct);
end;

destructor TCatalogFrame.Destroy;
begin
  FNames.Free;
  FThumbs.Free;
  FNoImage.Free;
  inherited;
end;

function TCatalogFrame.CompanyPath(const ARoute: string): string;
begin
  Result := '';
  if (FSession <> nil) and (FSession.CompanyId <> '') then
    Result := '/v1/companies/' + FSession.CompanyId + '/' + ARoute;
end;

function TCatalogFrame.EstablishmentPath(const ARoute: string): string;
begin
  Result := '';
  if (FSession <> nil) and (FSession.EstablishmentId <> '') then
    Result := '/v1/establishments/' + FSession.EstablishmentId + '/' + ARoute;
end;

procedure TCatalogFrame.ShowStatus(AText: string);
begin
  LabelMessage.Caption := AText;
end;

procedure TCatalogFrame.AttachSession(ASession: TDesktopSession);
begin
  FSession := ASession;
  OptionsEditor.AttachSession(ASession);
  FCategories.Session := ASession; FUnits.Session := ASession;
  FProducts.Session := ASession; FAvailability.Session := ASession;
end;

procedure TCatalogFrame.SessionChanged;
begin
  OptionsEditor.SessionChanged;
  FThumbs.Clear; FNoImage.Clear;
  LoadLookups;
end;

procedure TCatalogFrame.LoadLookups;
var Token, Base: string; Client: TApiClient;
begin
  Base := CompanyPath('');
  if (FSession = nil) or (FSession.Token = '') or (Base = '') then
  begin
    FScreen.ClearAll;
    if (FSession = nil) or (FSession.Token = '') then ShowStatus('Entre no sistema para consultar os cadastros.')
    else ShowStatus('Selecione a empresa no cabeçalho.');
    Exit;
  end;
  Token := FSession.Token; Client := FSession.Client;
  FLookupRunner.Run(
    function: TJSONValue
    var Data: TJSONObject;
    begin
      Data := TJSONObject.Create;
      try
        Data.AddPair('categories', Client.Get(Token, Base + 'categories?page_size=100'));
        Data.AddPair('units', Client.Get(Token, Base + 'units?page_size=100'));
        Data.AddPair('products', Client.Get(Token, Base + 'products?page_size=100'));
      except
        Data.Free; raise;
      end;
      Result := Data;
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var Data: TJSONObject; Item: TJSONValue; Key: string;
    begin
      if AError <> '' then begin ShowStatus(AError); Exit; end;
      Data := TJSONObject(AResult);
      FLookups.Fill(ComboProductCategory, (Data.GetValue('categories') as TJSONObject).GetValue('data') as TJSONArray, ['name']);
      FLookups.Fill(ComboProductUnit, (Data.GetValue('units') as TJSONObject).GetValue('data') as TJSONArray, ['code', 'description']);
      FLookups.Fill(ComboAvailabilityProduct, (Data.GetValue('products') as TJSONObject).GetValue('data') as TJSONArray, ['code', 'description']);
      // Nomes para as colunas de referência (categoria, unidade e produto) dos grids.
      FNames.Clear;
      for Key in ['categories', 'units', 'products'] do
        for Item in (Data.GetValue(Key) as TJSONObject).GetValue('data') as TJSONArray do
          if Key = 'categories' then FNames.AddOrSetValue(JsonText(Item as TJSONObject, 'id'), JsonText(Item as TJSONObject, 'name'))
          else if Key = 'units' then FNames.AddOrSetValue(JsonText(Item as TJSONObject, 'id'), JsonText(Item as TJSONObject, 'description'))
          else FNames.AddOrSetValue(JsonText(Item as TJSONObject, 'id'),
            JsonText(Item as TJSONObject, 'description') + ' (' + JsonText(Item as TJSONObject, 'code') + ')');
      MetricCategories.Title := IntToStr(((Data.GetValue('categories') as TJSONObject).GetValue('data') as TJSONArray).Count);
      FScreen.TabChanged;
    end);
end;

procedure TCatalogFrame.UpdateMetrics;
var Row: TJSONObject; Active, WithImage: Integer;
begin
  Active := 0; WithImage := 0;
  for Row in GridProduct.Model.Rows do
  begin
    if JsonBool(Row, 'active') then Inc(Active);
    if FThumbs.ContainsKey(JsonText(Row, 'id')) then Inc(WithImage);
  end;
  MetricProducts.Title := IntToStr(GridProduct.Model.TotalCount);
  MetricActiveProducts.Title := IntToStr(Active);
  MetricImages.Title := IntToStr(WithImage);
end;

procedure TCatalogFrame.ApplyCategoryCounts;
var Row, Product: TJSONObject; Counts: TDictionary<string, Integer>; Count: Integer; Id: string;
begin
  // Coluna calculada "Produtos" (ordenável) a partir da lista de produtos já carregada.
  Counts := TDictionary<string, Integer>.Create;
  try
    for Product in GridProduct.Model.Rows do
    begin
      Id := JsonText(Product, 'category_id');
      if not Counts.TryGetValue(Id, Count) then Count := 0;
      Counts.AddOrSetValue(Id, Count + 1);
    end;
    for Row in GridCategory.Model.Rows do
    begin
      if not Counts.TryGetValue(JsonText(Row, 'id'), Count) then Count := 0;
      Row.RemovePair('product_count').Free;
      Row.AddPair('product_count', TJSONNumber.Create(Count));
    end;
  finally
    Counts.Free;
  end;
  GridCategory.Rebuild;
end;

procedure TCatalogFrame.GridLookupText(Sender: TObject; ARow: TJSONObject; AColumn: TRhemGridColumn; var AText: string);
begin
  if (AColumn.FieldName = 'category_id') or (AColumn.FieldName = 'unit_id') or (AColumn.FieldName = 'product_id') then
    if not FNames.TryGetValue(JsonText(ARow, AColumn.FieldName), AText) then AText := ''
  else if AColumn.FieldName = 'requires_preparation' then
  begin
    if JsonBool(ARow, 'requires_preparation') then AText := 'Sim'
    else AText := 'N' + #227 + 'o';
  end;
end;

procedure TCatalogFrame.GridProductImage(Sender: TObject; ARow: TJSONObject; AColumn: TRhemGridColumn;
  var AGraphic: TGraphic);
begin
  if not FThumbs.TryGetValue(JsonText(ARow, 'id'), AGraphic) then AGraphic := nil;
end;

procedure TCatalogFrame.StoreThumbnail(const AProductId: string; const ABytes: TBytes);
var Source, Scaled: TWICImage; Stream: TBytesStream; Thumb: Vcl.Graphics.TBitmap; Side, W, H: Integer; Scale: Double;
begin
  // Miniatura quadrada (recorte central) para a coluna de imagem do grid.
  Side := MulDiv(72, CurrentPPI, 96);
  Source := TWICImage.Create;
  Stream := TBytesStream.Create(ABytes);
  Scaled := nil;
  try
    try
      Source.LoadFromStream(Stream);
    except
      on E: Exception do Exit; // conteúdo validado pela API; sem miniatura se o Windows não decodificar
    end;
    Scale := Max(Side / Source.Width, Side / Source.Height);
    W := Max(1, Round(Source.Width * Scale)); H := Max(1, Round(Source.Height * Scale));
    Scaled := Source.CreateScaledCopy(W, H, wipmHighQualityCubic);
    Thumb := Vcl.Graphics.TBitmap.Create;
    Thumb.SetSize(Side, Side);
    Thumb.Canvas.Draw((Side - W) div 2, (Side - H) div 2, Scaled);
    FThumbs.AddOrSetValue(AProductId, Thumb);
    FNoImage.Remove(AProductId);
  finally
    Scaled.Free;
    Stream.Free;
    Source.Free;
  end;
end;

procedure TCatalogFrame.LoadThumbnails;
var Ids: TArray<string>; Row: TJSONObject; Token, Base: string; Client: TApiClient;
begin
  if (FSession = nil) or (FSession.Token = '') then Exit;
  Ids := [];
  for Row in GridProduct.Model.Rows do
    if not FThumbs.ContainsKey(JsonText(Row, 'id')) and not FNoImage.ContainsKey(JsonText(Row, 'id')) then
      Ids := Ids + [JsonText(Row, 'id')];
  if Length(Ids) = 0 then Exit;
  Token := FSession.Token; Client := FSession.Client; Base := CompanyPath('');
  // Uma chamada por produto em segundo plano; bytes trafegam em base64 até a thread da tela.
  FThumbRunner.Run(
    function: TJSONValue
    var Result_: TJSONObject; Id: string; List: TJSONObject; Items: TJSONArray;
    begin
      Result_ := TJSONObject.Create;
      try
        for Id in Ids do
        begin
          List := Client.Get(Token, Base + 'products/' + Id + '/images');
          try
            Items := List.GetValue('data') as TJSONArray;
            if Items.Count = 0 then Result_.AddPair(Id, TJSONNull.Create)
            else Result_.AddPair(Id, EncodeBase64(Client.GetBytes(Token,
              Base + 'product-images/' + JsonText(Items.Items[0] as TJSONObject, 'id') + '/content')));
          finally
            List.Free;
          end;
        end;
      except
        Result_.Free; raise;
      end;
      Result := Result_;
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var Pair: TJSONPair;
    begin
      if AError <> '' then begin ShowStatus('Miniaturas não carregadas: ' + AError); Exit; end;
      for Pair in TJSONObject(AResult) do
        if Pair.JsonValue is TJSONNull then FNoImage.AddOrSetValue(Pair.JsonString.Value, True)
        else StoreThumbnail(Pair.JsonString.Value, DecodeBase64(Pair.JsonValue.Value));
      GridProduct.Invalidate;
      UpdateMetrics;
    end);
end;

procedure TCatalogFrame.LoadProductImage(const AProductId: string);
var Token, Base: string; Client: TApiClient;
begin
  FImageId := '';
  PickerProduct.ClearImage('');
  PickerProduct.SetBusy('Carregando imagem...');
  Token := FSession.Token; Client := FSession.Client; Base := CompanyPath('');
  if FImageRunner.Busy then
  begin
    FPendingImage := AProductId; // carrega depois da operação atual (troca rápida de seleção)
    Exit;
  end;
  if not FImageRunner.Run(
    function: TJSONValue
    var List: TJSONObject; Items: TJSONArray; First: TJSONObject;
    begin
      List := Client.Get(Token, Base + 'products/' + AProductId + '/images');
      try
        Items := List.GetValue('data') as TJSONArray;
        if Items.Count > 0 then
        begin
          First := Items.Items[0] as TJSONObject;
          First.AddPair('content_base64', EncodeBase64(Client.GetBytes(Token,
            Base + 'product-images/' + JsonText(First, 'id') + '/content')));
        end;
      except
        List.Free; raise;
      end;
      Result := List;
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var Items: TJSONArray; First: TJSONObject; Bytes: TBytes; Pending: string;
    begin
      Pending := FPendingImage; FPendingImage := '';
      if (Pending <> '') and (Pending = FProducts.CurrentId) and (Pending <> AProductId) then
      begin
        TThread.ForceQueue(nil, procedure begin if FProducts.CurrentId = Pending then LoadProductImage(Pending); end);
        Exit;
      end;
      if FProducts.CurrentId <> AProductId then Exit; // outro produto foi selecionado nesse meio-tempo
      if AError <> '' then begin PickerProduct.ClearImage(AError); Exit; end;
      Items := TJSONObject(AResult).GetValue('data') as TJSONArray;
      if Items.Count = 0 then
      begin
        PickerProduct.ClearImage('Sem imagem cadastrada.');
        Exit;
      end;
      First := Items.Items[0] as TJSONObject;
      Bytes := DecodeBase64(JsonText(First, 'content_base64'));
      FImageId := JsonText(First, 'id');
      PickerProduct.LoadFromBytes(Bytes, Format('%d x %d px · %d KB', [JsonInt(First, 'width'),
        JsonInt(First, 'height'), (JsonInt(First, 'byte_size') + 1023) div 1024]));
      StoreThumbnail(AProductId, Bytes);
      GridProduct.Invalidate;
    end) then
    PickerProduct.SetBusy('Aguarde a operação em andamento.');
end;

procedure TCatalogFrame.PickerProductImageSelected(Sender: TObject; const AImage: TRhemPreparedImage);
var Body, Token, Path, ProductId, Previous, Base: string; Client: TApiClient; Json: TJSONObject;
begin
  if FProducts.IsNew then Exit;
  Json := TJSONObject.Create.AddPair('media_type', AImage.MediaType).AddPair('data_base64', EncodeBase64(AImage.Bytes));
  try Body := Json.ToJSON; finally Json.Free; end;
  Token := FSession.Token; Client := FSession.Client; ProductId := FProducts.CurrentId;
  Base := CompanyPath('');
  Path := Base + 'products/' + ProductId + '/images';
  Previous := FImageId;
  PickerProduct.SetBusy('Enviando imagem...');
  if not FImageRunner.Run(
    function: TJSONValue
    begin
      Result := Client.Post(Token, Path, Body);
      // Substituição: a nova imagem passa a ser a principal e a anterior é removida pela API.
      if Previous <> '' then Client.Delete(Token, Base + 'product-images/' + Previous);
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then
      begin
        PickerProduct.SetBusy('');
        ShowStatus('Imagem não enviada: ' + AError);
        Exit;
      end;
      if AImage.Resized then
        ShowStatus(Format('Imagem reduzida para %d x %d px e salva pela API.', [AImage.Width, AImage.Height]))
      else ShowStatus('Imagem salva pela API.');
      LoadProductImage(ProductId);
    end) then
    PickerProduct.SetBusy('Aguarde a operação em andamento.');
end;

procedure TCatalogFrame.PickerProductRemove(Sender: TObject);
var Token, Path, ProductId: string; Client: TApiClient;
begin
  if FImageId = '' then Exit;
  Token := FSession.Token; Client := FSession.Client; ProductId := FProducts.CurrentId;
  Path := CompanyPath('product-images/' + FImageId);
  PickerProduct.SetBusy('Removendo imagem...');
  if not FImageRunner.Run(
    function: TJSONValue begin Client.Delete(Token, Path); Result := nil; end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then
      begin
        PickerProduct.SetBusy('');
        ShowStatus('Imagem não removida: ' + AError);
        Exit;
      end;
      FThumbs.Remove(ProductId);
      FNoImage.AddOrSetValue(ProductId, True);
      GridProduct.Invalidate;
      UpdateMetrics;
      ShowStatus('Imagem removida.');
      LoadProductImage(ProductId);
    end) then
    PickerProduct.SetBusy('Aguarde a operação em andamento.');
end;

procedure TCatalogFrame.PickerProductValidationError(Sender: TObject; const AMessage: string);
begin
  ShowStatus('Imagem recusada: ' + AMessage);
end;

procedure TCatalogFrame.TabsMainChange(Sender: TObject);
begin
  FScreen.TabChanged;
end;

procedure TCatalogFrame.ButtonHeaderNewClick(Sender: TObject);
begin
  FScreen.NewRecord;
end;

procedure TCatalogFrame.ButtonSaveClick(Sender: TObject);
begin
  FScreen.Save(Sender);
end;

procedure TCatalogFrame.ButtonCancelClick(Sender: TObject);
begin
  FScreen.Cancel(Sender);
end;

procedure TCatalogFrame.ButtonRefreshClick(Sender: TObject);
begin
  if TComponent(Sender).Tag = 0 then FThumbs.Clear;
  FNoImage.Clear;
  LoadLookups;
end;

procedure TCatalogFrame.ButtonExportClick(Sender: TObject);
begin
  FScreen.ExportList(Sender);
end;

procedure TCatalogFrame.ButtonColumnsClick(Sender: TObject);
begin
  FScreen.Columns(Sender);
end;

procedure TCatalogFrame.ButtonFilterClick(Sender: TObject);
begin
  FScreen.Filter(Sender);
end;

procedure TCatalogFrame.MenuEditClick(Sender: TObject);
begin
  FScreen.Edit(Sender);
end;

procedure TCatalogFrame.MenuDeleteClick(Sender: TObject);
begin
  FScreen.Delete(Sender);
end;

procedure TCatalogFrame.MenuDeactivateClick(Sender: TObject);
begin
  FScreen.Deactivate(Sender);
end;

procedure TCatalogFrame.MenuActivateClick(Sender: TObject);
begin
  FScreen.Activate(Sender);
end;

procedure TCatalogFrame.GridRowActivate(Sender: TObject; ARow: TJSONObject);
begin
  FScreen.Edit(Sender);
end;

procedure TCatalogFrame.StartNewProduct;
begin
  FScreen.StartNew(0);
end;

procedure TCatalogFrame.EditorChanged(Sender: TObject);
begin
  if FProducts <> nil then FProducts.UpdateActions;
  if FCategories <> nil then FCategories.UpdateActions;
  if FUnits <> nil then FUnits.UpdateActions;
  if FAvailability <> nil then FAvailability.UpdateActions;
end;


end.
