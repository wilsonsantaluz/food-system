unit RhemAliceFood.Api.Stock.StockPoliciesController;

// Rotas de política de estoque: /v1/establishments/:establishment_id/stock-policies[/{id}]

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TStockPoliciesController = class(TApiController)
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
  System.JSON, RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.StockPolicy,
  RhemAliceFood.Application.Stock.ListStockPolicies,
  RhemAliceFood.Application.Stock.GetStockPolicy,
  RhemAliceFood.Application.Stock.CreateStockPolicy,
  RhemAliceFood.Application.Stock.UpdateStockPolicy,
  RhemAliceFood.Application.Stock.DeleteStockPolicy,
  RhemAliceFood.Api.Stock.StockPolicyContracts,
  RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Core.Resources;

procedure TStockPoliciesController.RegisterRoutes;
begin
  THorse.Get('/v1/establishments/:establishment_id/stock-policies', List);
  THorse.Post('/v1/establishments/:establishment_id/stock-policies', Post);
  THorse.Get('/v1/establishments/:establishment_id/stock-policies/:id', Get);
  THorse.Put('/v1/establishments/:establishment_id/stock-policies/:id', Put);
  THorse.Delete('/v1/establishments/:establishment_id/stock-policies/:id', Delete);
end;

procedure TStockPoliciesController.List(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Query: TListQuery;
  Found: TListResult<TStockPolicy>;
  Item: TStockPolicy;
  Items: TJSONArray;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Query := ReadListQuery(Req, ['product_id', 'base_unit_id'], []);
  Found := TApiScope.Resolve<TListStockPolicies>(Req).Execute(BearerToken(Req), ScopeId, Query, Context.RequestId,
    Context.RemoteIp);
  Items := TJSONArray.Create;
  for Item in Found.Items do
    Items.AddElement(StockPolicyResponse(Item));
  WriteJson(Res, 200, ListEnvelope(Items, Query.Page, Query.PageSize, Found.Total));
end;

procedure TStockPoliciesController.Get(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Found: TStockPolicy;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Found := TApiScope.Resolve<TGetStockPolicy>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
    Context.RequestId, Context.RemoteIp);
  WriteEtag(Res, Found.Version);
  WriteJson(Res, 200, StockPolicyResponse(Found));
end;

procedure TStockPoliciesController.Post(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Body: TJSONObject;
  Saved: TStockPolicy;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TCreateStockPolicy>(Req).Execute(BearerToken(Req), ScopeId, ParseStockPolicy(Body, False),
      Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', Req.RawWebRequest.PathInfo + '/' + Saved.Id);
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 201, StockPolicyResponse(Saved));
end;

procedure TStockPoliciesController.Put(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
  Body: TJSONObject;
  Saved: TStockPolicy;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TUpdateStockPolicy>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
      ParseStockPolicy(Body, True), Expected, Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 200, StockPolicyResponse(Saved));
end;

procedure TStockPoliciesController.Delete(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  TApiScope.Resolve<TDeleteStockPolicy>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'], Expected,
    Context.RequestId, Context.RemoteIp);
  WriteNoContent(Res);
end;

end.
