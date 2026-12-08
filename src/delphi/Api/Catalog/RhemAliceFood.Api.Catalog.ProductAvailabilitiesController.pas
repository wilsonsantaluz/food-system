unit RhemAliceFood.Api.Catalog.ProductAvailabilitiesController;

// Rotas de disponibilidade: /v1/establishments/:establishment_id/product-availability[/{id}]

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TProductAvailabilitiesController = class(TApiController)
  private
    procedure List(Req: THorseRequest; Res: THorseResponse);
    procedure Get(Req: THorseRequest; Res: THorseResponse);
    procedure Post(Req: THorseRequest; Res: THorseResponse);
    procedure Put(Req: THorseRequest; Res: THorseResponse);
    procedure Delete(Req: THorseRequest; Res: THorseResponse);
  public
    procedure RegisterRoutes; override;
  end;

implementation

uses
  System.JSON, RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.ProductAvailability,
  RhemAliceFood.Application.Catalog.ListProductAvailabilities,
  RhemAliceFood.Application.Catalog.GetProductAvailability,
  RhemAliceFood.Application.Catalog.CreateProductAvailability,
  RhemAliceFood.Application.Catalog.UpdateProductAvailability,
  RhemAliceFood.Application.Catalog.DeleteProductAvailability,
  RhemAliceFood.Api.Catalog.ProductAvailabilityContracts,
  RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Core.Resources;

procedure TProductAvailabilitiesController.RegisterRoutes;
begin
  THorse.Get('/v1/establishments/:establishment_id/product-availability', List);
  THorse.Post('/v1/establishments/:establishment_id/product-availability', Post);
  THorse.Get('/v1/establishments/:establishment_id/product-availability/:id', Get);
  THorse.Put('/v1/establishments/:establishment_id/product-availability/:id', Put);
  THorse.Delete('/v1/establishments/:establishment_id/product-availability/:id', Delete);
end;

procedure TProductAvailabilitiesController.List(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Query: TListQuery;
  Found: TListResult<TProductAvailability>;
  Item: TProductAvailability;
  Items: TJSONArray;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Query := ReadListQuery(Req, ['product_id'], []);
  Found := TApiScope.Resolve<TListProductAvailabilities>(Req).Execute(BearerToken(Req), ScopeId, Query, Context.RequestId,
    Context.RemoteIp);
  Items := TJSONArray.Create;
  for Item in Found.Items do
    Items.AddElement(ProductAvailabilityResponse(Item));
  WriteJson(Res, 200, ListEnvelope(Items, Query.Page, Query.PageSize, Found.Total));
end;

procedure TProductAvailabilitiesController.Get(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Found: TProductAvailability;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Found := TApiScope.Resolve<TGetProductAvailability>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
    Context.RequestId, Context.RemoteIp);
  WriteEtag(Res, Found.Version);
  WriteJson(Res, 200, ProductAvailabilityResponse(Found));
end;

procedure TProductAvailabilitiesController.Post(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Body: TJSONObject;
  Saved: TProductAvailability;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TCreateProductAvailability>(Req).Execute(BearerToken(Req), ScopeId, ParseProductAvailability(Body, False),
      Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', Req.RawWebRequest.PathInfo + '/' + Saved.Id);
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 201, ProductAvailabilityResponse(Saved));
end;

procedure TProductAvailabilitiesController.Put(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
  Body: TJSONObject;
  Saved: TProductAvailability;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TUpdateProductAvailability>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
      ParseProductAvailability(Body, True), Expected, Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 200, ProductAvailabilityResponse(Saved));
end;

procedure TProductAvailabilitiesController.Delete(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  TApiScope.Resolve<TDeleteProductAvailability>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'], Expected,
    Context.RequestId, Context.RemoteIp);
  WriteNoContent(Res);
end;

end.
