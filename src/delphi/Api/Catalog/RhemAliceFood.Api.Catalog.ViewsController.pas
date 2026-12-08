unit RhemAliceFood.Api.Catalog.ViewsController;

// Rotas de resumo, cardápio vigente e imagens:
//   GET        /v1/companies/{c}/catalog-summary
//   GET, POST  /v1/companies/{c}/products/{id}/images
//   GET        /v1/companies/{c}/product-images/{id}/content
//   DELETE     /v1/companies/{c}/product-images/{id}
//   GET        /v1/establishments/{e}/menu-view?channel=salon&at=...

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TCatalogViewsController = class(TApiController)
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
  System.SysUtils, System.JSON, System.NetEncoding, System.DateUtils,
  RhemAliceFood.Domain.Catalog.Views, RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Core.Formats,
  RhemAliceFood.Application.Catalog.GetCatalogSummary, RhemAliceFood.Application.Catalog.GetMenuView,
  RhemAliceFood.Application.Catalog.ListProductImages, RhemAliceFood.Application.Catalog.AddProductImage,
  RhemAliceFood.Application.Catalog.GetProductImageContent,
  RhemAliceFood.Application.Catalog.DeleteProductImage, RhemAliceFood.Api.Catalog.ViewsContracts,
  RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Core.Resources;

procedure TCatalogViewsController.RegisterRoutes;
begin
  THorse.Get('/v1/companies/:company_id/catalog-summary', Summary);
  THorse.Get('/v1/companies/:company_id/products/:id/images', ListImages);
  THorse.Post('/v1/companies/:company_id/products/:id/images', AddImage);
  THorse.Get('/v1/companies/:company_id/product-images/:id/content', ImageContent);
  THorse.Delete('/v1/companies/:company_id/product-images/:id', DeleteImage);
  THorse.Get('/v1/establishments/:establishment_id/menu-view', MenuView);
end;

procedure TCatalogViewsController.Summary(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  CompanyId: string;
begin
  CompanyId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  WriteJson(Res, 200, SummaryResponse(TApiScope.Resolve<TGetCatalogSummary>(Req).Execute(BearerToken(Req),
    CompanyId, Context.RequestId, Context.RemoteIp)));
end;

procedure TCatalogViewsController.ListImages(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  CompanyId: string;
  Images: TArray<TProductImage>;
  Image: TProductImage;
  Items: TJSONArray;
begin
  CompanyId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Images := TApiScope.Resolve<TListProductImages>(Req).Execute(BearerToken(Req), CompanyId, Req.Params['id'],
    Context.RequestId, Context.RemoteIp);
  Items := TJSONArray.Create;
  for Image in Images do
    Items.AddElement(ImageResponse(Image));
  WriteJson(Res, 200, ListEnvelope(Items, 1, Length(Images), Length(Images)));
end;

procedure TCatalogViewsController.AddImage(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  CompanyId, Data: string;
  Body: TJSONObject;
  Image: TProductImage;
  C: Char;
begin
  CompanyId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req, MaxImageUploadBytes);
  try
    RequireOnlyFields(Body, ['media_type', 'data_base64']);
    Data := TextField(Body, 'data_base64');
    if (Data = '') or (Length(Data) mod 4 <> 0) then
      raise EDomainValidation.Create('invalid_field:data_base64');
    for C in Data do
      if not CharInSet(C, ['A'..'Z', 'a'..'z', '0'..'9', '+', '/', '=']) then
        raise EDomainValidation.Create('invalid_field:data_base64');
    Image := TApiScope.Resolve<TAddProductImage>(Req).Execute(BearerToken(Req), CompanyId, Req.Params['id'],
      TextField(Body, 'media_type'), TNetEncoding.Base64.DecodeStringToBytes(Data), Context.RequestId,
      Context.RemoteIp);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', Format('/v1/companies/%s/product-images/%s/content', [CompanyId, Image.Id]));
  WriteJson(Res, 201, ImageResponse(Image));
end;

procedure TCatalogViewsController.ImageContent(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  CompanyId: string;
  Image: TProductImage;
  Bytes: TBytes;
begin
  CompanyId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Bytes := TApiScope.Resolve<TGetProductImageContent>(Req).Execute(BearerToken(Req), CompanyId, Req.Params['id'],
    Image, Context.RequestId, Context.RemoteIp);
  Res.AddHeader('X-Content-Type-Options', 'nosniff');
  Res.ContentType(Image.MediaType);
  Res.Status(200).Send(Bytes);
end;

procedure TCatalogViewsController.DeleteImage(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  CompanyId: string;
begin
  CompanyId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  TApiScope.Resolve<TDeleteProductImage>(Req).Execute(BearerToken(Req), CompanyId, Req.Params['id'],
    Context.RequestId, Context.RemoteIp);
  WriteNoContent(Res);
end;

procedure TCatalogViewsController.MenuView(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  EstablishmentId, Channel, At: string;
  Items: TArray<TMenuViewItem>;
begin
  EstablishmentId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Channel := QueryValue(Req, 'channel');
  At := QueryValue(Req, 'at');
  if At = '' then
    At := DateToISO8601(TTimeZone.Local.ToUniversalTime(Now), True);
  Items := TApiScope.Resolve<TGetMenuView>(Req).Execute(BearerToken(Req), EstablishmentId, Channel, At,
    Context.RequestId, Context.RemoteIp);
  WriteJson(Res, 200, MenuViewResponse(Channel, TResourceValidator.NormalizeInstant(At), Items));
end;

end.
