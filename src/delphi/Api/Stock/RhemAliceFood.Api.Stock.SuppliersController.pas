unit RhemAliceFood.Api.Stock.SuppliersController;

// Rotas de fornecedor: /v1/companies/:company_id/suppliers[/{id}]

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TSuppliersController = class(TApiController)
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
  System.JSON, RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.Supplier,
  RhemAliceFood.Application.Stock.ListSuppliers,
  RhemAliceFood.Application.Stock.GetSupplier,
  RhemAliceFood.Application.Stock.CreateSupplier,
  RhemAliceFood.Application.Stock.UpdateSupplier,
  RhemAliceFood.Application.Stock.DeleteSupplier,
  RhemAliceFood.Api.Stock.SupplierContracts,
  RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Core.Resources;

procedure TSuppliersController.RegisterRoutes;
begin
  THorse.Get('/v1/companies/:company_id/suppliers', List);
  THorse.Post('/v1/companies/:company_id/suppliers', Post);
  THorse.Get('/v1/companies/:company_id/suppliers/:id', Get);
  THorse.Put('/v1/companies/:company_id/suppliers/:id', Put);
  THorse.Delete('/v1/companies/:company_id/suppliers/:id', Delete);
end;

procedure TSuppliersController.List(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Query: TListQuery;
  Found: TListResult<TSupplier>;
  Item: TSupplier;
  Items: TJSONArray;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Query := ReadListQuery(Req, [], ['document']);
  Found := TApiScope.Resolve<TListSuppliers>(Req).Execute(BearerToken(Req), ScopeId, Query, Context.RequestId,
    Context.RemoteIp);
  Items := TJSONArray.Create;
  for Item in Found.Items do
    Items.AddElement(SupplierResponse(Item));
  WriteJson(Res, 200, ListEnvelope(Items, Query.Page, Query.PageSize, Found.Total));
end;

procedure TSuppliersController.Get(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Found: TSupplier;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Found := TApiScope.Resolve<TGetSupplier>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
    Context.RequestId, Context.RemoteIp);
  WriteEtag(Res, Found.Version);
  WriteJson(Res, 200, SupplierResponse(Found));
end;

procedure TSuppliersController.Post(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Body: TJSONObject;
  Saved: TSupplier;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TCreateSupplier>(Req).Execute(BearerToken(Req), ScopeId, ParseSupplier(Body, False),
      Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', Req.RawWebRequest.PathInfo + '/' + Saved.Id);
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 201, SupplierResponse(Saved));
end;

procedure TSuppliersController.Put(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
  Body: TJSONObject;
  Saved: TSupplier;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TUpdateSupplier>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
      ParseSupplier(Body, True), Expected, Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 200, SupplierResponse(Saved));
end;

procedure TSuppliersController.Delete(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  TApiScope.Resolve<TDeleteSupplier>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'], Expected,
    Context.RequestId, Context.RemoteIp);
  WriteNoContent(Res);
end;

end.
