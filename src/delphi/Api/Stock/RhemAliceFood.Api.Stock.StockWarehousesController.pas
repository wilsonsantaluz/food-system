unit RhemAliceFood.Api.Stock.StockWarehousesController;

// Rotas de depósito: /v1/establishments/:establishment_id/stock-warehouses[/{id}]

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TStockWarehousesController = class(TApiController)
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
  System.JSON, RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.StockWarehouse,
  RhemAliceFood.Application.Stock.ListStockWarehouses,
  RhemAliceFood.Application.Stock.GetStockWarehouse,
  RhemAliceFood.Application.Stock.CreateStockWarehouse,
  RhemAliceFood.Application.Stock.UpdateStockWarehouse,
  RhemAliceFood.Application.Stock.DeleteStockWarehouse,
  RhemAliceFood.Api.Stock.StockWarehouseContracts,
  RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Core.Resources;

procedure TStockWarehousesController.RegisterRoutes;
begin
  THorse.Get('/v1/establishments/:establishment_id/stock-warehouses', List);
  THorse.Post('/v1/establishments/:establishment_id/stock-warehouses', Post);
  THorse.Get('/v1/establishments/:establishment_id/stock-warehouses/:id', Get);
  THorse.Put('/v1/establishments/:establishment_id/stock-warehouses/:id', Put);
  THorse.Delete('/v1/establishments/:establishment_id/stock-warehouses/:id', Delete);
end;

procedure TStockWarehousesController.List(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Query: TListQuery;
  Found: TListResult<TStockWarehouse>;
  Item: TStockWarehouse;
  Items: TJSONArray;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Query := ReadListQuery(Req, [], []);
  Found := TApiScope.Resolve<TListStockWarehouses>(Req).Execute(BearerToken(Req), ScopeId, Query, Context.RequestId,
    Context.RemoteIp);
  Items := TJSONArray.Create;
  for Item in Found.Items do
    Items.AddElement(StockWarehouseResponse(Item));
  WriteJson(Res, 200, ListEnvelope(Items, Query.Page, Query.PageSize, Found.Total));
end;

procedure TStockWarehousesController.Get(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Found: TStockWarehouse;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Found := TApiScope.Resolve<TGetStockWarehouse>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
    Context.RequestId, Context.RemoteIp);
  WriteEtag(Res, Found.Version);
  WriteJson(Res, 200, StockWarehouseResponse(Found));
end;

procedure TStockWarehousesController.Post(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Body: TJSONObject;
  Saved: TStockWarehouse;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TCreateStockWarehouse>(Req).Execute(BearerToken(Req), ScopeId, ParseStockWarehouse(Body, False),
      Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', Req.RawWebRequest.PathInfo + '/' + Saved.Id);
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 201, StockWarehouseResponse(Saved));
end;

procedure TStockWarehousesController.Put(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
  Body: TJSONObject;
  Saved: TStockWarehouse;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TUpdateStockWarehouse>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
      ParseStockWarehouse(Body, True), Expected, Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 200, StockWarehouseResponse(Saved));
end;

procedure TStockWarehousesController.Delete(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  TApiScope.Resolve<TDeleteStockWarehouse>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'], Expected,
    Context.RequestId, Context.RemoteIp);
  WriteNoContent(Res);
end;

end.
