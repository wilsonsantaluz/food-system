unit RhemAliceFood.Api.Catalog.ProductOptionGroupsController;

// Rotas de pergunta do produto: /v1/companies/:company_id/product-option-groups[/{id}]

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TProductOptionGroupsController = class(TApiController)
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
  System.JSON, RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.ProductOptionGroup,
  RhemAliceFood.Application.Catalog.ListProductOptionGroups,
  RhemAliceFood.Application.Catalog.GetProductOptionGroup,
  RhemAliceFood.Application.Catalog.CreateProductOptionGroup,
  RhemAliceFood.Application.Catalog.UpdateProductOptionGroup,
  RhemAliceFood.Application.Catalog.DeleteProductOptionGroup,
  RhemAliceFood.Api.Catalog.ProductOptionGroupContracts,
  RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Core.Resources;

procedure TProductOptionGroupsController.RegisterRoutes;
begin
  THorse.Get('/v1/companies/:company_id/product-option-groups', List);
  THorse.Post('/v1/companies/:company_id/product-option-groups', Post);
  THorse.Get('/v1/companies/:company_id/product-option-groups/:id', Get);
  THorse.Put('/v1/companies/:company_id/product-option-groups/:id', Put);
  THorse.Delete('/v1/companies/:company_id/product-option-groups/:id', Delete);
end;

procedure TProductOptionGroupsController.List(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Query: TListQuery;
  Found: TListResult<TProductOptionGroup>;
  Item: TProductOptionGroup;
  Items: TJSONArray;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Query := ReadListQuery(Req, ['product_id', 'option_group_id'], []);
  Found := TApiScope.Resolve<TListProductOptionGroups>(Req).Execute(BearerToken(Req), ScopeId, Query, Context.RequestId,
    Context.RemoteIp);
  Items := TJSONArray.Create;
  for Item in Found.Items do
    Items.AddElement(ProductOptionGroupResponse(Item));
  WriteJson(Res, 200, ListEnvelope(Items, Query.Page, Query.PageSize, Found.Total));
end;

procedure TProductOptionGroupsController.Get(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Found: TProductOptionGroup;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Found := TApiScope.Resolve<TGetProductOptionGroup>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
    Context.RequestId, Context.RemoteIp);
  WriteEtag(Res, Found.Version);
  WriteJson(Res, 200, ProductOptionGroupResponse(Found));
end;

procedure TProductOptionGroupsController.Post(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Body: TJSONObject;
  Saved: TProductOptionGroup;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TCreateProductOptionGroup>(Req).Execute(BearerToken(Req), ScopeId, ParseProductOptionGroup(Body, False),
      Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', Req.RawWebRequest.PathInfo + '/' + Saved.Id);
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 201, ProductOptionGroupResponse(Saved));
end;

procedure TProductOptionGroupsController.Put(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
  Body: TJSONObject;
  Saved: TProductOptionGroup;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TUpdateProductOptionGroup>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
      ParseProductOptionGroup(Body, True), Expected, Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 200, ProductOptionGroupResponse(Saved));
end;

procedure TProductOptionGroupsController.Delete(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  TApiScope.Resolve<TDeleteProductOptionGroup>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'], Expected,
    Context.RequestId, Context.RemoteIp);
  WriteNoContent(Res);
end;

end.
