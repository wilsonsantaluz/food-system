unit RhemAliceFood.Api.Catalog.UnitsOfMeasureController;

// Rotas de unidade de medida: /v1/companies/:company_id/units[/{id}]

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TUnitsOfMeasureController = class(TApiController)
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
  System.JSON, RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.UnitOfMeasure,
  RhemAliceFood.Application.Catalog.ListUnitsOfMeasure,
  RhemAliceFood.Application.Catalog.GetUnitOfMeasure,
  RhemAliceFood.Application.Catalog.CreateUnitOfMeasure,
  RhemAliceFood.Application.Catalog.UpdateUnitOfMeasure,
  RhemAliceFood.Application.Catalog.DeleteUnitOfMeasure,
  RhemAliceFood.Api.Catalog.UnitOfMeasureContracts,
  RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Core.Resources;

procedure TUnitsOfMeasureController.RegisterRoutes;
begin
  THorse.Get('/v1/companies/:company_id/units', List);
  THorse.Post('/v1/companies/:company_id/units', Post);
  THorse.Get('/v1/companies/:company_id/units/:id', Get);
  THorse.Put('/v1/companies/:company_id/units/:id', Put);
  THorse.Delete('/v1/companies/:company_id/units/:id', Delete);
end;

procedure TUnitsOfMeasureController.List(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Query: TListQuery;
  Found: TListResult<TUnitOfMeasure>;
  Item: TUnitOfMeasure;
  Items: TJSONArray;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Query := ReadListQuery(Req, [], []);
  Found := TApiScope.Resolve<TListUnitsOfMeasure>(Req).Execute(BearerToken(Req), ScopeId, Query, Context.RequestId,
    Context.RemoteIp);
  Items := TJSONArray.Create;
  for Item in Found.Items do
    Items.AddElement(UnitOfMeasureResponse(Item));
  WriteJson(Res, 200, ListEnvelope(Items, Query.Page, Query.PageSize, Found.Total));
end;

procedure TUnitsOfMeasureController.Get(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Found: TUnitOfMeasure;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Found := TApiScope.Resolve<TGetUnitOfMeasure>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
    Context.RequestId, Context.RemoteIp);
  WriteEtag(Res, Found.Version);
  WriteJson(Res, 200, UnitOfMeasureResponse(Found));
end;

procedure TUnitsOfMeasureController.Post(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Body: TJSONObject;
  Saved: TUnitOfMeasure;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TCreateUnitOfMeasure>(Req).Execute(BearerToken(Req), ScopeId, ParseUnitOfMeasure(Body, False),
      Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', Req.RawWebRequest.PathInfo + '/' + Saved.Id);
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 201, UnitOfMeasureResponse(Saved));
end;

procedure TUnitsOfMeasureController.Put(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
  Body: TJSONObject;
  Saved: TUnitOfMeasure;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TUpdateUnitOfMeasure>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
      ParseUnitOfMeasure(Body, True), Expected, Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 200, UnitOfMeasureResponse(Saved));
end;

procedure TUnitsOfMeasureController.Delete(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  TApiScope.Resolve<TDeleteUnitOfMeasure>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'], Expected,
    Context.RequestId, Context.RemoteIp);
  WriteNoContent(Res);
end;

end.
