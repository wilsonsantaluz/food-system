unit RhemAliceFood.Api.Controllers.Records;

// Rotas HTTP dos cadastros 3.2-3.4. O escopo vem SEMPRE da rota:
//   /v1/companies/{company_id}/{categories|units|products}[/{id}]
//   /v1/companies/{company_id}/products/{id}/images         (GET, POST)
//   /v1/companies/{company_id}/product-images/{id}[/content] (DELETE, GET)
//   /v1/companies/{company_id}/catalog-summary                (GET)
//   /v1/establishments/{establishment_id}/{product-availability|menus|menu-items|prices|rooms|tables}[/{id}]
//   /v1/establishments/{establishment_id}/menu-view?channel=salon&at=...  (GET)

interface

uses
  System.SysUtils, IdCustomHTTPServer, RhemAliceFood.Api.Controllers.Base, RhemAliceFood.Application.Services.Records,
  RhemAliceFood.Application.Services.Security;

type
  TRecordsController = class(TApiController)
  private
    FFactory: IRecordServiceFactory;
    FPort: Word;
  public
    constructor Create(const AFactory: IRecordServiceFactory; const APort: Word);
    function Handle(ARequest: TIdHTTPRequestInfo; AResponse: TIdHTTPResponseInfo;
      const ARequestId: string): Boolean; override;
  end;

implementation

uses
  System.Classes, System.JSON, System.NetEncoding, System.DateUtils,
  RhemAliceFood.Domain.Rules.Resources, RhemAliceFood.Api.Common;

function RowJson(const ARule: TResourceRule; const ARow: TRecordRow): TJSONObject;
var Value: TFieldValue;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', ARow.Id);
  Result.AddPair('company_id', ARow.Scope.CompanyId);
  if ARule.Scope = rsEstablishment then Result.AddPair('establishment_id', ARow.Scope.EstablishmentId);
  for Value in ARow.Values do
    if Value.IsNull then Result.AddPair(Value.Name, TJSONNull.Create)
    else case Value.Kind of
      fkBoolean: Result.AddPair(Value.Name, TJSONBool.Create(Value.Number = 1));
      fkInteger, fkMoney: Result.AddPair(Value.Name, TJSONNumber.Create(Value.Number));
    else Result.AddPair(Value.Name, Value.Text);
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

function ReadFilters(const ARequest: TIdHTTPRequestInfo; const ARule: TResourceRule): TResourceValues;
var Field: TFieldRule; Value: TFieldValue; Text: string;
begin
  Result := nil;
  for Field in ARule.Fields do
  begin
    if not Field.Filter then Continue;
    Text := ARequest.Params.Values[Field.Name];
    if Text = '' then Continue;
    Value := Default(TFieldValue);
    Value.Name := Field.Name; Value.Kind := Field.Kind; Value.Text := LowerCase(Text);
    if (Field.Kind = fkReference) and not IsCanonicalId(Value.Text) then
      raise EResourceValidation.Create('invalid_filter:' + Field.Name);
    if (Field.Kind = fkChoice) and (Pos(',' + Value.Text + ',', ',' + Field.Choices + ',') = 0) then
      raise EResourceValidation.Create('invalid_filter:' + Field.Name);
    Result := Result + [Value];
  end;
end;

constructor TRecordsController.Create(const AFactory: IRecordServiceFactory; const APort: Word);
begin
  inherited Create;
  FFactory := AFactory; FPort := APort;
end;

function TRecordsController.Handle(ARequest: TIdHTTPRequestInfo; AResponse: TIdHTTPResponseInfo;
  const ARequestId: string): Boolean;
var
  Segments: TArray<string>;
  Scope: TRecordScope;
  Rule: TResourceRule;
  Route, Id, Token, Origin, Method, At, Channel, Data: string;
  Service: TRecordService;
  Query: TRecordQuery;
  Page: TRecordPage;
  Row: TRecordRow;
  Items: TJSONArray;
  Body, Item: TJSONObject;
  Images: TArray<TProductImage>;
  Image: TProductImage;
  MenuItems: TArray<TMenuViewItem>;
  MenuItem: TMenuViewItem;
  Summary: TCatalogSummary;
  Bytes: TBytes;
  I: Integer;
  C: Char;
  IsCompany: Boolean;
begin
  Result := False;
  Segments := ARequest.Document.Split(['/']);
  if (Length(Segments) < 5) or (Length(Segments) > 7) or (Segments[0] <> '') or (Segments[1] <> 'v1') then Exit;
  if Segments[2] = 'companies' then IsCompany := True
  else if Segments[2] = 'establishments' then IsCompany := False
  else Exit;
  Result := True;
  Scope := Default(TRecordScope);
  if IsCompany then Scope.CompanyId := LowerCase(Segments[3])
  else Scope.EstablishmentId := LowerCase(Segments[3]);
  if not IsCanonicalId(Segments[3]) then raise ERecordNotFound.Create('not_found');
  Route := Segments[4];
  CheckLocalRequest(ARequest, FPort);
  Token := BearerToken(ARequest); Origin := ARequest.RemoteIP; Method := ARequest.Command;
  Service := FFactory.CreateRecordService;
  try
    // ---- Rotas especiais -------------------------------------------------
    if IsCompany and (Route = 'catalog-summary') and (Length(Segments) = 5) then
    begin
      if Method <> 'GET' then MethodNotAllowed(AResponse, 'GET');
      Summary := Service.CatalogSummary(Token, Scope, ARequestId, Origin);
      Body := TJSONObject.Create;
      Body.AddPair('categories', TJSONNumber.Create(Summary.Categories));
      Body.AddPair('units', TJSONNumber.Create(Summary.Units));
      Body.AddPair('products', TJSONNumber.Create(Summary.Products));
      Body.AddPair('active_products', TJSONNumber.Create(Summary.ActiveProducts));
      Items := TJSONArray.Create; Body.AddPair('products_by_category', Items);
      for I := 0 to High(Summary.ProductsByCategory) do
      begin
        Item := TJSONObject.Create;
        Item.AddPair('category', Summary.ProductsByCategory[I].CategoryName);
        Item.AddPair('count', TJSONNumber.Create(Summary.ProductsByCategory[I].Count));
        Items.AddElement(Item);
      end;
      WriteJson(AResponse, 200, Body); Exit;
    end;
    if IsCompany and (Route = 'products') and (Length(Segments) = 7) and (Segments[6] = 'images') then
    begin
      if Method = 'GET' then
      begin
        Images := Service.ListImages(Token, Scope, Segments[5], ARequestId, Origin);
        Items := TJSONArray.Create;
        for Image in Images do Items.AddElement(ImageJson(Image));
        WriteJson(AResponse, 200, ListEnvelope(Items, 1, Length(Images), Length(Images))); Exit;
      end;
      if Method <> 'POST' then MethodNotAllowed(AResponse, 'GET, POST');
      Body := ReadJsonObject(ARequest, MaxImageUploadBytes);
      try
        RequireOnlyFields(Body, ['media_type', 'data_base64']);
        Data := TextField(Body, 'data_base64');
        if (Data = '') or (Length(Data) mod 4 <> 0) then raise EResourceValidation.Create('invalid_field:data_base64');
        for C in Data do
          if not CharInSet(C, ['A'..'Z', 'a'..'z', '0'..'9', '+', '/', '=']) then
            raise EResourceValidation.Create('invalid_field:data_base64');
        Bytes := TNetEncoding.Base64.DecodeStringToBytes(Data);
        Image := Service.AddImage(Token, Scope, Segments[5], TextField(Body, 'media_type'), Bytes,
          ARequestId, Origin);
      finally Body.Free; end;
      AResponse.CustomHeaders.Values['Location'] :=
        Format('/v1/companies/%s/product-images/%s/content', [Scope.CompanyId, Image.Id]);
      WriteJson(AResponse, 201, ImageJson(Image)); Exit;
    end;
    if IsCompany and (Route = 'product-images') and (Length(Segments) >= 6) then
    begin
      if (Length(Segments) = 7) and (Segments[6] = 'content') then
      begin
        if Method <> 'GET' then MethodNotAllowed(AResponse, 'GET');
        Bytes := Service.ImageContent(Token, Scope, Segments[5], Image, ARequestId, Origin);
        AResponse.ResponseNo := 200;
        AResponse.ContentType := Image.MediaType;
        AResponse.CharSet := '';
        AResponse.CustomHeaders.Values['X-Content-Type-Options'] := 'nosniff';
        AResponse.ContentStream := TBytesStream.Create(Bytes);
        AResponse.FreeContentStream := True;
        Exit;
      end;
      if Length(Segments) <> 6 then raise ERecordNotFound.Create('not_found');
      if Method <> 'DELETE' then MethodNotAllowed(AResponse, 'DELETE');
      Service.DeleteImage(Token, Scope, Segments[5], ARequestId, Origin);
      AResponse.ResponseNo := 204; AResponse.ContentText := ''; Exit;
    end;
    if not IsCompany and (Route = 'menu-view') and (Length(Segments) = 5) then
    begin
      if Method <> 'GET' then MethodNotAllowed(AResponse, 'GET');
      Channel := ARequest.Params.Values['channel'];
      At := ARequest.Params.Values['at'];
      if At = '' then At := DateToISO8601(TTimeZone.Local.ToUniversalTime(Now), True);
      MenuItems := Service.MenuView(Token, Scope, Channel, At, ARequestId, Origin);
      Items := TJSONArray.Create;
      for MenuItem in MenuItems do
      begin
        Item := TJSONObject.Create;
        Item.AddPair('menu_id', MenuItem.MenuId); Item.AddPair('menu_name', MenuItem.MenuName);
        Item.AddPair('product_id', MenuItem.ProductId); Item.AddPair('code', MenuItem.Code);
        Item.AddPair('description', MenuItem.Description); Item.AddPair('category', MenuItem.CategoryName);
        Item.AddPair('unit', MenuItem.UnitCode); Item.AddPair('position', TJSONNumber.Create(MenuItem.Position));
        if MenuItem.HasPrice then Item.AddPair('amount_cents', TJSONNumber.Create(MenuItem.AmountCents))
        else Item.AddPair('amount_cents', TJSONNull.Create);
        if MenuItem.ImageId <> '' then Item.AddPair('image_id', MenuItem.ImageId)
        else Item.AddPair('image_id', TJSONNull.Create);
        Items.AddElement(Item);
      end;
      Body := TJSONObject.Create;
      Body.AddPair('channel', Channel);
      Body.AddPair('at', TResourceValidator.NormalizeInstant(At));
      Body.AddPair('currency', 'BRL');
      Body.AddPair('items', Items);
      WriteJson(AResponse, 200, Body); Exit;
    end;
    // ---- Cadastros genéricos ---------------------------------------------
    if IsCompany then
    begin
      if not TResourceCatalog.Find(rsCompany, Route, Rule) then raise ERecordNotFound.Create('not_found');
    end
    else if not TResourceCatalog.Find(rsEstablishment, Route, Rule) then
      raise ERecordNotFound.Create('not_found');
    if Length(Segments) > 6 then raise ERecordNotFound.Create('not_found');
    Id := '';
    if Length(Segments) = 6 then Id := Segments[5];
    if (Length(Segments) = 6) and (Id = '') then raise ERecordNotFound.Create('not_found');
    if Id = '' then
    begin
      if Method = 'GET' then
      begin
        Query := TRecordQuery.Default;
        ReadPaging(ARequest, Query.Page, Query.PageSize, Query.Active);
        Query.Search := ARequest.Params.Values['q'];
        Query.Filters := ReadFilters(ARequest, Rule);
        // sort=campo (ascendente) ou sort=-campo (descendente); validado contra a regra do recurso.
        Query.SortField := ARequest.Params.Values['sort'];
        if Query.SortField.StartsWith('-') then
        begin
          Query.SortDescending := True;
          Query.SortField := Query.SortField.Substring(1);
        end;
        Page := Service.List(Token, Rule, Scope, Query, ARequestId, Origin);
        Items := TJSONArray.Create;
        for Row in Page.Items do Items.AddElement(RowJson(Rule, Row));
        WriteJson(AResponse, 200, ListEnvelope(Items, Page.Page, Page.PageSize, Page.Total)); Exit;
      end;
      if Method <> 'POST' then MethodNotAllowed(AResponse, 'GET, POST');
      Body := ReadJsonObject(ARequest);
      try Row := Service.CreateRow(Token, Rule, Scope, ToRawValues(Body), ARequestId, Origin);
      finally Body.Free; end;
      AResponse.CustomHeaders.Values['Location'] := ARequest.Document + '/' + Row.Id;
      WriteEtag(AResponse, Row.Version);
      WriteJson(AResponse, 201, RowJson(Rule, Row)); Exit;
    end;
    if Method = 'GET' then
      Row := Service.Read(Token, Rule, Scope, Id, ARequestId, Origin)
    else if Method = 'PUT' then
    begin
      I := ReadIfMatch(ARequest);
      Body := ReadJsonObject(ARequest);
      try Row := Service.UpdateRow(Token, Rule, Scope, Id, ToRawValues(Body), I, ARequestId, Origin);
      finally Body.Free; end;
    end
    else MethodNotAllowed(AResponse, 'GET, PUT');
    WriteEtag(AResponse, Row.Version);
    WriteJson(AResponse, 200, RowJson(Rule, Row));
  finally
    Service.Free;
  end;
end;

end.
