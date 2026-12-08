unit RhemAliceFood.Api.Catalog.MenuEntriesController;

// Rotas de item de cardápio: /v1/establishments/:establishment_id/menu-items[/{id}]

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TMenuEntriesController = class(TApiController)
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
  System.JSON, RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.MenuEntry,
  RhemAliceFood.Application.Catalog.ListMenuEntries,
  RhemAliceFood.Application.Catalog.GetMenuEntry,
  RhemAliceFood.Application.Catalog.CreateMenuEntry,
  RhemAliceFood.Application.Catalog.UpdateMenuEntry,
  RhemAliceFood.Application.Catalog.DeleteMenuEntry,
  RhemAliceFood.Api.Catalog.MenuEntryContracts,
  RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Core.Resources;

procedure TMenuEntriesController.RegisterRoutes;
begin
  THorse.Get('/v1/establishments/:establishment_id/menu-items', List);
  THorse.Post('/v1/establishments/:establishment_id/menu-items', Post);
  THorse.Get('/v1/establishments/:establishment_id/menu-items/:id', Get);
  THorse.Put('/v1/establishments/:establishment_id/menu-items/:id', Put);
  THorse.Delete('/v1/establishments/:establishment_id/menu-items/:id', Delete);
end;

procedure TMenuEntriesController.List(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Query: TListQuery;
  Found: TListResult<TMenuEntry>;
  Item: TMenuEntry;
  Items: TJSONArray;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Query := ReadListQuery(Req, ['menu_id', 'product_id'], []);
  Found := TApiScope.Resolve<TListMenuEntries>(Req).Execute(BearerToken(Req), ScopeId, Query, Context.RequestId,
    Context.RemoteIp);
  Items := TJSONArray.Create;
  for Item in Found.Items do
    Items.AddElement(MenuEntryResponse(Item));
  WriteJson(Res, 200, ListEnvelope(Items, Query.Page, Query.PageSize, Found.Total));
end;

procedure TMenuEntriesController.Get(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Found: TMenuEntry;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Found := TApiScope.Resolve<TGetMenuEntry>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
    Context.RequestId, Context.RemoteIp);
  WriteEtag(Res, Found.Version);
  WriteJson(Res, 200, MenuEntryResponse(Found));
end;

procedure TMenuEntriesController.Post(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Body: TJSONObject;
  Saved: TMenuEntry;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TCreateMenuEntry>(Req).Execute(BearerToken(Req), ScopeId, ParseMenuEntry(Body, False),
      Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', Req.RawWebRequest.PathInfo + '/' + Saved.Id);
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 201, MenuEntryResponse(Saved));
end;

procedure TMenuEntriesController.Put(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
  Body: TJSONObject;
  Saved: TMenuEntry;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TUpdateMenuEntry>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
      ParseMenuEntry(Body, True), Expected, Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 200, MenuEntryResponse(Saved));
end;

procedure TMenuEntriesController.Delete(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  TApiScope.Resolve<TDeleteMenuEntry>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'], Expected,
    Context.RequestId, Context.RemoteIp);
  WriteNoContent(Res);
end;

end.
