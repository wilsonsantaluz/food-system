unit RhemAliceFood.Api.Catalog.OptionGroupsController;

// Rotas de pergunta: /v1/companies/:company_id/option-groups[/{id}]

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TOptionGroupsController = class(TApiController)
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
  System.JSON, RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.OptionGroup,
  RhemAliceFood.Application.Catalog.ListOptionGroups,
  RhemAliceFood.Application.Catalog.GetOptionGroup,
  RhemAliceFood.Application.Catalog.CreateOptionGroup,
  RhemAliceFood.Application.Catalog.UpdateOptionGroup,
  RhemAliceFood.Application.Catalog.DeleteOptionGroup,
  RhemAliceFood.Api.Catalog.OptionGroupContracts,
  RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Core.Resources;

procedure TOptionGroupsController.RegisterRoutes;
begin
  THorse.Get('/v1/companies/:company_id/option-groups', List);
  THorse.Post('/v1/companies/:company_id/option-groups', Post);
  THorse.Get('/v1/companies/:company_id/option-groups/:id', Get);
  THorse.Put('/v1/companies/:company_id/option-groups/:id', Put);
  THorse.Delete('/v1/companies/:company_id/option-groups/:id', Delete);
end;

procedure TOptionGroupsController.List(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Query: TListQuery;
  Found: TListResult<TOptionGroup>;
  Item: TOptionGroup;
  Items: TJSONArray;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Query := ReadListQuery(Req, [], []);
  Found := TApiScope.Resolve<TListOptionGroups>(Req).Execute(BearerToken(Req), ScopeId, Query, Context.RequestId,
    Context.RemoteIp);
  Items := TJSONArray.Create;
  for Item in Found.Items do
    Items.AddElement(OptionGroupResponse(Item));
  WriteJson(Res, 200, ListEnvelope(Items, Query.Page, Query.PageSize, Found.Total));
end;

procedure TOptionGroupsController.Get(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Found: TOptionGroup;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Found := TApiScope.Resolve<TGetOptionGroup>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
    Context.RequestId, Context.RemoteIp);
  WriteEtag(Res, Found.Version);
  WriteJson(Res, 200, OptionGroupResponse(Found));
end;

procedure TOptionGroupsController.Post(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Body: TJSONObject;
  Saved: TOptionGroup;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TCreateOptionGroup>(Req).Execute(BearerToken(Req), ScopeId, ParseOptionGroup(Body, False),
      Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', Req.RawWebRequest.PathInfo + '/' + Saved.Id);
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 201, OptionGroupResponse(Saved));
end;

procedure TOptionGroupsController.Put(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
  Body: TJSONObject;
  Saved: TOptionGroup;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TUpdateOptionGroup>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
      ParseOptionGroup(Body, True), Expected, Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 200, OptionGroupResponse(Saved));
end;

procedure TOptionGroupsController.Delete(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  TApiScope.Resolve<TDeleteOptionGroup>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'], Expected,
    Context.RequestId, Context.RemoteIp);
  WriteNoContent(Res);
end;

end.
