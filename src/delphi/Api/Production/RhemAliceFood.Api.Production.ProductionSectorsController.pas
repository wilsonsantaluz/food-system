unit RhemAliceFood.Api.Production.ProductionSectorsController;

// Rotas de setor de produção: /v1/establishments/:establishment_id/production-sectors[/{id}]

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TProductionSectorsController = class(TApiController)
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
  System.JSON, RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Production.ProductionSector,
  RhemAliceFood.Application.Production.ListProductionSectors,
  RhemAliceFood.Application.Production.GetProductionSector,
  RhemAliceFood.Application.Production.CreateProductionSector,
  RhemAliceFood.Application.Production.UpdateProductionSector,
  RhemAliceFood.Application.Production.DeleteProductionSector,
  RhemAliceFood.Api.Production.ProductionSectorContracts,
  RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Core.Resources;

procedure TProductionSectorsController.RegisterRoutes;
begin
  THorse.Get('/v1/establishments/:establishment_id/production-sectors', List);
  THorse.Post('/v1/establishments/:establishment_id/production-sectors', Post);
  THorse.Get('/v1/establishments/:establishment_id/production-sectors/:id', Get);
  THorse.Put('/v1/establishments/:establishment_id/production-sectors/:id', Put);
  THorse.Delete('/v1/establishments/:establishment_id/production-sectors/:id', Delete);
end;

procedure TProductionSectorsController.List(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Query: TListQuery;
  Found: TListResult<TProductionSector>;
  Item: TProductionSector;
  Items: TJSONArray;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Query := ReadListQuery(Req, [], []);
  Found := TApiScope.Resolve<TListProductionSectors>(Req).Execute(BearerToken(Req), ScopeId, Query, Context.RequestId,
    Context.RemoteIp);
  Items := TJSONArray.Create;
  for Item in Found.Items do
    Items.AddElement(ProductionSectorResponse(Item));
  WriteJson(Res, 200, ListEnvelope(Items, Query.Page, Query.PageSize, Found.Total));
end;

procedure TProductionSectorsController.Get(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Found: TProductionSector;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Found := TApiScope.Resolve<TGetProductionSector>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
    Context.RequestId, Context.RemoteIp);
  WriteEtag(Res, Found.Version);
  WriteJson(Res, 200, ProductionSectorResponse(Found));
end;

procedure TProductionSectorsController.Post(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Body: TJSONObject;
  Saved: TProductionSector;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TCreateProductionSector>(Req).Execute(BearerToken(Req), ScopeId, ParseProductionSector(Body, False),
      Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', Req.RawWebRequest.PathInfo + '/' + Saved.Id);
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 201, ProductionSectorResponse(Saved));
end;

procedure TProductionSectorsController.Put(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
  Body: TJSONObject;
  Saved: TProductionSector;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TUpdateProductionSector>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
      ParseProductionSector(Body, True), Expected, Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 200, ProductionSectorResponse(Saved));
end;

procedure TProductionSectorsController.Delete(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
begin
  ScopeId := RouteScope(Req, 'establishment_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  TApiScope.Resolve<TDeleteProductionSector>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'], Expected,
    Context.RequestId, Context.RemoteIp);
  WriteNoContent(Res);
end;

end.
