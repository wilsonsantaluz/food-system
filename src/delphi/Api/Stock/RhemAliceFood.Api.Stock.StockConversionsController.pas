unit RhemAliceFood.Api.Stock.StockConversionsController;

// Rotas de conversão de unidade: /v1/establishments/:establishment_id/stock-conversions[/{id}]

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TStockConversionsController = class(TApiController)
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
  System.JSON, RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.StockConversion,
  RhemAliceFood.Application.Stock.ListStockConversions,
  RhemAliceFood.Application.Stock.GetStockConversion,
  RhemAliceFood.Application.Stock.CreateStockConversion,
  RhemAliceFood.Application.Stock.UpdateStockConversion,
  RhemAliceFood.Application.Stock.DeleteStockConversion,
  RhemAliceFood.Api.Stock.StockConversionContracts,
  RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Core.Resources;

procedure TStockConversionsController.RegisterRoutes;
begin
  THorse.Get('/v1/establishments/:establishment_id/stock-conversions', List);
  THorse.Post('/v1/establishments/:establishment_id/stock-conversions', Post);
  THorse.Get('/v1/establishments/:establishment_id/stock-conversions/:id', Get);
  THorse.Put('/v1/establishments/:establishment_id/stock-conversions/:id', Put);
  THorse.Delete('/v1/establishments/:establishment_id/stock-conversions/:id', Delete);
end;

procedure TStockConversionsController.List(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Query: TListQuery;
  Found: TListResult<TStockConversion>;
  Item: TStockConversion;
  Items: TJSONArray;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Query := ReadListQuery(Req, ['product_id', 'unit_id'], []);
  Found := TApiScope.Resolve<TListStockConversions>(Req).Execute(BearerToken(Req), ScopeId, Query, Context.RequestId,
    Context.RemoteIp);
  Items := TJSONArray.Create;
  for Item in Found.Items do
    Items.AddElement(StockConversionResponse(Item));
  WriteJson(Res, 200, ListEnvelope(Items, Query.Page, Query.PageSize, Found.Total));
end;

procedure TStockConversionsController.Get(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Found: TStockConversion;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Found := TApiScope.Resolve<TGetStockConversion>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
    Context.RequestId, Context.RemoteIp);
  WriteEtag(Res, Found.Version);
  WriteJson(Res, 200, StockConversionResponse(Found));
end;

procedure TStockConversionsController.Post(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Body: TJSONObject;
  Saved: TStockConversion;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TCreateStockConversion>(Req).Execute(BearerToken(Req), ScopeId, ParseStockConversion(Body, False),
      Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', Req.RawWebRequest.PathInfo + '/' + Saved.Id);
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 201, StockConversionResponse(Saved));
end;

procedure TStockConversionsController.Put(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
  Body: TJSONObject;
  Saved: TStockConversion;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TUpdateStockConversion>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
      ParseStockConversion(Body, True), Expected, Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 200, StockConversionResponse(Saved));
end;

procedure TStockConversionsController.Delete(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  TApiScope.Resolve<TDeleteStockConversion>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'], Expected,
    Context.RequestId, Context.RemoteIp);
  WriteNoContent(Res);
end;

end.
