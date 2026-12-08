unit RhemAliceFood.Api.Stock.StockRecipesController;

// Rotas de ficha técnica: /v1/establishments/:establishment_id/stock-recipes[/{id}]

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TStockRecipesController = class(TApiController)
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
  System.JSON, RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.StockRecipe,
  RhemAliceFood.Application.Stock.ListStockRecipes,
  RhemAliceFood.Application.Stock.GetStockRecipe,
  RhemAliceFood.Application.Stock.CreateStockRecipe,
  RhemAliceFood.Application.Stock.UpdateStockRecipe,
  RhemAliceFood.Application.Stock.DeleteStockRecipe,
  RhemAliceFood.Api.Stock.StockRecipeContracts,
  RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Core.Resources;

procedure TStockRecipesController.RegisterRoutes;
begin
  THorse.Get('/v1/establishments/:establishment_id/stock-recipes', List);
  THorse.Post('/v1/establishments/:establishment_id/stock-recipes', Post);
  THorse.Get('/v1/establishments/:establishment_id/stock-recipes/:id', Get);
  THorse.Put('/v1/establishments/:establishment_id/stock-recipes/:id', Put);
  THorse.Delete('/v1/establishments/:establishment_id/stock-recipes/:id', Delete);
end;

procedure TStockRecipesController.List(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Query: TListQuery;
  Found: TListResult<TStockRecipe>;
  Item: TStockRecipe;
  Items: TJSONArray;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Query := ReadListQuery(Req, ['product_id'], []);
  Found := TApiScope.Resolve<TListStockRecipes>(Req).Execute(BearerToken(Req), ScopeId, Query, Context.RequestId,
    Context.RemoteIp);
  Items := TJSONArray.Create;
  for Item in Found.Items do
    Items.AddElement(StockRecipeResponse(Item));
  WriteJson(Res, 200, ListEnvelope(Items, Query.Page, Query.PageSize, Found.Total));
end;

procedure TStockRecipesController.Get(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Found: TStockRecipe;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Found := TApiScope.Resolve<TGetStockRecipe>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
    Context.RequestId, Context.RemoteIp);
  WriteEtag(Res, Found.Version);
  WriteJson(Res, 200, StockRecipeResponse(Found));
end;

procedure TStockRecipesController.Post(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Body: TJSONObject;
  Saved: TStockRecipe;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TCreateStockRecipe>(Req).Execute(BearerToken(Req), ScopeId, ParseStockRecipe(Body, False),
      Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', Req.RawWebRequest.PathInfo + '/' + Saved.Id);
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 201, StockRecipeResponse(Saved));
end;

procedure TStockRecipesController.Put(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
  Body: TJSONObject;
  Saved: TStockRecipe;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TUpdateStockRecipe>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
      ParseStockRecipe(Body, True), Expected, Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 200, StockRecipeResponse(Saved));
end;

procedure TStockRecipesController.Delete(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  TApiScope.Resolve<TDeleteStockRecipe>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'], Expected,
    Context.RequestId, Context.RemoteIp);
  WriteNoContent(Res);
end;

end.
