unit RhemAliceFood.Api.Catalog.Controller;

// Rotas HTTP dos cadastros 3.2-3.4 (motor declarativo, ADR-0008/0011). O escopo vem SEMPRE da rota:
//   /v1/companies/{company_id}/{categories|units|products}[/{id}]
//   /v1/companies/{company_id}/products/{id}/images         (GET, POST)
//   /v1/companies/{company_id}/product-images/{id}[/content] (DELETE, GET)
//   /v1/companies/{company_id}/catalog-summary                (GET)
//   /v1/establishments/{establishment_id}/{product-availability|menus|menu-items|prices|rooms|tables}[/{id}]
//   /v1/establishments/{establishment_id}/menu-view?channel=salon&at=...  (GET)
// As rotas de cadastro são registradas no Horse a partir do TResourceCatalog (uma rota explícita
// por recurso). Módulos que ganharem entidade e controller próprios saem do catálogo.

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller, RhemAliceFood.Domain.Rules.Resources;

type
  TRecordsController = class(TApiController)
  private
    procedure RegisterResource(const ARule: TResourceRule);
    procedure CatalogSummary(Req: THorseRequest; Res: THorseResponse);
    procedure ListImages(Req: THorseRequest; Res: THorseResponse);
    procedure AddImage(Req: THorseRequest; Res: THorseResponse);
    procedure ImageContent(Req: THorseRequest; Res: THorseResponse);
    procedure DeleteImage(Req: THorseRequest; Res: THorseResponse);
    procedure MenuView(Req: THorseRequest; Res: THorseResponse);
    procedure List(const ARule: TResourceRule; Req: THorseRequest; Res: THorseResponse);
    procedure CreateRow(const ARule: TResourceRule; Req: THorseRequest; Res: THorseResponse);
    procedure ReadRow(const ARule: TResourceRule; Req: THorseRequest; Res: THorseResponse);
    procedure UpdateRow(const ARule: TResourceRule; Req: THorseRequest; Res: THorseResponse);
    procedure DeleteRow(const ARule: TResourceRule; Req: THorseRequest; Res: THorseResponse);
  public
    procedure RegisterRoutes; override;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Access,
  RhemAliceFood.Application.Core.Errors,
  System.SysUtils, System.Classes, System.JSON, System.NetEncoding, System.DateUtils,
  RhemAliceFood.Application.Services.Records, RhemAliceFood.Api.Common,
  RhemAliceFood.Api.Core.RequestContext;

function RowJson(const ARule: TResourceRule; const ARow: TRecordRow): TJSONObject;
var
  Value: TFieldValue;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', ARow.Id);
  Result.AddPair('company_id', ARow.Scope.CompanyId);
  if ARule.Scope = rsEstablishment then
    Result.AddPair('establishment_id', ARow.Scope.EstablishmentId);
  for Value in ARow.Values do
    if Value.IsNull then
      Result.AddPair(Value.Name, TJSONNull.Create)
    else
      case Value.Kind of
        fkBoolean: Result.AddPair(Value.Name, TJSONBool.Create(Value.Number = 1));
        fkInteger, fkMoney: Result.AddPair(Value.Name, TJSONNumber.Create(Value.Number));
      else
        Result.AddPair(Value.Name, Value.Text);
      end;
  Result.AddPair('active', TJSONBool.Create(ARow.Active));
  Result.AddPair('version', TJSONNumber.Create(ARow.Version));
  Result.AddPair('created_at', ARow.CreatedAt);
  Result.AddPair('updated_at', ARow.UpdatedAt);
end;

function ImageJson(const AImage: TProductImage): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AImage.Id);
  Result.AddPair('product_id', AImage.ProductId);
  Result.AddPair('media_type', AImage.MediaType);
  Result.AddPair('byte_size', TJSONNumber.Create(AImage.ByteSize));
  Result.AddPair('width', TJSONNumber.Create(AImage.Width));
  Result.AddPair('height', TJSONNumber.Create(AImage.Height));
  Result.AddPair('sha256', AImage.Sha256);
  Result.AddPair('position', TJSONNumber.Create(AImage.Position));
  Result.AddPair('created_at', AImage.CreatedAt);
end;

function ReadFilters(const ARequest: THorseRequest; const ARule: TResourceRule): TResourceValues;
var
  Field: TFieldRule;
  Value: TFieldValue;
  Text: string;
begin
  Result := nil;
  for Field in ARule.Fields do
  begin
    if not Field.Filter then
      Continue;
    Text := QueryValue(ARequest, Field.Name);
    if Text = '' then
      Continue;
    Value := Default(TFieldValue);
    Value.Name := Field.Name;
    Value.Kind := Field.Kind;
    Value.Text := LowerCase(Text);
    if (Field.Kind = fkReference) and not IsCanonicalId(Value.Text) then
      raise EResourceValidation.Create('invalid_filter:' + Field.Name);
    if (Field.Kind = fkChoice) and (Pos(',' + Value.Text + ',', ',' + Field.Choices + ',') = 0) then
      raise EResourceValidation.Create('invalid_filter:' + Field.Name);
    Result := Result + [Value];
  end;
end;

// Escopo (empresa ou estabelecimento) do primeiro parâmetro da rota; ID não canônico é 404.
function ScopeOf(const ARequest: THorseRequest; const AScope: TResourceScope): TRecordScope;
var
  Id: string;
begin
  Result := Default(TRecordScope);
  if AScope = rsCompany then
    Id := ARequest.Params['company_id']
  else
    Id := ARequest.Params['establishment_id'];
  if not IsCanonicalId(Id) then
    raise ERecordNotFound.Create('not_found');
  if AScope = rsCompany then
    Result.CompanyId := LowerCase(Id)
  else
    Result.EstablishmentId := LowerCase(Id);
end;

function Service(const ARequest: THorseRequest): TRecordService;
begin
  Result := TApiScope.Resolve<TRecordService>(ARequest);
end;

procedure TRecordsController.RegisterRoutes;
var
  Rule: TResourceRule;
begin
  THorse.Get('/v1/companies/:company_id/catalog-summary', CatalogSummary);
  THorse.Get('/v1/companies/:company_id/products/:id/images', ListImages);
  THorse.Post('/v1/companies/:company_id/products/:id/images', AddImage);
  THorse.Get('/v1/companies/:company_id/product-images/:id/content', ImageContent);
  THorse.Delete('/v1/companies/:company_id/product-images/:id', DeleteImage);
  THorse.Get('/v1/establishments/:establishment_id/menu-view', MenuView);
  for Rule in TResourceCatalog.All do
    RegisterResource(Rule);
end;

procedure TRecordsController.RegisterResource(const ARule: TResourceRule);
var
  Base: string;
begin
  // ARule é parâmetro: cada closure captura a sua própria regra.
  if ARule.Scope = rsCompany then
    Base := '/v1/companies/:company_id/' + ARule.Route
  else
    Base := '/v1/establishments/:establishment_id/' + ARule.Route;
  THorse.Get(Base,
    procedure(Req: THorseRequest; Res: THorseResponse)
    begin
      List(ARule, Req, Res);
    end);
  THorse.Post(Base,
    procedure(Req: THorseRequest; Res: THorseResponse)
    begin
      CreateRow(ARule, Req, Res);
    end);
  THorse.Get(Base + '/:id',
    procedure(Req: THorseRequest; Res: THorseResponse)
    begin
      ReadRow(ARule, Req, Res);
    end);
  THorse.Put(Base + '/:id',
    procedure(Req: THorseRequest; Res: THorseResponse)
    begin
      UpdateRow(ARule, Req, Res);
    end);
  // Fase 9.9: exclusão definitiva; 409 record_in_use para registros com dependências.
  THorse.Delete(Base + '/:id',
    procedure(Req: THorseRequest; Res: THorseResponse)
    begin
      DeleteRow(ARule, Req, Res);
    end);
end;

procedure TRecordsController.CatalogSummary(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Scope: TRecordScope;
  Summary: TCatalogSummary;
  Body, Item: TJSONObject;
  Items: TJSONArray;
  I: Integer;
begin
  Scope := ScopeOf(Req, rsCompany);
  Context := TApiRequestContext.Current(Req);
  Summary := Service(Req).CatalogSummary(BearerToken(Req), Scope, Context.RequestId, Context.RemoteIp);
  Body := TJSONObject.Create;
  Body.AddPair('categories', TJSONNumber.Create(Summary.Categories));
  Body.AddPair('units', TJSONNumber.Create(Summary.Units));
  Body.AddPair('products', TJSONNumber.Create(Summary.Products));
  Body.AddPair('active_products', TJSONNumber.Create(Summary.ActiveProducts));
  Items := TJSONArray.Create;
  Body.AddPair('products_by_category', Items);
  for I := 0 to High(Summary.ProductsByCategory) do
  begin
    Item := TJSONObject.Create;
    Item.AddPair('category', Summary.ProductsByCategory[I].CategoryName);
    Item.AddPair('count', TJSONNumber.Create(Summary.ProductsByCategory[I].Count));
    Items.AddElement(Item);
  end;
  WriteJson(Res, 200, Body);
end;

procedure TRecordsController.ListImages(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Scope: TRecordScope;
  Images: TArray<TProductImage>;
  Image: TProductImage;
  Items: TJSONArray;
begin
  Scope := ScopeOf(Req, rsCompany);
  Context := TApiRequestContext.Current(Req);
  Images := Service(Req).ListImages(BearerToken(Req), Scope, Req.Params['id'], Context.RequestId,
    Context.RemoteIp);
  Items := TJSONArray.Create;
  for Image in Images do
    Items.AddElement(ImageJson(Image));
  WriteJson(Res, 200, ListEnvelope(Items, 1, Length(Images), Length(Images)));
end;

procedure TRecordsController.AddImage(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Scope: TRecordScope;
  Body: TJSONObject;
  Data: string;
  Bytes: TBytes;
  Image: TProductImage;
  C: Char;
begin
  Scope := ScopeOf(Req, rsCompany);
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req, MaxImageUploadBytes);
  try
    RequireOnlyFields(Body, ['media_type', 'data_base64']);
    Data := TextField(Body, 'data_base64');
    if (Data = '') or (Length(Data) mod 4 <> 0) then
      raise EResourceValidation.Create('invalid_field:data_base64');
    for C in Data do
      if not CharInSet(C, ['A'..'Z', 'a'..'z', '0'..'9', '+', '/', '=']) then
        raise EResourceValidation.Create('invalid_field:data_base64');
    Bytes := TNetEncoding.Base64.DecodeStringToBytes(Data);
    Image := Service(Req).AddImage(BearerToken(Req), Scope, Req.Params['id'], TextField(Body, 'media_type'),
      Bytes, Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', Format('/v1/companies/%s/product-images/%s/content', [Scope.CompanyId, Image.Id]));
  WriteJson(Res, 201, ImageJson(Image));
end;

procedure TRecordsController.ImageContent(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Scope: TRecordScope;
  Image: TProductImage;
  Bytes: TBytes;
begin
  Scope := ScopeOf(Req, rsCompany);
  Context := TApiRequestContext.Current(Req);
  Bytes := Service(Req).ImageContent(BearerToken(Req), Scope, Req.Params['id'], Image, Context.RequestId,
    Context.RemoteIp);
  Res.AddHeader('X-Content-Type-Options', 'nosniff');
  Res.ContentType(Image.MediaType);
  Res.Status(200).Send(Bytes);
end;

procedure TRecordsController.DeleteImage(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Scope: TRecordScope;
begin
  Scope := ScopeOf(Req, rsCompany);
  Context := TApiRequestContext.Current(Req);
  Service(Req).DeleteImage(BearerToken(Req), Scope, Req.Params['id'], Context.RequestId, Context.RemoteIp);
  WriteNoContent(Res);
end;

procedure TRecordsController.MenuView(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Scope: TRecordScope;
  Channel, At: string;
  MenuItems: TArray<TMenuViewItem>;
  MenuItem: TMenuViewItem;
  Items: TJSONArray;
  Body, Item: TJSONObject;
begin
  Scope := ScopeOf(Req, rsEstablishment);
  Context := TApiRequestContext.Current(Req);
  Channel := QueryValue(Req, 'channel');
  At := QueryValue(Req, 'at');
  if At = '' then
    At := DateToISO8601(TTimeZone.Local.ToUniversalTime(Now), True);
  MenuItems := Service(Req).MenuView(BearerToken(Req), Scope, Channel, At, Context.RequestId, Context.RemoteIp);
  Items := TJSONArray.Create;
  for MenuItem in MenuItems do
  begin
    Item := TJSONObject.Create;
    Item.AddPair('menu_id', MenuItem.MenuId);
    Item.AddPair('menu_name', MenuItem.MenuName);
    Item.AddPair('product_id', MenuItem.ProductId);
    Item.AddPair('code', MenuItem.Code);
    Item.AddPair('description', MenuItem.Description);
    Item.AddPair('category', MenuItem.CategoryName);
    Item.AddPair('unit', MenuItem.UnitCode);
    Item.AddPair('position', TJSONNumber.Create(MenuItem.Position));
    if MenuItem.HasPrice then
      Item.AddPair('amount_cents', TJSONNumber.Create(MenuItem.AmountCents))
    else
      Item.AddPair('amount_cents', TJSONNull.Create);
    if MenuItem.ImageId <> '' then
      Item.AddPair('image_id', MenuItem.ImageId)
    else
      Item.AddPair('image_id', TJSONNull.Create);
    Items.AddElement(Item);
  end;
  Body := TJSONObject.Create;
  Body.AddPair('channel', Channel);
  Body.AddPair('at', TResourceValidator.NormalizeInstant(At));
  Body.AddPair('currency', 'BRL');
  Body.AddPair('items', Items);
  WriteJson(Res, 200, Body);
end;

procedure TRecordsController.List(const ARule: TResourceRule; Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Scope: TRecordScope;
  Query: TRecordQuery;
  Page: TRecordPage;
  Row: TRecordRow;
  Items: TJSONArray;
begin
  Scope := ScopeOf(Req, ARule.Scope);
  Context := TApiRequestContext.Current(Req);
  Query := TRecordQuery.Default;
  ReadPaging(Req, Query.Page, Query.PageSize, Query.Active);
  Query.Search := QueryValue(Req, 'q');
  Query.Filters := ReadFilters(Req, ARule);
  // sort=campo (ascendente) ou sort=-campo (descendente); validado contra a regra do recurso.
  Query.SortField := QueryValue(Req, 'sort');
  if Query.SortField.StartsWith('-') then
  begin
    Query.SortDescending := True;
    Query.SortField := Query.SortField.Substring(1);
  end;
  Page := Service(Req).List(BearerToken(Req), ARule, Scope, Query, Context.RequestId, Context.RemoteIp);
  Items := TJSONArray.Create;
  for Row in Page.Items do
    Items.AddElement(RowJson(ARule, Row));
  WriteJson(Res, 200, ListEnvelope(Items, Page.Page, Page.PageSize, Page.Total));
end;

procedure TRecordsController.CreateRow(const ARule: TResourceRule; Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Scope: TRecordScope;
  Body: TJSONObject;
  Row: TRecordRow;
begin
  Scope := ScopeOf(Req, ARule.Scope);
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    Row := Service(Req).CreateRow(BearerToken(Req), ARule, Scope, ToRawValues(Body), Context.RequestId,
      Context.RemoteIp);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', Req.RawWebRequest.PathInfo + '/' + Row.Id);
  WriteEtag(Res, Row.Version);
  WriteJson(Res, 201, RowJson(ARule, Row));
end;

procedure TRecordsController.ReadRow(const ARule: TResourceRule; Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Scope: TRecordScope;
  Row: TRecordRow;
begin
  Scope := ScopeOf(Req, ARule.Scope);
  Context := TApiRequestContext.Current(Req);
  Row := Service(Req).Read(BearerToken(Req), ARule, Scope, Req.Params['id'], Context.RequestId, Context.RemoteIp);
  WriteEtag(Res, Row.Version);
  WriteJson(Res, 200, RowJson(ARule, Row));
end;

procedure TRecordsController.UpdateRow(const ARule: TResourceRule; Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Scope: TRecordScope;
  Expected: Integer;
  Body: TJSONObject;
  Row: TRecordRow;
begin
  Scope := ScopeOf(Req, ARule.Scope);
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    Row := Service(Req).UpdateRow(BearerToken(Req), ARule, Scope, Req.Params['id'], ToRawValues(Body), Expected,
      Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteEtag(Res, Row.Version);
  WriteJson(Res, 200, RowJson(ARule, Row));
end;

procedure TRecordsController.DeleteRow(const ARule: TResourceRule; Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Scope: TRecordScope;
  Expected: Integer;
begin
  Scope := ScopeOf(Req, ARule.Scope);
  Context := TApiRequestContext.Current(Req);
  // Exclusão usa o mesmo controle de concorrência das demais alterações.
  Expected := ReadIfMatch(Req);
  Service(Req).DeleteRow(BearerToken(Req), ARule, Scope, Req.Params['id'], Expected,
    Context.RequestId, Context.RemoteIp);
  WriteNoContent(Res);
end;

end.
