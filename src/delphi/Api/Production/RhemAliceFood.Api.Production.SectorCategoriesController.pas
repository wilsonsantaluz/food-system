unit RhemAliceFood.Api.Production.SectorCategoriesController;

// Rotas de categoria do setor: /v1/establishments/:establishment_id/sector-categories[/{id}]

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TSectorCategoriesController = class(TApiController)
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
  System.JSON, RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Production.SectorCategory,
  RhemAliceFood.Application.Production.ListSectorCategories,
  RhemAliceFood.Application.Production.GetSectorCategory,
  RhemAliceFood.Application.Production.CreateSectorCategory,
  RhemAliceFood.Application.Production.UpdateSectorCategory,
  RhemAliceFood.Application.Production.DeleteSectorCategory,
  RhemAliceFood.Api.Production.SectorCategoryContracts,
  RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Core.Resources;

procedure TSectorCategoriesController.RegisterRoutes;
begin
  THorse.Get('/v1/establishments/:establishment_id/sector-categories', List);
  THorse.Post('/v1/establishments/:establishment_id/sector-categories', Post);
  THorse.Get('/v1/establishments/:establishment_id/sector-categories/:id', Get);
  THorse.Put('/v1/establishments/:establishment_id/sector-categories/:id', Put);
  THorse.Delete('/v1/establishments/:establishment_id/sector-categories/:id', Delete);
end;

procedure TSectorCategoriesController.List(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Query: TListQuery;
  Found: TListResult<TSectorCategory>;
  Item: TSectorCategory;
  Items: TJSONArray;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Query := ReadListQuery(Req, ['category_id', 'production_sector_id'], []);
  Found := TApiScope.Resolve<TListSectorCategories>(Req).Execute(BearerToken(Req), ScopeId, Query, Context.RequestId,
    Context.RemoteIp);
  Items := TJSONArray.Create;
  for Item in Found.Items do
    Items.AddElement(SectorCategoryResponse(Item));
  WriteJson(Res, 200, ListEnvelope(Items, Query.Page, Query.PageSize, Found.Total));
end;

procedure TSectorCategoriesController.Get(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Found: TSectorCategory;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Found := TApiScope.Resolve<TGetSectorCategory>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
    Context.RequestId, Context.RemoteIp);
  WriteEtag(Res, Found.Version);
  WriteJson(Res, 200, SectorCategoryResponse(Found));
end;

procedure TSectorCategoriesController.Post(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Body: TJSONObject;
  Saved: TSectorCategory;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TCreateSectorCategory>(Req).Execute(BearerToken(Req), ScopeId, ParseSectorCategory(Body, False),
      Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', Req.RawWebRequest.PathInfo + '/' + Saved.Id);
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 201, SectorCategoryResponse(Saved));
end;

procedure TSectorCategoriesController.Put(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
  Body: TJSONObject;
  Saved: TSectorCategory;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TUpdateSectorCategory>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
      ParseSectorCategory(Body, True), Expected, Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 200, SectorCategoryResponse(Saved));
end;

procedure TSectorCategoriesController.Delete(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  TApiScope.Resolve<TDeleteSectorCategory>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'], Expected,
    Context.RequestId, Context.RemoteIp);
  WriteNoContent(Res);
end;

end.
