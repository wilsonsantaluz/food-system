unit RhemAliceFood.Api.Cash.PaymentMethodsController;

// Rotas de forma de pagamento: /v1/companies/:company_id/payment-methods[/{id}]

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TPaymentMethodsController = class(TApiController)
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
  System.JSON, RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Cash.PaymentMethod,
  RhemAliceFood.Application.Cash.ListPaymentMethods,
  RhemAliceFood.Application.Cash.GetPaymentMethod,
  RhemAliceFood.Application.Cash.CreatePaymentMethod,
  RhemAliceFood.Application.Cash.UpdatePaymentMethod,
  RhemAliceFood.Application.Cash.DeletePaymentMethod,
  RhemAliceFood.Api.Cash.PaymentMethodContracts,
  RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Core.Resources;

procedure TPaymentMethodsController.RegisterRoutes;
begin
  THorse.Get('/v1/companies/:company_id/payment-methods', List);
  THorse.Post('/v1/companies/:company_id/payment-methods', Post);
  THorse.Get('/v1/companies/:company_id/payment-methods/:id', Get);
  THorse.Put('/v1/companies/:company_id/payment-methods/:id', Put);
  THorse.Delete('/v1/companies/:company_id/payment-methods/:id', Delete);
end;

procedure TPaymentMethodsController.List(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Query: TListQuery;
  Found: TListResult<TPaymentMethod>;
  Item: TPaymentMethod;
  Items: TJSONArray;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Query := ReadListQuery(Req, [], ['fiscal_code=01,02,03,04,05,10,11,12,13,15,16,17,18,19,20,21,22,90,99']);
  Found := TApiScope.Resolve<TListPaymentMethods>(Req).Execute(BearerToken(Req), ScopeId, Query, Context.RequestId,
    Context.RemoteIp);
  Items := TJSONArray.Create;
  for Item in Found.Items do
    Items.AddElement(PaymentMethodResponse(Item));
  WriteJson(Res, 200, ListEnvelope(Items, Query.Page, Query.PageSize, Found.Total));
end;

procedure TPaymentMethodsController.Get(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Found: TPaymentMethod;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Found := TApiScope.Resolve<TGetPaymentMethod>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
    Context.RequestId, Context.RemoteIp);
  WriteEtag(Res, Found.Version);
  WriteJson(Res, 200, PaymentMethodResponse(Found));
end;

procedure TPaymentMethodsController.Post(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Body: TJSONObject;
  Saved: TPaymentMethod;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TCreatePaymentMethod>(Req).Execute(BearerToken(Req), ScopeId, ParsePaymentMethod(Body, False),
      Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', Req.RawWebRequest.PathInfo + '/' + Saved.Id);
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 201, PaymentMethodResponse(Saved));
end;

procedure TPaymentMethodsController.Put(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
  Body: TJSONObject;
  Saved: TPaymentMethod;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    Saved := TApiScope.Resolve<TUpdatePaymentMethod>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'],
      ParsePaymentMethod(Body, True), Expected, Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteEtag(Res, Saved.Version);
  WriteJson(Res, 200, PaymentMethodResponse(Saved));
end;

procedure TPaymentMethodsController.Delete(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  ScopeId: string;
  Expected: Integer;
begin
  ScopeId := RouteScope(Req, 'company_id');
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  TApiScope.Resolve<TDeletePaymentMethod>(Req).Execute(BearerToken(Req), ScopeId, Req.Params['id'], Expected,
    Context.RequestId, Context.RemoteIp);
  WriteNoContent(Res);
end;

end.
