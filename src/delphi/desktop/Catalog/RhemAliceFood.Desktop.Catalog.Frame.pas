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
  RhemAliceFood.Desktop.Core.Fields, RhemAliceFood.Desktop.Catalog.Controller,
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
    FController: TCatalogController;
    FCategories, FUnits, FProducts, FAvailability: TGridCrudController;
    FThumbs: TObjectDictionary<string, TGraphic>;
    procedure ShowStatus(AText: string);
    procedure BindController;
    procedure LoadLookups;
    procedure FillLookups(const ACategories, AUnits, AProducts: TJSONArray);
    procedure LoadThumbnails;
    procedure StoreThumbnail(const AProductId: string; const ABytes: TBytes);
    procedure UpdateMetrics;
    procedure ApplyCategoryCounts;
    function ProductForm: TProductForm;
    function BuildProduct: TJSONObject;
    function BuildCategory: TJSONObject;
    function BuildUnit: TJSONObject;
    function BuildAvailability: TJSONObject;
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
  System.Math, Winapi.Windows, RhemAliceFood.Desktop.Core.Tasks, RhemAliceFood.Desktop.Catalog.Gateway;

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
  FThumbs := TObjectDictionary<string, TGraphic>.Create([doOwnsValues]);
  FController := TCatalogController.Create(NewLookupRunner, NewTaskRunner, NewTaskRunner,
    function: ICatalogGateway
    begin
      Result := NewCatalogGateway(FSession);
    end);
  BindController;
  FScreen := TCrudScreen.Create(Self);
  FScreen.Tabs := TabsMain; FScreen.HeaderNew := ButtonHeaderNew; FScreen.OnStatus := ShowStatus;

  // Aba 0: produtos (editor com imagem, visível durante a edição)
  FProducts := NewController(Self, GridProduct, ProductEditor, ButtonProductSave, ButtonProductCancel,
    'Novo produto', 'Dados do produto');
  FProducts.OnEditorState := function: string begin Result := (CaptureEditorState([EditProductCode, EditProductDescription, CheckProductActive, CheckProductPreparation]) + #0 + FLookups.SelectedId(ComboProductCategory) + #0 + FLookups.SelectedId(ComboProductUnit)); end;
  FProducts.EditorAutoHide := True;
  FProducts.OnPath := function: string begin Result := CompanyPath(FSession, 'products'); end;
  FProducts.OnClear := procedure
    begin
      EditProductCode.Clear; EditProductDescription.Clear;
      ComboProductCategory.ItemIndex := -1; ComboProductUnit.ItemIndex := -1;
      CheckProductActive.Checked := True;
      CheckProductPreparation.Checked := False;
      FieldProductDescription.ErrorText := ''; FieldProductCode.ErrorText := '';
      FieldProductCategory.ErrorText := ''; FieldProductUnit.ErrorText := '';
      FController.SelectProduct('');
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
      FController.SelectProduct(JsonText(ARow, 'id'));
      FController.LoadImage;
    end;
  FProducts.OnBuild := function: TJSONObject begin Result := BuildProduct; end;
  FProducts.OnSaved := procedure begin LoadLookups; end;
  FProducts.OnRowsLoaded := procedure begin UpdateMetrics; LoadThumbnails; end;
  FScreen.AddView(4, procedure begin OptionsEditor.RefreshClick(nil); end);
  FScreen.Add(0, FProducts, 'Novo produto', EditProductDescription);

  // Aba 1: categorias
  FCategories := NewController(Self, GridCategory, CategoryEditor, ButtonCategorySave, ButtonCategoryCancel,
    'Nova categoria', 'Dados da categoria');
  FCategories.OnEditorState := function: string begin Result := CaptureEditorState([EditCategoryName, EditCategoryPosition, CheckCategoryActive]); end;
  FCategories.OnPath := function: string begin Result := CompanyPath(FSession, 'categories'); end;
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
  FCategories.OnBuild := function: TJSONObject begin Result := BuildCategory; end;
  FCategories.OnSaved := procedure begin LoadLookups; end;
  FCategories.OnRowsLoaded := procedure begin ApplyCategoryCounts; end;
  FScreen.Add(1, FCategories, 'Nova categoria', EditCategoryName);

  // Aba 2: unidades de medida
  FUnits := NewController(Self, GridUnit, UnitEditor, ButtonUnitSave, ButtonUnitCancel,
    'Nova unidade', 'Dados da unidade');
  FUnits.OnEditorState := function: string begin Result := CaptureEditorState([EditUnitCode, EditUnitDescription, CheckUnitActive]); end;
  FUnits.OnPath := function: string begin Result := CompanyPath(FSession, 'units'); end;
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
  FUnits.OnBuild := function: TJSONObject begin Result := BuildUnit; end;
  FUnits.OnSaved := procedure begin LoadLookups; end;
  FScreen.Add(2, FUnits, 'Nova unidade', EditUnitCode);

  // Aba 3: disponibilidade do produto no estabelecimento selecionado
  FAvailability := NewController(Self, GridAvailability, AvailabilityEditor, ButtonAvailabilitySave,
    ButtonAvailabilityCancel, 'Nova disponibilidade', 'Disponibilidade no estabelecimento');
  FAvailability.OnEditorState := function: string begin Result := (CaptureEditorState([CheckAvailabilityActive, CheckAvailabilityAvailable]) + #0 + FLookups.SelectedId(ComboAvailabilityProduct)); end;
  FAvailability.OnPath := function: string begin Result := EstablishmentPath(FSession, 'product-availability'); end;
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
  FAvailability.OnBuild := function: TJSONObject begin Result := BuildAvailability; end;
  FScreen.Add(3, FAvailability, 'Nova disponibilidade', ComboAvailabilityProduct);
end;

destructor TCatalogFrame.Destroy;
begin
  // O controller espera as chamadas em andamento antes de os controles sumirem.
  FreeAndNil(FController);
  FThumbs.Free;
  inherited;
end;

procedure TCatalogFrame.BindController;
begin
  FController.OnStatus := procedure(AText: string) begin ShowStatus(AText); end;
  FController.OnLookups := procedure(ACategories, AUnits, AProducts: TJSONArray)
    begin
      FillLookups(ACategories, AUnits, AProducts);
    end;
  FController.OnImageLoading := procedure(AText: string) begin PickerProduct.SetBusy(AText); end;
  FController.OnImageEmpty := procedure(AText: string) begin PickerProduct.ClearImage(AText); end;
  FController.OnImage := procedure(AProductId: string; ABytes: TBytes; ACaption: string)
    begin
      PickerProduct.LoadFromBytes(ABytes, ACaption);
      StoreThumbnail(AProductId, ABytes);
      GridProduct.Invalidate;
    end;
  FController.OnThumbnail := procedure(AProductId: string; ABytes: TBytes)
    begin
      if ABytes = nil then FThumbs.Remove(AProductId)
      else StoreThumbnail(AProductId, ABytes);
    end;
  FController.OnThumbnailsLoaded := procedure
    begin
      GridProduct.Invalidate;
      UpdateMetrics;
    end;
end;

function TCatalogFrame.ProductForm: TProductForm;
begin
  Result.Code := EditProductCode.Text;
  Result.Description := EditProductDescription.Text;
  Result.CategoryId := FLookups.SelectedId(ComboProductCategory);
  Result.UnitId := FLookups.SelectedId(ComboProductUnit);
  Result.RequiresPreparation := CheckProductPreparation.Checked;
  Result.Active := CheckProductActive.Checked;
end;

function TCatalogFrame.BuildProduct: TJSONObject;
begin
  FieldProductDescription.ErrorText := ''; FieldProductCode.ErrorText := '';
  FieldProductCategory.ErrorText := ''; FieldProductUnit.ErrorText := '';
  try
    Result := FController.ProductBody(ProductForm, FProducts.IsNew);
  except
    on E: EFieldError do
    begin
      FieldProductDescription.ErrorText := E.HintFor('description');
      FieldProductCode.ErrorText := E.HintFor('code');
      FieldProductCategory.ErrorText := E.HintFor('category');
      FieldProductUnit.ErrorText := E.HintFor('unit');
      raise EInputError.Create(E.Message);
    end;
  end;
end;

function TCatalogFrame.BuildCategory: TJSONObject;
var Form: TCategoryForm;
begin
  Form.Name := EditCategoryName.Text;
  Form.Position := EditCategoryPosition.Text;
  Form.Active := CheckCategoryActive.Checked;
  FieldCategoryName.ErrorText := '';
  try
    Result := FController.CategoryBody(Form, FCategories.IsNew);
  except
    on E: EFieldError do
    begin
      FieldCategoryName.ErrorText := E.HintFor('name');
      raise EInputError.Create(E.Message);
    end;
  end;
end;

function TCatalogFrame.BuildUnit: TJSONObject;
var Form: TUnitForm;
begin
  Form.Code := EditUnitCode.Text;
  Form.Description := EditUnitDescription.Text;
  Form.Active := CheckUnitActive.Checked;
  FieldUnitCode.ErrorText := ''; FieldUnitDescription.ErrorText := '';
  try
    Result := FController.UnitBody(Form, FUnits.IsNew);
  except
    on E: EFieldError do
    begin
      FieldUnitCode.ErrorText := E.HintFor('code');
      FieldUnitDescription.ErrorText := E.HintFor('description');
      raise EInputError.Create(E.Message);
    end;
  end;
end;

function TCatalogFrame.BuildAvailability: TJSONObject;
var Form: TAvailabilityForm;
begin
  Form.ProductId := FLookups.SelectedId(ComboAvailabilityProduct);
  Form.Available := CheckAvailabilityAvailable.Checked;
  Form.Active := CheckAvailabilityActive.Checked;
  FieldAvailabilityProduct.ErrorText := '';
  try
    Result := FController.AvailabilityBody(Form, FAvailability.IsNew);
  except
    on E: EFieldError do
    begin
      FieldAvailabilityProduct.ErrorText := E.HintFor('product');
      raise EInputError.Create(E.Message);
    end;
  end;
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
  FThumbs.Clear;
  FController.ForgetImages(True);
  LoadLookups;
end;

procedure TCatalogFrame.LoadLookups;
begin
  if (FSession = nil) or (FSession.Token = '') or (FSession.CompanyId = '') then
  begin
    FScreen.ClearAll;
    if (FSession = nil) or (FSession.Token = '') then ShowStatus('Entre no sistema para consultar os cadastros.')
    else ShowStatus('Selecione a empresa no cabeçalho.');
    Exit;
  end;
  FController.LoadLookups;
end;

procedure TCatalogFrame.FillLookups(const ACategories, AUnits, AProducts: TJSONArray);
begin
  FLookups.Fill(ComboProductCategory, ACategories, ['name']);
  FLookups.Fill(ComboProductUnit, AUnits, ['code', 'description']);
  FLookups.Fill(ComboAvailabilityProduct, AProducts, ['code', 'description']);
  MetricCategories.Title := IntToStr(ACategories.Count);
  FScreen.TabChanged;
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
begin
  // Coluna calculada "Produtos" (ordenável) a partir da lista de produtos já carregada.
  FController.CountProducts(GridCategory.Model.Rows.ToArray, GridProduct.Model.Rows.ToArray);
  GridCategory.Rebuild;
end;

procedure TCatalogFrame.GridLookupText(Sender: TObject; ARow: TJSONObject; AColumn: TRhemGridColumn; var AText: string);
begin
  if (AColumn.FieldName = 'category_id') or (AColumn.FieldName = 'unit_id') or (AColumn.FieldName = 'product_id') then
    AText := FController.NameOf(JsonText(ARow, AColumn.FieldName))
  else if AColumn.FieldName = 'requires_preparation' then
  begin
    if JsonBool(ARow, 'requires_preparation') then AText := 'Sim'
    else AText := 'Não';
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
  finally
    Scaled.Free;
    Stream.Free;
    Source.Free;
  end;
end;

procedure TCatalogFrame.LoadThumbnails;
var Ids: TArray<string>; Row: TJSONObject;
begin
  Ids := [];
  for Row in GridProduct.Model.Rows do
    Ids := Ids + [JsonText(Row, 'id')];
  FController.LoadThumbnails(Ids);
end;

procedure TCatalogFrame.PickerProductImageSelected(Sender: TObject; const AImage: TRhemPreparedImage);
var Done: string;
begin
  if FProducts.IsNew then Exit;
  if AImage.Resized then
    Done := Format('Imagem reduzida para %d x %d px e já salva. Não é preciso clicar em Salvar; Cancelar fecha a edição.',
      [AImage.Width, AImage.Height])
  else Done := 'Imagem já salva. Não é preciso clicar em Salvar; Cancelar fecha a edição.';
  FController.ReplaceImage(AImage.MediaType, AImage.Bytes, Done);
end;

procedure TCatalogFrame.PickerProductRemove(Sender: TObject);
begin
  FController.RemoveImage;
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
  FController.ForgetImages(TComponent(Sender).Tag = 0);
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
