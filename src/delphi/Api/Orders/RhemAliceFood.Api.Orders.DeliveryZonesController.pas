unit RhemAliceFood.Api.Orders.DeliveryZonesController;

// Rotas de região de entrega: /v1/establishments/:establishment_id/delivery-zones[/{id}]

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TDeliveryZonesController = class(TApiController)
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
  System.JSON, RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Orders.DeliveryZone,
  RhemAliceFood.Application.Orders.ListDeliveryZones,
  RhemAliceFood.Application.Orders.GetDeliveryZone,
  RhemAliceFood.Application.Orders.CreateDeliveryZone,
  RhemAliceFood.Application.Orders.UpdateDeliveryZone,
  RhemAliceFood.Application.Orders.DeleteDeliveryZone,
  RhemAliceFood.Api.Orders.DeliveryZoneContracts,
  RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Core.Resources;

procedure TDeliveryZonesController.RegisterRoutes;
begin
  THorse.Get('/v1/establishments/:establishment_id/delivery-zones', List);
  THorse.Post('/v1/establishments/:establishment_id/delivery-zones', Post);
  THorse.Get('/v1/establishments/:establishment_id/delivery-zones/:id', Get);
  THorse.Put('/v1/establishments/:establishment_id/delivery-zones/:id', Put);
  THorse.Delete('/v1/establishments/:establishment_id/delivery-zones/:id', Delete);
end;

procedure TDeliveryZonesController.List(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Query: TListQuery;
  Found: TListResult<TDeliveryZone>;
  Item: TDeliveryZone;
  Items: TJSONArray;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Query := ReadListQuery(Req, [], []);
  Found := TApiScope.Resolve<TListDeliveryZones>(Req).Execute(BearerToken(Req), ScopeId, Query, Context.RequestId,
    Context.RemoteIp);
  Items := TJSONArray.Create;
  for Item in Found.Items do
    Items.AddElement(DeliveryZoneResponse(Item));
  WriteJson(Res, 200, ListEnvelope(Items, Query.Page, Query.PageSize, Found.Total));
end;

procedure TDeliveryZonesController.Get(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Found: TDeliveryZone;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Found := TApiScope.Resolve<TGetDeliveryZone>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
    Context.RequestId, Context.RemoteIp);
  WriteEtag(Res, Found.Version);
  WriteJson(Res, 200, DeliveryZoneResponse(Found));
end;

procedure TDeliveryZonesController.Post(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Body: TJSONObject;
  Saved: TDeliveryZone;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TCreateDeliveryZone>(Req).Execute(BearerToken(Req), ScopeId, ParseDeliveryZone(Body, False),
      Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', Req.RawWebRequest.PathInfo + '/' + Saved.Id);
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 201, DeliveryZoneResponse(Saved));
end;

procedure TDeliveryZonesController.Put(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
  Body: TJSONObject;
  Saved: TDeliveryZone;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TUpdateDeliveryZone>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
      ParseDeliveryZone(Body, True), Expected, Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 200, DeliveryZoneResponse(Saved));
end;

procedure TDeliveryZonesController.Delete(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  TApiScope.Resolve<TDeleteDeliveryZone>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'], Expected,
    Context.RequestId, Context.RemoteIp);
  WriteNoContent(Res);
end;

end.
