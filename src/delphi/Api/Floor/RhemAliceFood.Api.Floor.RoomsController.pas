unit RhemAliceFood.Api.Floor.RoomsController;

// Rotas de ambiente: /v1/establishments/:establishment_id/rooms[/{id}]

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TRoomsController = class(TApiController)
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
  System.JSON, RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Floor.Room,
  RhemAliceFood.Application.Floor.ListRooms,
  RhemAliceFood.Application.Floor.GetRoom,
  RhemAliceFood.Application.Floor.CreateRoom,
  RhemAliceFood.Application.Floor.UpdateRoom,
  RhemAliceFood.Application.Floor.DeleteRoom,
  RhemAliceFood.Api.Floor.RoomContracts,
  RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Core.Resources;

procedure TRoomsController.RegisterRoutes;
begin
  THorse.Get('/v1/establishments/:establishment_id/rooms', List);
  THorse.Post('/v1/establishments/:establishment_id/rooms', Post);
  THorse.Get('/v1/establishments/:establishment_id/rooms/:id', Get);
  THorse.Put('/v1/establishments/:establishment_id/rooms/:id', Put);
  THorse.Delete('/v1/establishments/:establishment_id/rooms/:id', Delete);
end;

procedure TRoomsController.List(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Query: TListQuery;
  Found: TListResult<TRoom>;
  Item: TRoom;
  Items: TJSONArray;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Query := ReadListQuery(Req, [], []);
  Found := TApiScope.Resolve<TListRooms>(Req).Execute(BearerToken(Req), ScopeId, Query, Context.RequestId,
    Context.RemoteIp);
  Items := TJSONArray.Create;
  for Item in Found.Items do
    Items.AddElement(RoomResponse(Item));
  WriteJson(Res, 200, ListEnvelope(Items, Query.Page, Query.PageSize, Found.Total));
end;

procedure TRoomsController.Get(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Found: TRoom;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Found := TApiScope.Resolve<TGetRoom>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
    Context.RequestId, Context.RemoteIp);
  WriteEtag(Res, Found.Version);
  WriteJson(Res, 200, RoomResponse(Found));
end;

procedure TRoomsController.Post(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Body: TJSONObject;
  Saved: TRoom;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TCreateRoom>(Req).Execute(BearerToken(Req), ScopeId, ParseRoom(Body, False),
      Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', Req.RawWebRequest.PathInfo + '/' + Saved.Id);
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 201, RoomResponse(Saved));
end;

procedure TRoomsController.Put(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
  Body: TJSONObject;
  Saved: TRoom;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TUpdateRoom>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
      ParseRoom(Body, True), Expected, Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 200, RoomResponse(Saved));
end;

procedure TRoomsController.Delete(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  TApiScope.Resolve<TDeleteRoom>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'], Expected,
    Context.RequestId, Context.RemoteIp);
  WriteNoContent(Res);
end;

end.
