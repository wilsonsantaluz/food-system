unit RhemAliceFood.Desktop.Http;

interface

uses
  System.SysUtils;

type
  EApiClientError = class(Exception);

  THttpResult = record
    StatusCode: Integer;
    Content, RequestId, ContentType: string;
  end;

  IHttpTransport = interface
    ['{B6000D49-6187-4490-8DF6-747634992AFF}']
    function Get(const AUrl: string): THttpResult;
  end;

  THealthStatus = record
    RequestId: string;
  end;

  IHealthClient = interface
    ['{29C29982-807F-45ED-AD09-9BE1FCFA3291}']
    function Check: THealthStatus;
  end;

  TNetHttpTransport = class(TInterfacedObject, IHttpTransport)
  public
    function Get(const AUrl: string): THttpResult;
  end;

  TApiHealthClient = class(TInterfacedObject, IHealthClient)
  private
    FTransport: IHttpTransport;
    FBaseUrl: string;
  public
    constructor Create(const APort: Integer; const ATransport: IHttpTransport);
    function Check: THealthStatus;
    class function PortFromEnvironment: Integer; static;
  end;

// URL base da API. RHEMALICE_FOOD_API_URL (ex.: https://servidor.local ou
// http://192.168.0.10:8090) aponta o Desktop para um servidor da rede; sem ela, o
// servidor local em http://127.0.0.1:<porta>.
function ApiBaseUrl(const APort: Integer): string;

implementation

uses
  System.StrUtils, System.JSON, System.Net.HttpClient, System.Net.URLClient,
  System.Net.HttpClient.Win;

class function TApiHealthClient.PortFromEnvironment: Integer;
var
  Text: string;
begin
  Text := GetEnvironmentVariable('RHEMALICE_FOOD_API_PORT');
  if Text = '' then Exit(8090);
  if not TryStrToInt(Text, Result) or (Result < 1) or (Result > 65535) then
    raise EArgumentException.Create('RHEMALICE_FOOD_API_PORT deve estar entre 1 e 65535.');
end;

function ApiBaseUrl(const APort: Integer): string;
begin
  Result := Trim(GetEnvironmentVariable('RHEMALICE_FOOD_API_URL'));
  if Result <> '' then
  begin
    if not (StartsText('http://', Result) or StartsText('https://', Result)) then
      raise EArgumentException.Create('RHEMALICE_FOOD_API_URL deve começar com http:// ou https://.');
    while Result.EndsWith('/') do
      Result := Result.Substring(0, Result.Length - 1);
    Exit;
  end;
  Result := 'http://127.0.0.1:' + IntToStr(APort);
end;

constructor TApiHealthClient.Create(const APort: Integer; const ATransport: IHttpTransport);
begin
  inherited Create;
  if (APort < 1) or (APort > 65535) then
    raise EArgumentException.Create('Porta inválida.');
  if ATransport = nil then raise EArgumentNilException.Create('ATransport');
  FBaseUrl := ApiBaseUrl(APort);
  FTransport := ATransport;
end;

function TNetHttpTransport.Get(const AUrl: string): THttpResult;
var
  Client: THTTPClient;
  Response: IHTTPResponse;
begin
  Client := THTTPClient.Create;
  try
    Client.ConnectionTimeout := 2000;
    Client.ResponseTimeout := 3000;
    Client.HandleRedirects := False;
    // Local health checks must not go through a configured enterprise proxy.
    Client.ProxySettings := TProxySettings.Create('', 0);
    Response := Client.Get(AUrl);
    Result.StatusCode := Response.StatusCode;
    Result.Content := Response.ContentAsString(TEncoding.UTF8);
    Result.RequestId := Response.HeaderValue['X-Request-ID'];
    Result.ContentType := Response.MimeType;
  finally
    Client.Free;
  end;
end;

function TApiHealthClient.Check: THealthStatus;
var
  Response: THttpResult;
  Json: TJSONValue;
  Status: TJSONValue;
  ContentType: string;
  Separator: Integer;
begin
  Response := FTransport.Get(FBaseUrl + '/health');
  if Response.StatusCode <> 200 then
    raise EApiClientError.CreateFmt('API respondeu HTTP %d (requisição %s).',
      [Response.StatusCode, Response.RequestId]);
  ContentType := Response.ContentType;
  Separator := Pos(';', ContentType);
  if Separator > 0 then ContentType := Copy(ContentType, 1, Separator - 1);
  if not SameText(Trim(ContentType), 'application/json') then
    raise EApiClientError.Create('Content-Type inesperado na resposta da API.');
  Json := TJSONObject.ParseJSONValue(Response.Content);
  try
    if not (Json is TJSONObject) then
      raise EApiClientError.Create('JSON inválido na resposta da API.');
    Status := TJSONObject(Json).GetValue('status');
    if not (Status is TJSONString) or (Status.Value <> 'ok') then
      raise EApiClientError.Create('Contrato de health inesperado.');
    if Response.RequestId = '' then
      raise EApiClientError.Create('API não informou X-Request-ID.');
    Result.RequestId := Response.RequestId;
  finally
    Json.Free;
  end;
end;

end.
