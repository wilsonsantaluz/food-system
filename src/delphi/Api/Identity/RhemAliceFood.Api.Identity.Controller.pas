unit RhemAliceFood.Api.Identity.Controller;

// Sessões (ADR-0006):
//   POST   /v1/sessions           login {login, password} -> 201 {token, expires_at, idle_timeout_seconds}
//   GET    /v1/sessions/current   identidade da sessão
//   DELETE /v1/sessions/current   logout (204)
//   POST   /v1/sessions/handoff          (autenticado) código de uso único para abrir o web já logado
//   POST   /v1/sessions/handoff/redeem   {code} -> 201 {token, ...} sessão nova do mesmo usuário

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TSessionsController = class(TApiController)
  private
    procedure SignIn(Req: THorseRequest; Res: THorseResponse);
    procedure Current(Req: THorseRequest; Res: THorseResponse);
    procedure SignOut(Req: THorseRequest; Res: THorseResponse);
    procedure IssueHandoff(Req: THorseRequest; Res: THorseResponse);
    procedure RedeemHandoff(Req: THorseRequest; Res: THorseResponse);
  public
    procedure RegisterRoutes; override;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Access,
  System.SysUtils, System.JSON, System.DateUtils,
  RhemAliceFood.Application.Identity.Types,
  RhemAliceFood.Application.Identity.SignIn,
  RhemAliceFood.Application.Identity.SignOut, RhemAliceFood.Application.Identity.SessionHandoff,
  RhemAliceFood.Application.Identity.AuthenticateSession, RhemAliceFood.Api.Core.Http,
  RhemAliceFood.Api.Core.RequestContext;

procedure TSessionsController.RegisterRoutes;
begin
  THorse.Post('/v1/sessions', SignIn);
  THorse.Get('/v1/sessions/current', Current);
  THorse.Delete('/v1/sessions/current', SignOut);
  THorse.Post('/v1/sessions/handoff', IssueHandoff);
  THorse.Post('/v1/sessions/handoff/redeem', RedeemHandoff);
end;

procedure TSessionsController.SignIn(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Json, Body: TJSONObject;
  Value: TJSONValue;
  Login, Password: string;
  Issued: TIssuedSession;
begin
  Context := TApiRequestContext.Current(Req);
  Json := ReadJsonObject(Req);
  try
    if Json.Count <> 2 then
      raise EApiBadRequest.Create('invalid_fields');
    Value := Json.GetValue('login');
    if not (Value is TJSONString) then
      raise EApiBadRequest.Create('invalid_login');
    Login := Value.Value;
    Value := Json.GetValue('password');
    if not (Value is TJSONString) then
      raise EApiBadRequest.Create('invalid_password');
    Password := Value.Value;
    Issued := TApiScope.Resolve<TSignIn>(Req).Execute(Login, Password,
      Context.RemoteIp, Context.RequestId);
  finally
    Json.Free;
    Password := '';
  end;
  Body := TJSONObject.Create;
  Body.AddPair('token', Issued.Token);
  Body.AddPair('expires_at', DateToISO8601(UnixToDateTime(Issued.ExpiresAt, True), True));
  Body.AddPair('idle_timeout_seconds', TJSONNumber.Create(Issued.IdleSeconds));
  WriteJson(Res, 201, Body);
end;

procedure TSessionsController.Current(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Identity: TSessionIdentity;
  Body: TJSONObject;
begin
  Context := TApiRequestContext.Current(Req);
  Identity := TApiScope.Resolve<TAuthenticateSession>(Req).Authenticate(BearerToken(Req),
    Context.RemoteIp, Context.RequestId);
  Body := TJSONObject.Create;
  Body.AddPair('id', Identity.UserId);
  Body.AddPair('login', Identity.Login);
  Body.AddPair('display_name', Identity.DisplayName);
  WriteJson(Res, 200, Body);
end;

procedure TSessionsController.SignOut(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
begin
  Context := TApiRequestContext.Current(Req);
  TApiScope.Resolve<TSignOut>(Req).Execute(BearerToken(Req), Context.RemoteIp, Context.RequestId);
  WriteNoContent(Res);
end;

procedure TSessionsController.IssueHandoff(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
begin
  Context := TApiRequestContext.Current(Req);
  Body := TJSONObject.Create;
  Body.AddPair('code', TApiScope.Resolve<TSessionHandoff>(Req).Issue(BearerToken(Req),
    Context.RemoteIp, Context.RequestId));
  Body.AddPair('expires_in', TJSONNumber.Create(HandoffSeconds));
  WriteJson(Res, 201, Body);
end;

procedure TSessionsController.RedeemHandoff(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Json, Body: TJSONObject;
  Value: TJSONValue;
  Issued: TIssuedSession;
begin
  Context := TApiRequestContext.Current(Req);
  Json := ReadJsonObject(Req);
  try
    Value := Json.GetValue('code');
    if (Json.Count <> 1) or not (Value is TJSONString) then
      raise EApiBadRequest.Create('invalid_fields');
    Issued := TApiScope.Resolve<TSessionHandoff>(Req).Redeem(Value.Value,
      Context.RemoteIp, Context.RequestId);
  finally
    Json.Free;
  end;
  Body := TJSONObject.Create;
  Body.AddPair('token', Issued.Token);
  Body.AddPair('expires_at', DateToISO8601(UnixToDateTime(Issued.ExpiresAt, True), True));
  Body.AddPair('idle_timeout_seconds', TJSONNumber.Create(Issued.IdleSeconds));
  WriteJson(Res, 201, Body);
end;

end.
