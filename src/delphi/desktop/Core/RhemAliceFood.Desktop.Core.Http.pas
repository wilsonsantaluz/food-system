unit RhemAliceFood.Desktop.Core.Http;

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

// Configuração desta estação (station.ini na pasta local do Desktop): endereço do servidor.
// Vazio = este computador. Precedência: RHEMALICE_FOOD_API_URL, station.ini, 127.0.0.1.
function StationFile: string;
function StationServerUrl: string;
procedure SaveStationServerUrl(const AUrl: string);
// Normaliza o que o usuário digitou ("192.168.0.10", "servidor:8090", "http://...") para uma URL.
function NormalizeServerUrl(const AText: string; const ADefaultPort: Integer): string;
// A API configurada é deste computador?
function ApiIsLocal(const APort: Integer): Boolean;
// Descrição do servidor em uso para mensagens de falha ("servidor deste computador" ou a URL configurada).
function ApiServerDescription: string;

implementation

uses
  System.Classes, System.StrUtils, System.JSON, System.Net.HttpClient, System.Net.URLClient,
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
  Result := StationServerUrl;
  if Result <> '' then
    Exit;
  Result := 'http://127.0.0.1:' + IntToStr(APort);
end;

function StationFile: string;
var
  Directory: string;
begin
  Directory := GetEnvironmentVariable('RHEMALICE_FOOD_DESKTOP_DATA_DIR');
  if Directory = '' then
    Directory := IncludeTrailingPathDelimiter(GetEnvironmentVariable('LOCALAPPDATA')) + 'RhemAliceFood\Desktop';
  Result := IncludeTrailingPathDelimiter(Directory) + 'station.ini';
end;

function StationServerUrl: string;
var
  Lines: TStringList;
begin
  Result := '';
  if not FileExists(StationFile) then
    Exit;
  Lines := TStringList.Create;
  try
    try
      Lines.LoadFromFile(StationFile, TEncoding.UTF8);
      Result := Trim(Lines.Values['ServerUrl']);
    except
      Result := ''; // arquivo ilegível: usa este computador
    end;
  finally
    Lines.Free;
  end;
  if not (StartsText('http://', Result) or StartsText('https://', Result)) then
    Result := '';
  while Result.EndsWith('/') do
    Result := Result.Substring(0, Result.Length - 1);
end;

procedure SaveStationServerUrl(const AUrl: string);
var
  Lines: TStringList;
begin
  ForceDirectories(ExtractFilePath(StationFile));
  Lines := TStringList.Create;
  try
    if FileExists(StationFile) then
      Lines.LoadFromFile(StationFile, TEncoding.UTF8);
    if Lines.IndexOf('[Station]') < 0 then
      Lines.Insert(0, '[Station]');
    Lines.Values['ServerUrl'] := AUrl;
    Lines.SaveToFile(StationFile, TEncoding.UTF8);
  finally
    Lines.Free;
  end;
end;

function NormalizeServerUrl(const AText: string; const ADefaultPort: Integer): string;
var
  Host: string;
begin
  Result := Trim(AText);
  if Result = '' then
    Exit;
  if not (StartsText('http://', Result) or StartsText('https://', Result)) then
    Result := 'http://' + Result;
  while Result.EndsWith('/') do
    Result := Result.Substring(0, Result.Length - 1);
  // Sem porta: usa a padrão do servidor.
  Host := Result.Substring(Pos('://', Result) + 2);
  if Pos(':', Host) = 0 then
    Result := Result + ':' + IntToStr(ADefaultPort);
end;

function ApiIsLocal(const APort: Integer): Boolean;
var
  Url: string;
begin
  Url := ApiBaseUrl(APort);
  Result := ContainsText(Url, '://127.0.0.1') or ContainsText(Url, '://localhost');
end;

function ApiServerDescription: string;
var
  Url: string;
begin
  try
    Url := ApiBaseUrl(TApiHealthClient.PortFromEnvironment);
  except
    Url := '';
  end;
  if (Url = '') or ContainsText(Url, '://127.0.0.1') or ContainsText(Url, '://localhost') then
    Result := 'servidor deste computador'
  else
    Result := 'servidor ' + Url;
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
