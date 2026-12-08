unit RhemAliceFood.Api.Catalog.OptionGroupItemsController;

// Rotas de opção: /v1/companies/:company_id/option-group-items[/{id}]

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TOptionGroupItemsController = class(TApiController)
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
  System.JSON, RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.OptionGroupItem,
  RhemAliceFood.Application.Catalog.ListOptionGroupItems,
  RhemAliceFood.Application.Catalog.GetOptionGroupItem,
  RhemAliceFood.Application.Catalog.CreateOptionGroupItem,
  RhemAliceFood.Application.Catalog.UpdateOptionGroupItem,
  RhemAliceFood.Application.Catalog.DeleteOptionGroupItem,
  RhemAliceFood.Api.Catalog.OptionGroupItemContracts,
  RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Core.Resources;

procedure TOptionGroupItemsController.RegisterRoutes;
begin
  THorse.Get('/v1/companies/:company_id/option-group-items', List);
  THorse.Post('/v1/companies/:company_id/option-group-items', Post);
  THorse.Get('/v1/companies/:company_id/option-group-items/:id', Get);
  THorse.Put('/v1/companies/:company_id/option-group-items/:id', Put);
  THorse.Delete('/v1/companies/:company_id/option-group-items/:id', Delete);
end;

procedure TOptionGroupItemsController.List(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Query: TListQuery;
  Found: TListResult<TOptionGroupItem>;
  Item: TOptionGroupItem;
  Items: TJSONArray;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Query := ReadListQuery(Req, ['option_group_id', 'product_id'], []);
  Found := TApiScope.Resolve<TListOptionGroupItems>(Req).Execute(BearerToken(Req), ScopeId, Query, Context.RequestId,
    Context.RemoteIp);
  Items := TJSONArray.Create;
  for Item in Found.Items do
    Items.AddElement(OptionGroupItemResponse(Item));
  WriteJson(Res, 200, ListEnvelope(Items, Query.Page, Query.PageSize, Found.Total));
end;

procedure TOptionGroupItemsController.Get(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Found: TOptionGroupItem;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Found := TApiScope.Resolve<TGetOptionGroupItem>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
    Context.RequestId, Context.RemoteIp);
  WriteEtag(Res, Found.Version);
  WriteJson(Res, 200, OptionGroupItemResponse(Found));
end;

procedure TOptionGroupItemsController.Post(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Body: TJSONObject;
  Saved: TOptionGroupItem;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TCreateOptionGroupItem>(Req).Execute(BearerToken(Req), ScopeId, ParseOptionGroupItem(Body, False),
      Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', Req.RawWebRequest.PathInfo + '/' + Saved.Id);
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 201, OptionGroupItemResponse(Saved));
end;

procedure TOptionGroupItemsController.Put(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
  Body: TJSONObject;
  Saved: TOptionGroupItem;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TUpdateOptionGroupItem>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
      ParseOptionGroupItem(Body, True), Expected, Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 200, OptionGroupItemResponse(Saved));
end;

procedure TOptionGroupItemsController.Delete(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  TApiScope.Resolve<TDeleteOptionGroupItem>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'], Expected,
    Context.RequestId, Context.RemoteIp);
  WriteNoContent(Res);
end;

end.
