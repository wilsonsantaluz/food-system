unit RhemAliceFood.Api.Stock.StockRecipeLinesController;

// Rotas de insumo da ficha: /v1/establishments/:establishment_id/stock-recipe-lines[/{id}]

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TStockRecipeLinesController = class(TApiController)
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
  System.JSON, RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.StockRecipeLine,
  RhemAliceFood.Application.Stock.ListStockRecipeLines,
  RhemAliceFood.Application.Stock.GetStockRecipeLine,
  RhemAliceFood.Application.Stock.CreateStockRecipeLine,
  RhemAliceFood.Application.Stock.UpdateStockRecipeLine,
  RhemAliceFood.Application.Stock.DeleteStockRecipeLine,
  RhemAliceFood.Api.Stock.StockRecipeLineContracts,
  RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Core.Resources;

procedure TStockRecipeLinesController.RegisterRoutes;
begin
  THorse.Get('/v1/establishments/:establishment_id/stock-recipe-lines', List);
  THorse.Post('/v1/establishments/:establishment_id/stock-recipe-lines', Post);
  THorse.Get('/v1/establishments/:establishment_id/stock-recipe-lines/:id', Get);
  THorse.Put('/v1/establishments/:establishment_id/stock-recipe-lines/:id', Put);
  THorse.Delete('/v1/establishments/:establishment_id/stock-recipe-lines/:id', Delete);
end;

procedure TStockRecipeLinesController.List(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Query: TListQuery;
  Found: TListResult<TStockRecipeLine>;
  Item: TStockRecipeLine;
  Items: TJSONArray;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Query := ReadListQuery(Req, ['recipe_id', 'component_product_id'], []);
  Found := TApiScope.Resolve<TListStockRecipeLines>(Req).Execute(BearerToken(Req), ScopeId, Query, Context.RequestId,
    Context.RemoteIp);
  Items := TJSONArray.Create;
  for Item in Found.Items do
    Items.AddElement(StockRecipeLineResponse(Item));
  WriteJson(Res, 200, ListEnvelope(Items, Query.Page, Query.PageSize, Found.Total));
end;

procedure TStockRecipeLinesController.Get(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Found: TStockRecipeLine;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Found := TApiScope.Resolve<TGetStockRecipeLine>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
    Context.RequestId, Context.RemoteIp);
  WriteEtag(Res, Found.Version);
  WriteJson(Res, 200, StockRecipeLineResponse(Found));
end;

procedure TStockRecipeLinesController.Post(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Body: TJSONObject;
  Saved: TStockRecipeLine;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TCreateStockRecipeLine>(Req).Execute(BearerToken(Req), ScopeId, ParseStockRecipeLine(Body, False),
      Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', Req.RawWebRequest.PathInfo + '/' + Saved.Id);
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 201, StockRecipeLineResponse(Saved));
end;

procedure TStockRecipeLinesController.Put(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
  Body: TJSONObject;
  Saved: TStockRecipeLine;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TUpdateStockRecipeLine>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
      ParseStockRecipeLine(Body, True), Expected, Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 200, StockRecipeLineResponse(Saved));
end;

procedure TStockRecipeLinesController.Delete(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  TApiScope.Resolve<TDeleteStockRecipeLine>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'], Expected,
    Context.RequestId, Context.RemoteIp);
  WriteNoContent(Res);
end;

end.
