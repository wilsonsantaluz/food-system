unit RhemAliceFood.Desktop.Catalog;

// Tela "Catálogo": categorias, unidades e produtos (da empresa selecionada) e
// disponibilidade por estabelecimento. Layout no .dfm; cada aba usa um TCrudController.
// A imagem do produto é enviada à API (que valida o conteúdo) e exibida com TWICImage.

interface

uses
  System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Dialogs, RhemAliceFood.Desktop.Api, RhemAliceFood.Desktop.Crud;

type
  TCatalogFrame = class(TFrame, IDesktopPage)
    ImageProduct: TImage;
    ButtonImageAdd: TButton;
    ButtonImageRemove: TButton;
    LabelImageInfo: TLabel;
    GroupBoxImages: TGroupBox;
    OpenDialogImage: TOpenDialog;
    ButtonCategoryNew: TButton;
    ButtonCategorySave: TButton;
    ButtonCategoryCancel: TButton;
    ButtonCategoryRefresh: TButton;
    EditCategorySearch: TEdit;
    CheckCategoryActiveOnly: TCheckBox;
    PanelCategoryToolbar: TPanel;
    LabelEditCategoryName: TLabel;
    EditCategoryName: TEdit;
    LabelEditCategoryPosition: TLabel;
    EditCategoryPosition: TEdit;
    CheckCategoryActive: TCheckBox;
    GroupBoxCategoryEditor: TGroupBox;
    ListViewCategory: TListView;
    TabCategory: TTabSheet;
    ButtonUnitNew: TButton;
    ButtonUnitSave: TButton;
    ButtonUnitCancel: TButton;
    ButtonUnitRefresh: TButton;
    EditUnitSearch: TEdit;
    CheckUnitActiveOnly: TCheckBox;
    PanelUnitToolbar: TPanel;
    LabelEditUnitCode: TLabel;
    EditUnitCode: TEdit;
    LabelEditUnitDescription: TLabel;
    EditUnitDescription: TEdit;
    CheckUnitActive: TCheckBox;
    GroupBoxUnitEditor: TGroupBox;
    ListViewUnit: TListView;
    TabUnit: TTabSheet;
    ButtonProductNew: TButton;
    ButtonProductSave: TButton;
    ButtonProductCancel: TButton;
    ButtonProductRefresh: TButton;
    EditProductSearch: TEdit;
    CheckProductActiveOnly: TCheckBox;
    PanelProductToolbar: TPanel;
    LabelEditProductCode: TLabel;
    EditProductCode: TEdit;
    LabelEditProductDescription: TLabel;
    EditProductDescription: TEdit;
    LabelComboProductCategory: TLabel;
    ComboProductCategory: TComboBox;
    LabelComboProductUnit: TLabel;
    ComboProductUnit: TComboBox;
    CheckProductActive: TCheckBox;
    GroupBoxProductEditor: TGroupBox;
    ListViewProduct: TListView;
    TabProduct: TTabSheet;
    ButtonAvailabilityNew: TButton;
    ButtonAvailabilitySave: TButton;
    ButtonAvailabilityCancel: TButton;
    ButtonAvailabilityRefresh: TButton;
    PanelAvailabilityToolbar: TPanel;
    LabelComboAvailabilityProduct: TLabel;
    ComboAvailabilityProduct: TComboBox;
    CheckAvailabilityAvailable: TCheckBox;
    CheckAvailabilityActive: TCheckBox;
    GroupBoxAvailabilityEditor: TGroupBox;
    ListViewAvailability: TListView;
    TabAvailability: TTabSheet;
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
    procedure ButtonImageAddClick(Sender: TObject);
    procedure ButtonImageRemoveClick(Sender: TObject);
  private
    FSession: TDesktopSession;
    FLookups: TLookups;
    FLookupRunner, FImageRunner: TApiRunner;
    FCategories, FUnits, FProducts, FAvailability: TCrudController;
    FImageId: string;
    function Controller(Sender: TObject): TCrudController;
    function ControllerAt(const AIndex: Integer): TCrudController;
    function NewController(const AListView: TListView; const AEditor: TWinControl;
      const ANew, ASave, ACancel: TButton; const ASearch: TEdit; const AActive: TCheckBox;
      const AColumns: TArray<string>): TCrudController;
    function CompanyPath(const ARoute: string): string;
    function EstablishmentPath(const ARoute: string): string;
    procedure ShowStatus(AText: string);
    procedure LoadLookups;
    procedure LoadProductImage(const AProductId: string);
    procedure ShowNoImage(const AText: string);
  public
    constructor Create(AOwner: TComponent); override;
    procedure AttachSession(ASession: TDesktopSession);
    procedure SessionChanged;
    // Atalho do dashboard: abre a aba e inicia um novo registro.
    procedure StartNewProduct;
  end;

implementation

{$R *.dfm}

uses
  System.IOUtils, Vcl.Graphics;

function RequirePosition(const AEdit: TEdit): Integer;
begin
  if Trim(AEdit.Text) = '' then Exit(0);
  if not TryStrToInt(AEdit.Text, Result) or (Result < 0) or (Result > 9999) then
    raise EInputError.Create('A ordem deve ser um número entre 0 e 9999.');
end;

constructor TCatalogFrame.Create(AOwner: TComponent);
begin
  inherited;
  FLookups := TLookups.Create(Self);
  FLookupRunner := TApiRunner.Create(Self);
  FImageRunner := TApiRunner.Create(Self);

  // Aba 0: categorias
  FCategories := NewController(ListViewCategory, GroupBoxCategoryEditor, ButtonCategoryNew, ButtonCategorySave,
    ButtonCategoryCancel, EditCategorySearch, CheckCategoryActiveOnly, ['name', 'position', 'active']);
  FCategories.OnPath := function: string begin Result := CompanyPath('categories'); end;
  FCategories.OnClear := procedure
    begin
      EditCategoryName.Clear; EditCategoryPosition.Text := '0'; CheckCategoryActive.Checked := True;
    end;
  FCategories.OnLoad := procedure(ARow: TJSONObject)
    begin
      EditCategoryName.Text := JsonText(ARow, 'name');
      EditCategoryPosition.Text := JsonText(ARow, 'position');
      CheckCategoryActive.Checked := JsonBool(ARow, 'active');
    end;
  FCategories.OnBuild := function: TJSONObject
    begin
      if Trim(EditCategoryName.Text) = '' then raise EInputError.Create('Informe o nome da categoria.');
      Result := TJSONObject.Create
        .AddPair('name', Trim(EditCategoryName.Text))
        .AddPair('position', TJSONNumber.Create(RequirePosition(EditCategoryPosition)));
      if not FCategories.IsNew then Result.AddPair('active', TJSONBool.Create(CheckCategoryActive.Checked))
      else Result.AddPair('active', TJSONBool.Create(True));
    end;
  FCategories.OnSaved := procedure begin LoadLookups; end;

  // Aba 1: unidades de medida
  FUnits := NewController(ListViewUnit, GroupBoxUnitEditor, ButtonUnitNew, ButtonUnitSave, ButtonUnitCancel,
    EditUnitSearch, CheckUnitActiveOnly, ['code', 'description', 'active']);
  FUnits.OnPath := function: string begin Result := CompanyPath('units'); end;
  FUnits.OnClear := procedure
    begin
      EditUnitCode.Clear; EditUnitDescription.Clear; CheckUnitActive.Checked := True;
    end;
  FUnits.OnLoad := procedure(ARow: TJSONObject)
    begin
      EditUnitCode.Text := JsonText(ARow, 'code');
      EditUnitDescription.Text := JsonText(ARow, 'description');
      CheckUnitActive.Checked := JsonBool(ARow, 'active');
    end;
  FUnits.OnBuild := function: TJSONObject
    begin
      if (Trim(EditUnitCode.Text) = '') or (Trim(EditUnitDescription.Text) = '') then
        raise EInputError.Create('Informe código e descrição da unidade.');
      Result := TJSONObject.Create
        .AddPair('code', Trim(EditUnitCode.Text))
        .AddPair('description', Trim(EditUnitDescription.Text))
        .AddPair('active', TJSONBool.Create(CheckUnitActive.Checked or FUnits.IsNew));
    end;
  FUnits.OnSaved := procedure begin LoadLookups; end;

  // Aba 2: produtos
  FProducts := NewController(ListViewProduct, GroupBoxProductEditor, ButtonProductNew, ButtonProductSave,
    ButtonProductCancel, EditProductSearch, CheckProductActiveOnly, ['code', 'description', 'category_id', 'unit_id', 'active']);
  FProducts.OnPath := function: string begin Result := CompanyPath('products'); end;
  FProducts.OnFormat := function(const AField: string; const ARow: TJSONObject): string
    begin
      Result := '';
      if AField = 'category_id' then Result := FLookups.NameOf(ComboProductCategory, JsonText(ARow, AField)) + ' '
      else if AField = 'unit_id' then Result := FLookups.NameOf(ComboProductUnit, JsonText(ARow, AField)) + ' ';
    end;
  FProducts.OnClear := procedure
    begin
      EditProductCode.Clear; EditProductDescription.Clear;
      ComboProductCategory.ItemIndex := -1; ComboProductUnit.ItemIndex := -1;
      CheckProductActive.Checked := True;
      ShowNoImage('Salve o produto para adicionar imagem.');
      ButtonImageAdd.Enabled := False;
    end;
  FProducts.OnLoad := procedure(ARow: TJSONObject)
    begin
      EditProductCode.Text := JsonText(ARow, 'code');
      EditProductDescription.Text := JsonText(ARow, 'description');
      FLookups.Select(ComboProductCategory, JsonText(ARow, 'category_id'));
      FLookups.Select(ComboProductUnit, JsonText(ARow, 'unit_id'));
      CheckProductActive.Checked := JsonBool(ARow, 'active');
      ButtonImageAdd.Enabled := True;
      LoadProductImage(JsonText(ARow, 'id'));
    end;
  FProducts.OnBuild := function: TJSONObject
    begin
      if (Trim(EditProductCode.Text) = '') or (Trim(EditProductDescription.Text) = '') then
        raise EInputError.Create('Informe código e descrição do produto.');
      if (FLookups.SelectedId(ComboProductCategory) = '') or (FLookups.SelectedId(ComboProductUnit) = '') then
        raise EInputError.Create('Categoria e unidade de medida são obrigatórias.');
      Result := TJSONObject.Create
        .AddPair('code', Trim(EditProductCode.Text))
        .AddPair('description', Trim(EditProductDescription.Text))
        .AddPair('category_id', FLookups.SelectedId(ComboProductCategory))
        .AddPair('unit_id', FLookups.SelectedId(ComboProductUnit))
        .AddPair('active', TJSONBool.Create(CheckProductActive.Checked or FProducts.IsNew));
    end;
  FProducts.OnSaved := procedure begin LoadLookups; end;

  // Aba 3: disponibilidade do produto no estabelecimento selecionado
  FAvailability := NewController(ListViewAvailability, GroupBoxAvailabilityEditor, ButtonAvailabilityNew,
    ButtonAvailabilitySave, ButtonAvailabilityCancel, nil, nil, ['product_id', 'available', 'active']);
  FAvailability.OnPath := function: string begin Result := EstablishmentPath('product-availability'); end;
  FAvailability.OnFormat := function(const AField: string; const ARow: TJSONObject): string
    begin
      Result := '';
      if AField = 'product_id' then Result := FLookups.NameOf(ComboAvailabilityProduct, JsonText(ARow, AField)) + ' ';
    end;
  FAvailability.OnClear := procedure
    begin
      ComboAvailabilityProduct.ItemIndex := -1; CheckAvailabilityAvailable.Checked := False;
      CheckAvailabilityActive.Checked := True;
    end;
  FAvailability.OnLoad := procedure(ARow: TJSONObject)
    begin
      FLookups.Select(ComboAvailabilityProduct, JsonText(ARow, 'product_id'));
      CheckAvailabilityAvailable.Checked := JsonBool(ARow, 'available');
      CheckAvailabilityActive.Checked := JsonBool(ARow, 'active');
    end;
  FAvailability.OnBuild := function: TJSONObject
    begin
      if FLookups.SelectedId(ComboAvailabilityProduct) = '' then raise EInputError.Create('Selecione o produto.');
      Result := TJSONObject.Create
        .AddPair('product_id', FLookups.SelectedId(ComboAvailabilityProduct))
        .AddPair('available', TJSONBool.Create(CheckAvailabilityAvailable.Checked))
        .AddPair('active', TJSONBool.Create(CheckAvailabilityActive.Checked or FAvailability.IsNew));
    end;
  ShowNoImage('Sem imagem.');
end;

function TCatalogFrame.NewController(const AListView: TListView; const AEditor: TWinControl;
  const ANew, ASave, ACancel: TButton; const ASearch: TEdit; const AActive: TCheckBox;
  const AColumns: TArray<string>): TCrudController;
begin
  Result := TCrudController.Create(Self);
  Result.ListView := AListView; Result.Editor := AEditor;
  Result.NewButton := ANew; Result.SaveButton := ASave; Result.CancelButton := ACancel;
  Result.SearchEdit := ASearch; Result.ActiveOnly := AActive; Result.Columns := AColumns;
  Result.OnStatus := ShowStatus;
end;

function TCatalogFrame.Controller(Sender: TObject): TCrudController;
begin
  Result := ControllerAt(TComponent(Sender).Tag); // Tag definido no .dfm = índice da aba
end;

function TCatalogFrame.ControllerAt(const AIndex: Integer): TCrudController;
begin
  case AIndex of
    0: Result := FCategories;
    1: Result := FUnits;
    2: Result := FProducts;
  else Result := FAvailability;
  end;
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
  FCategories.Session := ASession; FUnits.Session := ASession;
  FProducts.Session := ASession; FAvailability.Session := ASession;
end;

procedure TCatalogFrame.SessionChanged;
begin
  LoadLookups;
end;

procedure TCatalogFrame.LoadLookups;
var Token, Base: string; Client: TApiClient;
begin
  Base := CompanyPath('');
  if (FSession = nil) or (FSession.Token = '') or (Base = '') then
  begin
    FCategories.Clear; FUnits.Clear; FProducts.Clear; FAvailability.Clear;
    if (FSession = nil) or (FSession.Token = '') then ShowStatus('Entre na tela Acesso para consultar os cadastros.')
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
    var Data: TJSONObject;
    begin
      if AError <> '' then begin ShowStatus(AError); Exit; end;
      Data := TJSONObject(AResult);
      FLookups.Fill(ComboProductCategory, (Data.GetValue('categories') as TJSONObject).GetValue('data') as TJSONArray, ['name']);
      FLookups.Fill(ComboProductUnit, (Data.GetValue('units') as TJSONObject).GetValue('data') as TJSONArray, ['code', 'description']);
      FLookups.Fill(ComboAvailabilityProduct, (Data.GetValue('products') as TJSONObject).GetValue('data') as TJSONArray, ['code', 'description']);
      PageControlMainChange(nil);
    end);
end;

procedure TCatalogFrame.ShowNoImage(const AText: string);
begin
  FImageId := '';
  ImageProduct.Picture := nil;
  LabelImageInfo.Caption := AText;
  ButtonImageRemove.Enabled := False;
end;

procedure TCatalogFrame.LoadProductImage(const AProductId: string);
var Token, Base: string; Client: TApiClient;
begin
  ShowNoImage('Carregando imagem...');
  Token := FSession.Token; Client := FSession.Client; Base := CompanyPath('');
  if not FImageRunner.Run(
    function: TJSONValue
    var List: TJSONObject; Items: TJSONArray; First: TJSONObject; Bytes: TBytes;
    begin
      List := Client.Get(Token, Base + 'products/' + AProductId + '/images');
      Items := List.GetValue('data') as TJSONArray;
      if Items.Count > 0 then
      begin
        First := Items.Items[0] as TJSONObject;
        Bytes := Client.GetBytes(Token, Base + 'product-images/' + JsonText(First, 'id') + '/content');
        // Bytes trafegam em base64 até a thread da tela (sem tocar na VCL aqui).
        First.AddPair('content_base64', EncodeBase64(Bytes));
      end;
      Result := List;
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var Items: TJSONArray; First: TJSONObject; Stream: TBytesStream; Picture: TWICImage;
    begin
      if AError <> '' then begin ShowNoImage(AError); Exit; end;
      Items := TJSONObject(AResult).GetValue('data') as TJSONArray;
      if Items.Count = 0 then begin ShowNoImage('Sem imagem.'); Exit; end;
      First := Items.Items[0] as TJSONObject;
      Stream := TBytesStream.Create(DecodeBase64(JsonText(First, 'content_base64')));
      Picture := TWICImage.Create;
      try
        Picture.LoadFromStream(Stream);
        ImageProduct.Picture.Assign(Picture);
      finally
        Picture.Free; Stream.Free;
      end;
      FImageId := JsonText(First, 'id');
      LabelImageInfo.Caption := Format('%d x %d pixels'#13#10'%d KB'#13#10'%d imagem(ns) no produto',
        [JsonInt(First, 'width'), JsonInt(First, 'height'), JsonInt(First, 'byte_size') div 1024, Items.Count]);
      ButtonImageRemove.Enabled := True;
    end) then
    ShowNoImage('Aguarde a operação em andamento.');
end;

procedure TCatalogFrame.ButtonImageAddClick(Sender: TObject);
var Bytes: TBytes; MediaType, Body, Token, Path, ProductId: string; Client: TApiClient; Json: TJSONObject;
begin
  if FProducts.IsNew or not OpenDialogImage.Execute then Exit;
  Bytes := TFile.ReadAllBytes(OpenDialogImage.FileName);
  if Length(Bytes) > 524288 then
  begin
    ShowStatus('A imagem deve ter no máximo 512 KB.'); Exit;
  end;
  if SameText(ExtractFileExt(OpenDialogImage.FileName), '.png') then MediaType := 'image/png'
  else MediaType := 'image/jpeg';
  Json := TJSONObject.Create.AddPair('media_type', MediaType).AddPair('data_base64', EncodeBase64(Bytes));
  try Body := Json.ToJSON; finally Json.Free; end;
  Token := FSession.Token; Client := FSession.Client; ProductId := FProducts.CurrentId;
  Path := CompanyPath('products/' + ProductId + '/images');
  FImageRunner.Run(
    function: TJSONValue begin Result := Client.Post(Token, Path, Body); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then begin ShowStatus('Imagem não enviada: ' + AError); Exit; end;
      ShowStatus('Imagem enviada e validada pela API.');
      LoadProductImage(ProductId);
    end);
end;

procedure TCatalogFrame.ButtonImageRemoveClick(Sender: TObject);
var Token, Path, ProductId: string; Client: TApiClient;
begin
  if FImageId = '' then Exit;
  if MessageDlg('Remover a imagem exibida?', mtConfirmation, [mbYes, mbNo], 0) <> mrYes then Exit;
  Token := FSession.Token; Client := FSession.Client; ProductId := FProducts.CurrentId;
  Path := CompanyPath('product-images/' + FImageId);
  FImageRunner.Run(
    function: TJSONValue begin Client.Delete(Token, Path); Result := nil; end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then begin ShowStatus('Imagem não removida: ' + AError); Exit; end;
      ShowStatus('Imagem removida.');
      LoadProductImage(ProductId);
    end);
end;

procedure TCatalogFrame.PageControlMainChange(Sender: TObject);
begin
  ControllerAt(PageControlMain.ActivePageIndex).Refresh;
end;

procedure TCatalogFrame.ButtonNewClick(Sender: TObject);
begin
  Controller(Sender).NewRecord;
end;

procedure TCatalogFrame.ButtonSaveClick(Sender: TObject);
begin
  Controller(Sender).Save;
end;

procedure TCatalogFrame.ButtonCancelClick(Sender: TObject);
begin
  Controller(Sender).Cancel;
end;

procedure TCatalogFrame.ButtonRefreshClick(Sender: TObject);
begin
  Controller(Sender).Refresh;
end;

procedure TCatalogFrame.EditSearchKeyPress(Sender: TObject; var Key: Char);
begin
  if Key = #13 then
  begin
    Key := #0;
    Controller(Sender).Refresh;
  end;
end;

procedure TCatalogFrame.ListViewSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  if Selected then Controller(Sender).SelectionChanged;
end;

procedure TCatalogFrame.StartNewProduct;
begin
  PageControlMain.ActivePage := TabProduct;
  PageControlMainChange(nil);
  FProducts.NewRecord;
end;

end.
