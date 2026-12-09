unit RhemAliceFood.Api.Catalog.Controller;

// Rotas do catálogo (contratos HTTP inalterados):
//   /v1/companies/{c}/categories | units | option-groups | tax-profiles          [/{id}]
//   /v1/companies/{c}/products               ?category_id= &unit_id=
//   /v1/companies/{c}/option-group-items     ?option_group_id= &product_id=
//   /v1/companies/{c}/product-option-groups  ?product_id= &option_group_id=
//   /v1/companies/{c}/product-sizes          ?product_id=   (preço por tamanho: prices.size_id)
//   /v1/companies/{c}/product-fiscal         ?product_id= &tax_profile_id=
//   /v1/establishments/{e}/menus             ?channel=salon|delivery
//   /v1/establishments/{e}/menu-items        ?menu_id= &product_id=
//   /v1/establishments/{e}/prices            ?product_id= &channel=
//   /v1/establishments/{e}/product-availability  ?product_id=
//   GET    /v1/companies/{c}/catalog-summary
//   GET    /v1/companies/{c}/products/{id}/images
//   POST   /v1/companies/{c}/products/{id}/images     {media_type, data_base64}
//   GET    /v1/companies/{c}/product-images/{id}/content
//   DELETE /v1/companies/{c}/product-images/{id}
//   GET    /v1/establishments/{e}/menu-view?channel=&at=

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TCatalogController = class(TApiController)
  private
    procedure Summary(Req: THorseRequest; Res: THorseResponse);
    procedure ListImages(Req: THorseRequest; Res: THorseResponse);
    procedure AddImage(Req: THorseRequest; Res: THorseResponse);
    procedure ImageContent(Req: THorseRequest; Res: THorseResponse);
    procedure DeleteImage(Req: THorseRequest; Res: THorseResponse);
    procedure MenuView(Req: THorseRequest; Res: THorseResponse);
  public
    procedure RegisterRoutes; override;
  end;

implementation

uses
  System.SysUtils, System.JSON, System.NetEncoding, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Catalog.Entities, RhemAliceFood.Domain.Catalog.Views,
  RhemAliceFood.Application.Catalog.Services, RhemAliceFood.Api.Core.Http,
  RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Core.Resources, RhemAliceFood.Api.Core.RecordRoutes;

const
  Company = '/v1/companies/:company_id/';
  Establishment = '/v1/establishments/:establishment_id/';
  Channels = 'channel=salon,delivery';

function Catalog(const AReq: THorseRequest): TCatalogService;
begin
  Result := TApiScope.Resolve<TCatalogService>(AReq);
end;

function SummaryResponse(const ASummary: TCatalogSummary): TJSONObject;
var
  Items: TJSONArray;
  Item: TJSONObject;
  Category: TCategoryCount;
begin
  Result := TJSONObject.Create;
  AddNumber(Result, 'categories', ASummary.Categories);
  AddNumber(Result, 'units', ASummary.Units);
  AddNumber(Result, 'products', ASummary.Products);
  AddNumber(Result, 'active_products', ASummary.ActiveProducts);
  Items := TJSONArray.Create;
  Result.AddPair('products_by_category', Items);
  for Category in ASummary.ProductsByCategory do
  begin
    Item := TJSONObject.Create;
    Item.AddPair('category', Category.CategoryName);
    AddNumber(Item, 'count', Category.Count);
    Items.AddElement(Item);
  end;
end;

function ImageResponse(const AImage: TProductImage): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AImage.Id);
  Result.AddPair('product_id', AImage.ProductId);
  Result.AddPair('media_type', AImage.MediaType);
  AddNumber(Result, 'byte_size', AImage.ByteSize);
  AddNumber(Result, 'width', AImage.Width);
  AddNumber(Result, 'height', AImage.Height);
  Result.AddPair('sha256', AImage.Sha256);
  AddNumber(Result, 'position', AImage.Position);
  Result.AddPair('created_at', AImage.CreatedAt);
end;

function MenuViewResponse(const AChannel, AAt: string; const AItems: TArray<TMenuViewItem>): TJSONObject;
var
  Items: TJSONArray;
  Item, SizeJson: TJSONObject;
  Sizes: TJSONArray;
  Entry: TMenuViewItem;
  Size: TMenuSize;
begin
  Items := TJSONArray.Create;
  for Entry in AItems do
  begin
    Item := TJSONObject.Create;
    Item.AddPair('menu_id', Entry.MenuId);
    Item.AddPair('menu_name', Entry.MenuName);
    Item.AddPair('product_id', Entry.ProductId);
    Item.AddPair('code', Entry.Code);
    Item.AddPair('description', Entry.Description);
    Item.AddPair('category', Entry.CategoryName);
    Item.AddPair('unit', Entry.UnitCode);
    AddNumber(Item, 'position', Entry.Position);
    if Entry.HasPrice then
      AddNumber(Item, 'amount_cents', Entry.AmountCents)
    else
      Item.AddPair('amount_cents', TJSONNull.Create);
    AddText(Item, 'image_id', Entry.ImageId);
    AddText(Item, 'composition', Entry.Composition);
    // Com tamanhos, amount_cents é o menor preço ("a partir de") e o item de pedido leva o size_id.
    Item.AddPair('has_sizes', TJSONBool.Create(Entry.HasSizes));
    Sizes := TJSONArray.Create;
    for Size in Entry.Sizes do
    begin
      SizeJson := TJSONObject.Create;
      SizeJson.AddPair('id', Size.Id);
      SizeJson.AddPair('name', Size.Name);
      AddText(SizeJson, 'code', Size.Code);
      AddNumber(SizeJson, 'amount_cents', Size.AmountCents);
      Sizes.AddElement(SizeJson);
    end;
    Item.AddPair('sizes', Sizes);
    Items.AddElement(Item);
  end;
  Result := TJSONObject.Create;
  Result.AddPair('channel', AChannel);
  Result.AddPair('at', AAt);
  Result.AddPair('currency', 'BRL');
  Result.AddPair('items', Items);
end;

procedure TCatalogController.RegisterRoutes;
begin
  TRecordRoutes<TCategoryData, TCategory>.Register(Company + 'categories', TCategoryService, [], []);
  TRecordRoutes<TUnitOfMeasureData, TUnitOfMeasure>.Register(Company + 'units', TUnitOfMeasureService, [], []);
  TRecordRoutes<TProductData, TProduct>.Register(Company + 'products', TProductService, ['category_id', 'unit_id'],
    []);
  TRecordRoutes<TOptionGroupData, TOptionGroup>.Register(Company + 'option-groups', TOptionGroupService, [], []);
  TRecordRoutes<TOptionGroupItemData, TOptionGroupItem>.Register(Company + 'option-group-items',
    TOptionGroupItemService, ['option_group_id', 'product_id'], []);
  TRecordRoutes<TProductSizeData, TProductSize>.Register(Company + 'product-sizes', TProductSizeService,
    ['product_id'], []);
  TRecordRoutes<TProductOptionGroupData, TProductOptionGroup>.Register(Company + 'product-option-groups',
    TProductOptionGroupService, ['product_id', 'option_group_id'], []);
  TRecordRoutes<TProductFiscalData, TProductFiscal>.Register(Company + 'product-fiscal', TProductFiscalService,
    ['product_id', 'tax_profile_id'], []);
  TRecordRoutes<TTaxProfileData, TTaxProfile>.Register(Company + 'tax-profiles', TTaxProfileService, [], []);
  TRecordRoutes<TMenuData, TMenu>.Register(Establishment + 'menus', TMenuService, [], [Channels]);
  TRecordRoutes<TMenuEntryData, TMenuEntry>.Register(Establishment + 'menu-items', TMenuEntryService,
    ['menu_id', 'product_id'], []);
  TRecordRoutes<TPriceData, TPrice>.Register(Establishment + 'prices', TPriceService, ['product_id'], [Channels]);
  TRecordRoutes<TProductAvailabilityData, TProductAvailability>.Register(Establishment + 'product-availability',
    TProductAvailabilityService, ['product_id'], []);
  THorse.Get(Company + 'catalog-summary', Summary);
  THorse.Get(Company + 'products/:id/images', ListImages);
  THorse.Post(Company + 'products/:id/images', AddImage);
  THorse.Get(Company + 'product-images/:id/content', ImageContent);
  THorse.Delete(Company + 'product-images/:id', DeleteImage);
  THorse.Get(Establishment + 'menu-view', MenuView);
end;

procedure TCatalogController.Summary(Req: THorseRequest; Res: THorseResponse);
begin
  WriteJson(Res, 200, SummaryResponse(Catalog(Req).Summary(RequestCaller(Req), RouteScope(Req, 'company_id'))));
end;

procedure TCatalogController.ListImages(Req: THorseRequest; Res: THorseResponse);
var
  Images: TArray<TProductImage>;
  Image: TProductImage;
  Items: TJSONArray;
begin
  Images := Catalog(Req).ListImages(RequestCaller(Req), RouteScope(Req, 'company_id'), Req.Params['id']);
  Items := TJSONArray.Create;
  for Image in Images do
    Items.AddElement(ImageResponse(Image));
  WriteJson(Res, 200, ListEnvelope(Items, 1, Length(Images), Length(Images)));
end;

procedure TCatalogController.AddImage(Req: THorseRequest; Res: THorseResponse);
var
  CompanyId, Data: string;
  Body: TJSONObject;
  Image: TProductImage;
  C: Char;
begin
  CompanyId := RouteScope(Req, 'company_id');
  Body := ReadJsonObject(Req, MaxImageUploadBytes);
  try
    RequireOnlyFields(Body, ['media_type', 'data_base64']);
    Data := TextField(Body, 'data_base64');
    if (Data = '') or (Length(Data) mod 4 <> 0) then
      raise EDomainValidation.Create('invalid_field:data_base64');
    for C in Data do
      if not CharInSet(C, ['A'..'Z', 'a'..'z', '0'..'9', '+', '/', '=']) then
        raise EDomainValidation.Create('invalid_field:data_base64');
    Image := Catalog(Req).AddImage(RequestCaller(Req), CompanyId, Req.Params['id'], TextField(Body, 'media_type'),
      TNetEncoding.Base64.DecodeStringToBytes(Data));
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', Format('/v1/companies/%s/product-images/%s/content', [CompanyId, Image.Id]));
  WriteJson(Res, 201, ImageResponse(Image));
end;

procedure TCatalogController.ImageContent(Req: THorseRequest; Res: THorseResponse);
var
  Image: TProductImage;
  Bytes: TBytes;
begin
  Bytes := Catalog(Req).ImageContent(RequestCaller(Req), RouteScope(Req, 'company_id'), Req.Params['id'], Image);
  Res.AddHeader('X-Content-Type-Options', 'nosniff');
  Res.ContentType(Image.MediaType);
  Res.Status(200).Send(Bytes);
end;

procedure TCatalogController.DeleteImage(Req: THorseRequest; Res: THorseResponse);
begin
  Catalog(Req).DeleteImage(RequestCaller(Req), RouteScope(Req, 'company_id'), Req.Params['id']);
  WriteNoContent(Res);
end;

procedure TCatalogController.MenuView(Req: THorseRequest; Res: THorseResponse);
var
  Channel, At: string;
  Items: TArray<TMenuViewItem>;
begin
  Channel := QueryValue(Req, 'channel');
  At := QueryValue(Req, 'at');
  if At = '' then
    At := DateToISO8601(TTimeZone.Local.ToUniversalTime(Now), True);
  Items := Catalog(Req).MenuView(RequestCaller(Req), RouteScope(Req, 'establishment_id'), Channel, At);
  WriteJson(Res, 200, MenuViewResponse(Channel, TResourceValidator.NormalizeInstant(At), Items));
end;

end.
