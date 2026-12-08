unit RhemAliceFood.Api.Catalog.TaxProfilesController;

// Rotas de perfil tributário: /v1/companies/:company_id/tax-profiles[/{id}]

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TTaxProfilesController = class(TApiController)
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
  System.JSON, RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.TaxProfile,
  RhemAliceFood.Application.Catalog.ListTaxProfiles,
  RhemAliceFood.Application.Catalog.GetTaxProfile,
  RhemAliceFood.Application.Catalog.CreateTaxProfile,
  RhemAliceFood.Application.Catalog.UpdateTaxProfile,
  RhemAliceFood.Application.Catalog.DeleteTaxProfile,
  RhemAliceFood.Api.Catalog.TaxProfileContracts,
  RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Core.Resources;

procedure TTaxProfilesController.RegisterRoutes;
begin
  THorse.Get('/v1/companies/:company_id/tax-profiles', List);
  THorse.Post('/v1/companies/:company_id/tax-profiles', Post);
  THorse.Get('/v1/companies/:company_id/tax-profiles/:id', Get);
  THorse.Put('/v1/companies/:company_id/tax-profiles/:id', Put);
  THorse.Delete('/v1/companies/:company_id/tax-profiles/:id', Delete);
end;

procedure TTaxProfilesController.List(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Query: TListQuery;
  Found: TListResult<TTaxProfile>;
  Item: TTaxProfile;
  Items: TJSONArray;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Query := ReadListQuery(Req, [], []);
  Found := TApiScope.Resolve<TListTaxProfiles>(Req).Execute(BearerToken(Req), ScopeId, Query, Context.RequestId,
    Context.RemoteIp);
  Items := TJSONArray.Create;
  for Item in Found.Items do
    Items.AddElement(TaxProfileResponse(Item));
  WriteJson(Res, 200, ListEnvelope(Items, Query.Page, Query.PageSize, Found.Total));
end;

procedure TTaxProfilesController.Get(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Found: TTaxProfile;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Found := TApiScope.Resolve<TGetTaxProfile>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
    Context.RequestId, Context.RemoteIp);
  WriteEtag(Res, Found.Version);
  WriteJson(Res, 200, TaxProfileResponse(Found));
end;

procedure TTaxProfilesController.Post(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Body: TJSONObject;
  Saved: TTaxProfile;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TCreateTaxProfile>(Req).Execute(BearerToken(Req), ScopeId, ParseTaxProfile(Body, False),
      Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', Req.RawWebRequest.PathInfo + '/' + Saved.Id);
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 201, TaxProfileResponse(Saved));
end;

procedure TTaxProfilesController.Put(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
  Body: TJSONObject;
  Saved: TTaxProfile;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TUpdateTaxProfile>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
      ParseTaxProfile(Body, True), Expected, Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 200, TaxProfileResponse(Saved));
end;

procedure TTaxProfilesController.Delete(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  TApiScope.Resolve<TDeleteTaxProfile>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'], Expected,
    Context.RequestId, Context.RemoteIp);
  WriteNoContent(Res);
end;

end.
