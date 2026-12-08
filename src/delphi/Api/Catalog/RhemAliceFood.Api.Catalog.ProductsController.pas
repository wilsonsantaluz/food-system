unit RhemAliceFood.Api.Catalog.ProductsController;

// Rotas de produto: /v1/companies/:company_id/products[/{id}]

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TProductsController = class(TApiController)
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
  System.JSON, RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.Product,
  RhemAliceFood.Application.Catalog.ListProducts,
  RhemAliceFood.Application.Catalog.GetProduct,
  RhemAliceFood.Application.Catalog.CreateProduct,
  RhemAliceFood.Application.Catalog.UpdateProduct,
  RhemAliceFood.Application.Catalog.DeleteProduct,
  RhemAliceFood.Api.Catalog.ProductContracts,
  RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Core.Resources;

procedure TProductsController.RegisterRoutes;
begin
  THorse.Get('/v1/companies/:company_id/products', List);
  THorse.Post('/v1/companies/:company_id/products', Post);
  THorse.Get('/v1/companies/:company_id/products/:id', Get);
  THorse.Put('/v1/companies/:company_id/products/:id', Put);
  THorse.Delete('/v1/companies/:company_id/products/:id', Delete);
end;

procedure TProductsController.List(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Query: TListQuery;
  Found: TListResult<TProduct>;
  Item: TProduct;
  Items: TJSONArray;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Query := ReadListQuery(Req, ['category_id', 'unit_id'], []);
  Found := TApiScope.Resolve<TListProducts>(Req).Execute(BearerToken(Req), ScopeId, Query, Context.RequestId,
    Context.RemoteIp);
  Items := TJSONArray.Create;
  for Item in Found.Items do
    Items.AddElement(ProductResponse(Item));
  WriteJson(Res, 200, ListEnvelope(Items, Query.Page, Query.PageSize, Found.Total));
end;

procedure TProductsController.Get(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Found: TProduct;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Found := TApiScope.Resolve<TGetProduct>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
    Context.RequestId, Context.RemoteIp);
  WriteEtag(Res, Found.Version);
  WriteJson(Res, 200, ProductResponse(Found));
end;

procedure TProductsController.Post(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Body: TJSONObject;
  Saved: TProduct;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TCreateProduct>(Req).Execute(BearerToken(Req), ScopeId, ParseProduct(Body, False),
      Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', Req.RawWebRequest.PathInfo + '/' + Saved.Id);
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 201, ProductResponse(Saved));
end;

procedure TProductsController.Put(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
  Body: TJSONObject;
  Saved: TProduct;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TUpdateProduct>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
      ParseProduct(Body, True), Expected, Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 200, ProductResponse(Saved));
end;

procedure TProductsController.Delete(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  TApiScope.Resolve<TDeleteProduct>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'], Expected,
    Context.RequestId, Context.RemoteIp);
  WriteNoContent(Res);
end;

end.
