unit RhemAliceFood.Api.Controllers.Sessions;

// Sessões do desktop (ADR-0006):
//   POST   /v1/sessions           login {login, password} → 201 {token, expires_at, idle_timeout_seconds}
//   GET    /v1/sessions/current   identidade da sessão
//   DELETE /v1/sessions/current   logout (204)
// Somente loopback, sem Origin (navegador) e sem Basic.

interface

uses
  IdCustomHTTPServer, RhemAliceFood.Api.Controllers.Base,
  RhemAliceFood.Application.Services.Security;

type
  TSessionsController = class(TApiController)
  private
    FSecurity: ISecurityServiceFactory;
    FPort: Word;
  public
    constructor Create(const ASecurity: ISecurityServiceFactory; const APort: Word);
    function Handle(ARequest: TIdHTTPRequestInfo; AResponse: TIdHTTPResponseInfo;
      const ARequestId: string): Boolean; override;
  end;

implementation

uses
  System.SysUtils, System.JSON, System.DateUtils, RhemAliceFood.Api.Common;

constructor TSessionsController.Create(const ASecurity: ISecurityServiceFactory; const APort: Word);
begin
  inherited Create;
  FSecurity := ASecurity;
  FPort := APort;
end;

function TSessionsController.Handle(ARequest: TIdHTTPRequestInfo; AResponse: TIdHTTPResponseInfo;
  const ARequestId: string): Boolean;
var
  Service: TSecurityService;
  Json: TJSONObject;
  Value: TJSONValue;
  Login, Password, Token: string;
  Issued: TIssuedSession;
  Identity: TSessionIdentity;
  Body: TJSONObject;
begin
  Result := (ARequest.Document = '/v1/sessions') or (ARequest.Document = '/v1/sessions/current');
  if not Result then
    Exit;
  CheckLocalRequest(ARequest, FPort);
  Service := FSecurity.CreateService;
  try
    if ARequest.Document = '/v1/sessions' then
    begin
      if ARequest.Command <> 'POST' then
        MethodNotAllowed(AResponse, 'POST');
      Json := ReadJsonObject(ARequest);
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
        Issued := Service.SignIn(Login, Password, ARequest.RemoteIP, ARequestId);
      finally
        Json.Free;
        Password := '';
      end;
      Body := TJSONObject.Create;
      Body.AddPair('token', Issued.Token);
      Body.AddPair('expires_at', DateToISO8601(UnixToDateTime(Issued.ExpiresAt, True), True));
      Body.AddPair('idle_timeout_seconds', TJSONNumber.Create(Issued.IdleSeconds));
      WriteJson(AResponse, 201, Body);
      Exit;
    end;

    Token := BearerToken(ARequest);
    if ARequest.Command = 'GET' then
    begin
      Identity := Service.Authenticate(Token, ARequest.RemoteIP, ARequestId);
      Body := TJSONObject.Create;
      Body.AddPair('id', Identity.UserId);
      Body.AddPair('login', Identity.Login);
      Body.AddPair('display_name', Identity.DisplayName);
      WriteJson(AResponse, 200, Body);
    end
    else if ARequest.Command = 'DELETE' then
    begin
      Service.SignOut(Token, ARequest.RemoteIP, ARequestId);
      AResponse.ResponseNo := 204;
      AResponse.ContentText := '';
    end
    else
      MethodNotAllowed(AResponse, 'GET, DELETE');
  finally
    Service.Free;
  end;
end;

end.
