unit RhemAliceFood.Desktop.Core.SessionClient;

interface

uses
  System.SysUtils, RhemAliceFood.Desktop.Core.Http;

type
  EAdminApiError = class(Exception)
  private FStatusCode: Integer;
  public
    constructor Create(const AStatusCode: Integer; const ARequestId: string);
    property StatusCode: Integer read FStatusCode;
  end;

  TAdminRequest = record
    Method, Path, Json, Token, IfMatch: string;
  end;

  IAdminTransport = interface
    ['{7A2C8AE6-8F5E-4B20-B4E1-CC1ADCE27EC8}']
    function Send(const ARequest: TAdminRequest): THttpResult;
  end;

  TClientSession = record
    Token, ExpiresAt: string;
    IdleSeconds: Integer;
  end;

  TClientIdentity = record
    Id, Login, DisplayName: string;
  end;

  IIdentityClient = interface
    ['{AC2EDB32-4433-42A7-871A-3ED41904C79A}']
    function SignIn(const ALogin, APassword: string): TClientSession;
    function Current(const AToken: string): TClientIdentity;
    procedure SignOut(const AToken: string);
  end;

  TNetAdminTransport = class(TInterfacedObject, IAdminTransport)
  private FBaseUrl: string;
  public
    constructor Create(const APort: Integer);
    function Send(const ARequest: TAdminRequest): THttpResult;
  end;

  TIdentityClient = class(TInterfacedObject, IIdentityClient)
  private FTransport: IAdminTransport;
  public
    constructor Create(const ATransport: IAdminTransport);
    function SignIn(const ALogin, APassword: string): TClientSession;
    function Current(const AToken: string): TClientIdentity;
    procedure SignOut(const AToken: string);
  end;

implementation

uses
  System.Classes, System.JSON, System.Net.HttpClient, System.Net.URLClient,
  System.Net.HttpClient.Win;

constructor EAdminApiError.Create(const AStatusCode: Integer; const ARequestId: string);
begin
  FStatusCode := AStatusCode;
  if AStatusCode = 401 then inherited Create('Credenciais inválidas ou sessão expirada. Requisição: ' + ARequestId)
  else if AStatusCode = 429 then inherited Create('Tentativas temporariamente limitadas. Aguarde e tente novamente. Requisição: ' + ARequestId)
  else if AStatusCode = 403 then
    // 403 no login quase sempre é https_required: a API só aceita outro computador por HTTPS (chamado #12).
    inherited Create('O servidor recusou o acesso (HTTP 403). Se o servidor é outro computador da rede, use ' +
      'https://IP-do-servidor:8443 em "Configurar estação" e instale o certificado da CA neste computador. ' +
      'Requisição: ' + ARequestId)
  else inherited Create(Format('API respondeu HTTP %d. Requisição: %s', [AStatusCode, ARequestId]));
end;

constructor TNetAdminTransport.Create(const APort: Integer);
begin
  inherited Create;
  if (APort < 1) or (APort > 65535) then raise EArgumentException.Create('Porta inválida.');
  FBaseUrl := ApiBaseUrl(APort);
end;

function TNetAdminTransport.Send(const ARequest: TAdminRequest): THttpResult;
var
  Client: THTTPClient;
  Stream: TStringStream;
  Headers: TNetHeaders;
  Response: IHTTPResponse;
  Index: Integer;
begin
  if not ARequest.Path.StartsWith('/v1/') or (Pos(#13, ARequest.Path) > 0) or
    (Pos(#10, ARequest.Path) > 0) then raise EArgumentException.Create('Caminho de API inválido.');
  SetLength(Headers, 2 + Ord(ARequest.Token <> '') + Ord(ARequest.IfMatch <> ''));
  Headers[0] := TNameValuePair.Create('Accept', 'application/json');
  Headers[1] := TNameValuePair.Create('Content-Type', 'application/json; charset=utf-8');
  Index := 2;
  if ARequest.Token <> '' then
  begin Headers[Index] := TNameValuePair.Create('Authorization', 'Bearer ' + ARequest.Token); Inc(Index); end;
  if ARequest.IfMatch <> '' then Headers[Index] := TNameValuePair.Create('If-Match', ARequest.IfMatch);
  Client := THTTPClient.Create;
  try
    Client.ConnectionTimeout := 2000; Client.ResponseTimeout := 3000;
    // Chamados passam pelo servidor até o serviço externo e podem levar anexos.
    if ARequest.Path.StartsWith('/v1/support/') then Client.ResponseTimeout := 90000;
    Client.HandleRedirects := False; Client.ProxySettings := TProxySettings.Create('', 0);
    Stream := TStringStream.Create(ARequest.Json, TEncoding.UTF8);
    try
      if ARequest.Method = 'GET' then Response := Client.Get(FBaseUrl + ARequest.Path, nil, Headers)
      else if ARequest.Method = 'POST' then Response := Client.Post(FBaseUrl + ARequest.Path, Stream, nil, Headers)
      else if ARequest.Method = 'DELETE' then Response := Client.Delete(FBaseUrl + ARequest.Path, nil, Headers)
      else if ARequest.Method = 'PUT' then Response := Client.Put(FBaseUrl + ARequest.Path, Stream, nil, Headers)
      else raise EArgumentException.Create('Método de API indisponível.');
      Result.StatusCode := Response.StatusCode;
      Result.Content := Response.ContentAsString(TEncoding.UTF8);
      Result.ContentType := Response.MimeType;
      Result.RequestId := Response.HeaderValue['X-Request-ID'];
    finally Stream.Free; end;
  finally Client.Free; end;
end;

function ReadObject(const AResponse: THttpResult; const AExpectedStatus: Integer): TJSONObject;
var Value: TJSONValue;
begin
  if AResponse.StatusCode <> AExpectedStatus then raise EAdminApiError.Create(AResponse.StatusCode, AResponse.RequestId);
  if not SameText(Trim(AResponse.ContentType.Split([';'])[0]), 'application/json') then
    raise EApiClientError.Create('Resposta da API não é JSON.');
  Value := TJSONObject.ParseJSONValue(AResponse.Content);
  if not (Value is TJSONObject) then
  begin Value.Free; raise EApiClientError.Create('JSON inválido na resposta da API.'); end;
  Result := TJSONObject(Value);
end;

function ReadString(const AObject: TJSONObject; const AKey: string): string;
var Value: TJSONValue;
begin
  Value := AObject.GetValue(AKey);
  if not (Value is TJSONString) or (Value.Value = '') then
    raise EApiClientError.Create('Campo ausente ou inválido na resposta da API: ' + AKey);
  Result := Value.Value;
end;

constructor TIdentityClient.Create(const ATransport: IAdminTransport);
begin
  inherited Create;
  if ATransport = nil then raise EArgumentNilException.Create('ATransport');
  FTransport := ATransport;
end;

function TIdentityClient.SignIn(const ALogin, APassword: string): TClientSession;
var Request: TAdminRequest; Body, Response: TJSONObject; Value: TJSONValue; C: Char;
begin
  Request := Default(TAdminRequest); Request.Method := 'POST'; Request.Path := '/v1/sessions';
  Body := TJSONObject.Create;
  try Body.AddPair('login', ALogin); Body.AddPair('password', APassword); Request.Json := Body.ToJSON;
  finally Body.Free; end;
  try Response := ReadObject(FTransport.Send(Request), 201);
  finally Request.Json := ''; end;
  try
    Result.Token := ReadString(Response, 'token');
    if Length(Result.Token) <> 64 then raise EApiClientError.Create('Token de sessão inválido.');
    for C in Result.Token do
      if not CharInSet(C, ['0'..'9', 'a'..'f']) then raise EApiClientError.Create('Token de sessão inválido.');
    Result.ExpiresAt := ReadString(Response, 'expires_at');
    Value := Response.GetValue('idle_timeout_seconds');
    if not (Value is TJSONNumber) then raise EApiClientError.Create('Expiração de sessão inválida.');
    Result.IdleSeconds := TJSONNumber(Value).AsInt;
    if (Result.IdleSeconds <= 0) or (Result.IdleSeconds > 1800) then
      raise EApiClientError.Create('Expiração de sessão fora do contrato.');
  finally Response.Free; end;
end;

function TIdentityClient.Current(const AToken: string): TClientIdentity;
var Request: TAdminRequest; Response: TJSONObject;
begin
  Request := Default(TAdminRequest); Request.Method := 'GET';
  Request.Path := '/v1/sessions/current'; Request.Token := AToken;
  Response := ReadObject(FTransport.Send(Request), 200);
  try
    Result.Id := ReadString(Response, 'id'); Result.Login := ReadString(Response, 'login');
    Result.DisplayName := ReadString(Response, 'display_name');
  finally Response.Free; end;
end;

procedure TIdentityClient.SignOut(const AToken: string);
var Request: TAdminRequest; Response: THttpResult;
begin
  Request := Default(TAdminRequest); Request.Method := 'DELETE';
  Request.Path := '/v1/sessions/current'; Request.Token := AToken;
  Response := FTransport.Send(Request);
  if Response.StatusCode <> 204 then raise EAdminApiError.Create(Response.StatusCode, Response.RequestId);
end;

end.
