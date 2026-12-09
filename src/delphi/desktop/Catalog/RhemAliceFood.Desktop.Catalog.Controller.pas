unit RhemAliceFood.Desktop.Catalog.Controller;

// Cadastros do catálogo: validação e corpo de cada formulário, nomes das referências,
// indicadores e o ciclo das imagens. Nenhum controle visual aqui.

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.Generics.Collections,
  RhemAliceFood.Desktop.Core.Tasks, RhemAliceFood.Desktop.Catalog.Gateway;

type
  TProductForm = record
    Code, Description, CategoryId, UnitId: string;
    RequiresPreparation, Active: Boolean;
  end;

  TCategoryForm = record
    Name, Position: string;
    Active: Boolean;
  end;

  TUnitForm = record
    Code, Description: string;
    Active: Boolean;
  end;

  TAvailabilityForm = record
    ProductId: string;
    Available, Active: Boolean;
  end;

  TCatalogController = class
  private
    FLookupTasks, FImageTasks, FThumbTasks: ITaskRunner;
    FGateway: TFunc<ICatalogGateway>;
    FNames: TDictionary<string, string>;
    FWithImage, FWithoutImage: TDictionary<string, Boolean>;
    FImageProduct, FImageId, FPendingProduct: string;
    FImageBusy: Boolean;
    procedure ImageDone;
    function StartImage(const AWork: TProc; const ADone: TProc<string>): Boolean;
  public
    OnStatus: TProc<string>;
    // categories, units e products; a view enche os combos.
    OnLookups: TProc<TJSONArray, TJSONArray, TJSONArray>;
    OnImageLoading: TProc<string>;
    OnImageEmpty: TProc<string>;
    // Bytes da imagem e a legenda "L x A px · N KB".
    OnImage: TProc<string, TBytes, string>;
    OnThumbnail: TProc<string, TBytes>;
    OnThumbnailsLoaded: TProc;
    constructor Create(const ALookupTasks, AImageTasks, AThumbTasks: ITaskRunner;
      const AGateway: TFunc<ICatalogGateway>);
    destructor Destroy; override;

    function ProductBody(const AForm: TProductForm; const AIsNew: Boolean): TJSONObject;
    function CategoryBody(const AForm: TCategoryForm; const AIsNew: Boolean): TJSONObject;
    function UnitBody(const AForm: TUnitForm; const AIsNew: Boolean): TJSONObject;
    function AvailabilityBody(const AForm: TAvailabilityForm; const AIsNew: Boolean): TJSONObject;

    procedure LoadLookups;
    function NameOf(const AId: string): string;
    // Coluna calculada "Produtos" das categorias.
    procedure CountProducts(const ACategories, AProducts: TArray<TJSONObject>);

    procedure ForgetImages(const AAlsoLoaded: Boolean);
    function HasImage(const AProductId: string): Boolean;
    procedure LoadThumbnails(const AProductIds: TArray<string>);
    // '' quando o editor não está num produto salvo.
    procedure SelectProduct(const AProductId: string);
    procedure LoadImage;
    procedure ReplaceImage(const AMediaType: string; const ABytes: TBytes; const ADoneText: string);
    procedure RemoveImage;
  end;

implementation

uses
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Core.Fields;

constructor TCatalogController.Create(const ALookupTasks, AImageTasks, AThumbTasks: ITaskRunner;
  const AGateway: TFunc<ICatalogGateway>);
begin
  inherited Create;
  FLookupTasks := ALookupTasks;
  FImageTasks := AImageTasks;
  FThumbTasks := AThumbTasks;
  FGateway := AGateway;
  FNames := TDictionary<string, string>.Create;
  FWithImage := TDictionary<string, Boolean>.Create;
  FWithoutImage := TDictionary<string, Boolean>.Create;
end;

destructor TCatalogController.Destroy;
begin
  FLookupTasks := nil;
  FImageTasks := nil;
  FThumbTasks := nil;
  FNames.Free;
  FWithImage.Free;
  FWithoutImage.Free;
  inherited;
end;

function Flag(const AValue: Boolean): TJSONBool;
begin
  Result := TJSONBool.Create(AValue);
end;

function TCatalogController.ProductBody(const AForm: TProductForm; const AIsNew: Boolean): TJSONObject;
var
  Check: TFieldCheck;
begin
  Check := Default(TFieldCheck);
  Check.Require(AForm.Description, 'description', 'Informe a descrição.');
  Check.Require(AForm.Code, 'code', 'Informe o código.');
  Check.Require(AForm.CategoryId, 'category', 'Selecione a categoria.');
  Check.Require(AForm.UnitId, 'unit', 'Selecione a unidade.');
  Check.Done('Revise os campos destacados.');
  Result := TJSONObject.Create
    .AddPair('code', Trim(AForm.Code))
    .AddPair('description', Trim(AForm.Description))
    .AddPair('category_id', AForm.CategoryId)
    .AddPair('unit_id', AForm.UnitId)
    .AddPair('requires_preparation', Flag(AForm.RequiresPreparation))
    .AddPair('active', Flag(AForm.Active or AIsNew));
end;

function TCatalogController.CategoryBody(const AForm: TCategoryForm; const AIsNew: Boolean): TJSONObject;
var
  Check: TFieldCheck;
  Position: Integer;
begin
  Check := Default(TFieldCheck);
  Check.Require(AForm.Name, 'name', 'Informe o nome da categoria.');
  Check.Done;
  Position := PositionValue(AForm.Position);
  Result := TJSONObject.Create
    .AddPair('name', Trim(AForm.Name))
    .AddPair('position', TJSONNumber.Create(Position))
    .AddPair('active', Flag(AForm.Active or AIsNew));
end;

function TCatalogController.UnitBody(const AForm: TUnitForm; const AIsNew: Boolean): TJSONObject;
var
  Check: TFieldCheck;
begin
  Check := Default(TFieldCheck);
  Check.Require(AForm.Code, 'code', 'Informe o código.');
  Check.Require(AForm.Description, 'description', 'Informe a descrição.');
  Check.Done('Informe código e descrição da unidade.');
  Result := TJSONObject.Create
    .AddPair('code', Trim(AForm.Code))
    .AddPair('description', Trim(AForm.Description))
    .AddPair('active', Flag(AForm.Active or AIsNew));
end;

function TCatalogController.AvailabilityBody(const AForm: TAvailabilityForm; const AIsNew: Boolean): TJSONObject;
var
  Check: TFieldCheck;
begin
  Check := Default(TFieldCheck);
  Check.Require(AForm.ProductId, 'product', 'Selecione o produto.');
  Check.Done;
  Result := TJSONObject.Create
    .AddPair('product_id', AForm.ProductId)
    .AddPair('available', Flag(AForm.Available))
    .AddPair('active', Flag(AForm.Active or AIsNew));
end;

procedure TCatalogController.LoadLookups;
var
  Gateway: ICatalogGateway;
  Data: TJSONObject;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Data := nil;
  FLookupTasks.Run(
    procedure
    begin
      Data := Gateway.Lookups;
    end,
    procedure(AError: string)
    var
      Categories, Units, Products: TJSONArray;
      Item: TJSONValue;
      Row: TJSONObject;

      function Rows(const AName: string): TJSONArray;
      begin
        Result := (Data.GetValue(AName) as TJSONObject).GetValue('data') as TJSONArray;
      end;

    begin
      try
        if AError <> '' then
        begin
          OnStatus(AError);
          Exit;
        end;
        Categories := Rows('categories');
        Units := Rows('units');
        Products := Rows('products');
        FNames.Clear;
        for Item in Categories do
        begin
          Row := Item as TJSONObject;
          FNames.AddOrSetValue(JsonText(Row, 'id'), JsonText(Row, 'name'));
        end;
        for Item in Units do
        begin
          Row := Item as TJSONObject;
          FNames.AddOrSetValue(JsonText(Row, 'id'), JsonText(Row, 'description'));
        end;
        for Item in Products do
        begin
          Row := Item as TJSONObject;
          FNames.AddOrSetValue(JsonText(Row, 'id'),
            JsonText(Row, 'description') + ' (' + JsonText(Row, 'code') + ')');
        end;
        OnLookups(Categories, Units, Products);
      finally
        FreeAndNil(Data);
      end;
    end);
end;

function TCatalogController.NameOf(const AId: string): string;
begin
  if not FNames.TryGetValue(AId, Result) then
    Result := '';
end;

procedure TCatalogController.CountProducts(const ACategories, AProducts: TArray<TJSONObject>);
var
  Row, Product: TJSONObject;
  Count: Integer;
begin
  for Row in ACategories do
  begin
    Count := 0;
    for Product in AProducts do
      if JsonText(Product, 'category_id') = JsonText(Row, 'id') then
        Inc(Count);
    Row.RemovePair('product_count').Free;
    Row.AddPair('product_count', TJSONNumber.Create(Count));
  end;
end;

procedure TCatalogController.ForgetImages(const AAlsoLoaded: Boolean);
begin
  if AAlsoLoaded then
    FWithImage.Clear;
  FWithoutImage.Clear;
end;

function TCatalogController.HasImage(const AProductId: string): Boolean;
begin
  Result := FWithImage.ContainsKey(AProductId);
end;

procedure TCatalogController.LoadThumbnails(const AProductIds: TArray<string>);
var
  Gateway: ICatalogGateway;
  Ids: TArray<string>;
  Id: string;
  Found: TDictionary<string, string>;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Ids := [];
  for Id in AProductIds do
    if not FWithImage.ContainsKey(Id) and not FWithoutImage.ContainsKey(Id) then
      Ids := Ids + [Id];
  if Length(Ids) = 0 then
    Exit;
  // Bytes em base64 até a thread da tela; '' = produto sem imagem.
  Found := TDictionary<string, string>.Create;
  if not FThumbTasks.Run(
    procedure
    var
      ProductId: string;
      Image: TJSONObject;
    begin
      for ProductId in Ids do
      begin
        Image := Gateway.MainImage(ProductId);
        try
          if Image = nil then
            Found.AddOrSetValue(ProductId, '')
          else
            Found.AddOrSetValue(ProductId, JsonText(Image, 'content_base64'));
        finally
          Image.Free;
        end;
      end;
    end,
    procedure(AError: string)
    var
      Pair: TPair<string, string>;
    begin
      try
        if AError <> '' then
        begin
          OnStatus('Miniaturas não carregadas: ' + AError);
          Exit;
        end;
        for Pair in Found do
          if Pair.Value = '' then
            FWithoutImage.AddOrSetValue(Pair.Key, True)
          else
          begin
            FWithImage.AddOrSetValue(Pair.Key, True);
            OnThumbnail(Pair.Key, DecodeBase64(Pair.Value));
          end;
        OnThumbnailsLoaded();
      finally
        FreeAndNil(Found);
      end;
    end) then
    Found.Free;
end;

procedure TCatalogController.SelectProduct(const AProductId: string);
begin
  FImageProduct := AProductId;
  FImageId := '';
end;

function TCatalogController.StartImage(const AWork: TProc; const ADone: TProc<string>): Boolean;
begin
  FImageBusy := True;
  Result := FImageTasks.Run(AWork, ADone);
  if not Result then
  begin
    FImageBusy := False;
    OnImageLoading('Aguarde a operação em andamento.');
  end;
end;

procedure TCatalogController.ImageDone;
begin
  FImageBusy := False;
end;

procedure TCatalogController.LoadImage;
var
  Gateway: ICatalogGateway;
  ProductId: string;
  Image: TJSONObject;
begin
  Gateway := FGateway();
  ProductId := FImageProduct;
  if (Gateway = nil) or (ProductId = '') then
    Exit;
  FImageId := '';
  OnImageLoading('Carregando imagem...');
  if FImageBusy then
  begin
    FPendingProduct := ProductId; // carrega depois da operação atual (troca rápida de seleção)
    Exit;
  end;
  Image := nil;
  StartImage(
    procedure
    begin
      Image := Gateway.MainImage(ProductId);
    end,
    procedure(AError: string)
    var
      Pending: string;
    begin
      try
        ImageDone;
        Pending := FPendingProduct;
        FPendingProduct := '';
        if (Pending <> '') and (Pending = FImageProduct) and (Pending <> ProductId) then
        begin
          TThread.ForceQueue(nil,
            procedure
            begin
              if FImageProduct = Pending then
                LoadImage;
            end);
          Exit;
        end;
        if FImageProduct <> ProductId then
          Exit; // outro produto foi selecionado nesse meio-tempo
        if AError <> '' then
          OnImageEmpty(AError)
        else if Image = nil then
          OnImageEmpty('Sem imagem cadastrada.')
        else
        begin
          FImageId := JsonText(Image, 'id');
          FWithImage.AddOrSetValue(ProductId, True);
          FWithoutImage.Remove(ProductId);
          OnImage(ProductId, DecodeBase64(JsonText(Image, 'content_base64')),
            Format('%d x %d px · %d KB', [JsonInt(Image, 'width'), JsonInt(Image, 'height'),
              (JsonInt(Image, 'byte_size') + 1023) div 1024]));
        end;
      finally
        FreeAndNil(Image);
      end;
    end);
end;

procedure TCatalogController.ReplaceImage(const AMediaType: string; const ABytes: TBytes; const ADoneText: string);
var
  Gateway: ICatalogGateway;
  ProductId, Previous, MediaType, DoneText: string;
  Bytes: TBytes;
begin
  Gateway := FGateway();
  ProductId := FImageProduct;
  if (Gateway = nil) or (ProductId = '') then
    Exit;
  Previous := FImageId;
  MediaType := AMediaType;
  DoneText := ADoneText;
  Bytes := ABytes;
  OnImageLoading('Enviando imagem...');
  StartImage(
    procedure
    begin
      Gateway.ReplaceImage(ProductId, MediaType, Bytes, Previous);
    end,
    procedure(AError: string)
    begin
      ImageDone;
      if AError <> '' then
      begin
        OnImageLoading('');
        OnStatus('Imagem não enviada: ' + AError);
        Exit;
      end;
      OnStatus(DoneText);
      if FImageProduct = ProductId then
        LoadImage;
    end);
end;

procedure TCatalogController.RemoveImage;
var
  Gateway: ICatalogGateway;
  ProductId, ImageId: string;
begin
  Gateway := FGateway();
  ProductId := FImageProduct;
  ImageId := FImageId;
  if (Gateway = nil) or (ImageId = '') then
    Exit;
  OnImageLoading('Removendo imagem...');
  StartImage(
    procedure
    begin
      Gateway.DeleteImage(ImageId);
    end,
    procedure(AError: string)
    begin
      ImageDone;
      if AError <> '' then
      begin
        OnImageLoading('');
        OnStatus('Imagem não removida: ' + AError);
        Exit;
      end;
      FWithImage.Remove(ProductId);
      FWithoutImage.AddOrSetValue(ProductId, True);
      OnThumbnail(ProductId, nil);
      OnThumbnailsLoaded();
      OnStatus('Imagem removida (já gravada; não é preciso clicar em Salvar).');
      if FImageProduct = ProductId then
        LoadImage;
    end);
end;

end.
