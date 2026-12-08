unit RhemAliceFood.Api.Catalog.ProductFiscalsController;

// Rotas de dados fiscais do produto: /v1/companies/:company_id/product-fiscal[/{id}]

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TProductFiscalsController = class(TApiController)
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
  System.JSON, RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.ProductFiscal,
  RhemAliceFood.Application.Catalog.ListProductFiscals,
  RhemAliceFood.Application.Catalog.GetProductFiscal,
  RhemAliceFood.Application.Catalog.CreateProductFiscal,
  RhemAliceFood.Application.Catalog.UpdateProductFiscal,
  RhemAliceFood.Application.Catalog.DeleteProductFiscal,
  RhemAliceFood.Api.Catalog.ProductFiscalContracts,
  RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Core.Resources;

procedure TProductFiscalsController.RegisterRoutes;
begin
  THorse.Get('/v1/companies/:company_id/product-fiscal', List);
  THorse.Post('/v1/companies/:company_id/product-fiscal', Post);
  THorse.Get('/v1/companies/:company_id/product-fiscal/:id', Get);
  THorse.Put('/v1/companies/:company_id/product-fiscal/:id', Put);
  THorse.Delete('/v1/companies/:company_id/product-fiscal/:id', Delete);
end;

procedure TProductFiscalsController.List(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Query: TListQuery;
  Found: TListResult<TProductFiscal>;
  Item: TProductFiscal;
  Items: TJSONArray;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Query := ReadListQuery(Req, ['product_id', 'tax_profile_id'], []);
  Found := TApiScope.Resolve<TListProductFiscals>(Req).Execute(BearerToken(Req), ScopeId, Query, Context.RequestId,
    Context.RemoteIp);
  Items := TJSONArray.Create;
  for Item in Found.Items do
    Items.AddElement(ProductFiscalResponse(Item));
  WriteJson(Res, 200, ListEnvelope(Items, Query.Page, Query.PageSize, Found.Total));
end;

procedure TProductFiscalsController.Get(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Found: TProductFiscal;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Found := TApiScope.Resolve<TGetProductFiscal>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
    Context.RequestId, Context.RemoteIp);
  WriteEtag(Res, Found.Version);
  WriteJson(Res, 200, ProductFiscalResponse(Found));
end;

procedure TProductFiscalsController.Post(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Body: TJSONObject;
  Saved: TProductFiscal;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TCreateProductFiscal>(Req).Execute(BearerToken(Req), ScopeId, ParseProductFiscal(Body, False),
      Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', Req.RawWebRequest.PathInfo + '/' + Saved.Id);
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 201, ProductFiscalResponse(Saved));
end;

procedure TProductFiscalsController.Put(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
  Body: TJSONObject;
  Saved: TProductFiscal;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TUpdateProductFiscal>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
      ParseProductFiscal(Body, True), Expected, Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 200, ProductFiscalResponse(Saved));
end;

procedure TProductFiscalsController.Delete(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  TApiScope.Resolve<TDeleteProductFiscal>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'], Expected,
    Context.RequestId, Context.RemoteIp);
  WriteNoContent(Res);
end;

end.
