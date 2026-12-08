unit RhemAliceFood.Api.Catalog.PricesController;

// Rotas de preço: /v1/establishments/:establishment_id/prices[/{id}]

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TPricesController = class(TApiController)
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
  System.JSON, RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.Price,
  RhemAliceFood.Application.Catalog.ListPrices,
  RhemAliceFood.Application.Catalog.GetPrice,
  RhemAliceFood.Application.Catalog.CreatePrice,
  RhemAliceFood.Application.Catalog.UpdatePrice,
  RhemAliceFood.Application.Catalog.DeletePrice,
  RhemAliceFood.Api.Catalog.PriceContracts,
  RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Core.Resources;

procedure TPricesController.RegisterRoutes;
begin
  THorse.Get('/v1/establishments/:establishment_id/prices', List);
  THorse.Post('/v1/establishments/:establishment_id/prices', Post);
  THorse.Get('/v1/establishments/:establishment_id/prices/:id', Get);
  THorse.Put('/v1/establishments/:establishment_id/prices/:id', Put);
  THorse.Delete('/v1/establishments/:establishment_id/prices/:id', Delete);
end;

procedure TPricesController.List(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Query: TListQuery;
  Found: TListResult<TPrice>;
  Item: TPrice;
  Items: TJSONArray;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Query := ReadListQuery(Req, ['product_id'], ['channel=salon,delivery']);
  Found := TApiScope.Resolve<TListPrices>(Req).Execute(BearerToken(Req), ScopeId, Query, Context.RequestId,
    Context.RemoteIp);
  Items := TJSONArray.Create;
  for Item in Found.Items do
    Items.AddElement(PriceResponse(Item));
  WriteJson(Res, 200, ListEnvelope(Items, Query.Page, Query.PageSize, Found.Total));
end;

procedure TPricesController.Get(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Found: TPrice;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Found := TApiScope.Resolve<TGetPrice>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
    Context.RequestId, Context.RemoteIp);
  WriteEtag(Res, Found.Version);
  WriteJson(Res, 200, PriceResponse(Found));
end;

procedure TPricesController.Post(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Body: TJSONObject;
  Saved: TPrice;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TCreatePrice>(Req).Execute(BearerToken(Req), ScopeId, ParsePrice(Body, False),
      Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', Req.RawWebRequest.PathInfo + '/' + Saved.Id);
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 201, PriceResponse(Saved));
end;

procedure TPricesController.Put(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
  Body: TJSONObject;
  Saved: TPrice;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TUpdatePrice>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
      ParsePrice(Body, True), Expected, Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 200, PriceResponse(Saved));
end;

procedure TPricesController.Delete(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  TApiScope.Resolve<TDeletePrice>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'], Expected,
    Context.RequestId, Context.RemoteIp);
  WriteNoContent(Res);
end;

end.
