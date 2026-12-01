unit RhemAliceFood.Bootstrap.Settings;

// Configuração do servidor (equivalente ao appsettings.json + variáveis de ambiente do
// ASP.NET Core). Fontes, em ordem de precedência:
//   1. variáveis de ambiente RHEMALICE_FOOD_*;
//   2. arquivo RhemAliceFood.Server.ini ao lado do executável, seção [Server]
//      (ou o arquivo indicado por RHEMALICE_FOOD_CONFIG);
//   3. padrões seguros de desenvolvimento (loopback).
// Nenhum caminho depende do diretório de trabalho: o serviço do Windows inicia em System32.
//
// Chaves (.ini / ambiente):
//   DataDir        / RHEMALICE_FOOD_DATA_DIR         diretório do SQLite, imagens e logs
//   Bind           / RHEMALICE_FOOD_API_BIND         127.0.0.1 (padrão) | 0.0.0.0 (rede local) | IP
//   Port           / RHEMALICE_FOOD_API_PORT         8090
//   AllowedHosts   / RHEMALICE_FOOD_ALLOWED_HOSTS    nomes aceitos no cabeçalho Host (vírgulas)
//   AllowedOrigins / RHEMALICE_FOOD_ALLOWED_ORIGINS  origens de navegador aceitas (CORS)
//   WebRoot        / RHEMALICE_FOOD_WEB_ROOT         pasta do build React (vazio = não servir)
//   LogDir         / RHEMALICE_FOOD_LOG_DIR          padrão: <DataDir>\logs
//   TrustProxy     / RHEMALICE_FOOD_TRUST_PROXY      true atrás de reverse proxy HTTPS
//   TabletAllowHttp / RHEMALICE_FOOD_TABLET_ALLOW_HTTP true aceita tablets por HTTP na rede local
//                                                     (só desenvolvimento/homologação; produção usa HTTPS)

interface

uses
  RhemAliceFood.Infrastructure.Context.Database;

type
  TServerSettings = record
    DataDirectory: string;
    BindAddress: string;
    Port: Word;
    AllowedHosts: TArray<string>;
    AllowedOrigins: TArray<string>;
    WebRoot: string;
    LogDirectory: string;
    TrustProxy: Boolean;
    TabletAllowHttp: Boolean;
    // AServiceMode muda apenas o diretório de dados padrão (ProgramData em vez do perfil).
    class function Load(const AServiceMode: Boolean): TServerSettings; static;
    function Database: TDatabaseConfig;
    function IsLoopbackOnly: Boolean;
    function Describe: string;
  end;

implementation

uses
  System.SysUtils, System.IniFiles, System.IOUtils;

function SplitList(const AText: string): TArray<string>;
var
  Item: string;
begin
  Result := nil;
  for Item in AText.Split([',', ';']) do
    if Trim(Item) <> '' then
      Result := Result + [LowerCase(Trim(Item))];
end;

class function TServerSettings.Load(const AServiceMode: Boolean): TServerSettings;
var
  IniPath, Text: string;
  Ini: TMemIniFile;
  PortValue: Integer;

  function Value(const AEnvironment, AKey, ADefault: string): string;
  begin
    Result := GetEnvironmentVariable(AEnvironment);
    if (Result = '') and Assigned(Ini) then
      Result := Trim(Ini.ReadString('Server', AKey, ''));
    if Result = '' then
      Result := ADefault;
  end;

begin
  IniPath := GetEnvironmentVariable('RHEMALICE_FOOD_CONFIG');
  if IniPath = '' then
    IniPath := TPath.Combine(ExtractFilePath(ParamStr(0)), 'RhemAliceFood.Server.ini');
  Ini := nil;
  if TFile.Exists(IniPath) then
    Ini := TMemIniFile.Create(IniPath, TEncoding.UTF8);
  try
    if AServiceMode then
      Text := TPath.Combine(GetEnvironmentVariable('ProgramData'), 'RhemAliceFood')
    else
      Text := TPath.Combine(GetEnvironmentVariable('LOCALAPPDATA'), 'RhemAliceFood');
    Result.DataDirectory := Value('RHEMALICE_FOOD_DATA_DIR', 'DataDir', Text);
    Result.BindAddress := Value('RHEMALICE_FOOD_API_BIND', 'Bind', '127.0.0.1');

    Text := Value('RHEMALICE_FOOD_API_PORT', 'Port', '8090');
    if not TryStrToInt(Text, PortValue) or (PortValue < 1) or (PortValue > High(Word)) then
      raise EConvertError.Create('RHEMALICE_FOOD_API_PORT deve ser um numero entre 1 e 65535.');
    Result.Port := PortValue;

    // Host sempre validado (proteção contra DNS rebinding). Loopback é aceito em qualquer modo.
    Result.AllowedHosts := ['127.0.0.1', 'localhost'] +
      SplitList(Value('RHEMALICE_FOOD_ALLOWED_HOSTS', 'AllowedHosts', ''));
    if not Result.IsLoopbackOnly and (Result.BindAddress <> '0.0.0.0') then
      Result.AllowedHosts := Result.AllowedHosts + [LowerCase(Result.BindAddress)];
    Result.AllowedOrigins := SplitList(Value('RHEMALICE_FOOD_ALLOWED_ORIGINS', 'AllowedOrigins', ''));

    Result.WebRoot := Value('RHEMALICE_FOOD_WEB_ROOT', 'WebRoot', '');
    if (Result.WebRoot <> '') and not TPath.IsPathRooted(Result.WebRoot) then
      Result.WebRoot := TPath.Combine(ExtractFilePath(ParamStr(0)), Result.WebRoot);
    if Result.WebRoot <> '' then
      Result.WebRoot := IncludeTrailingPathDelimiter(TPath.GetFullPath(Result.WebRoot));

    Result.LogDirectory := Value('RHEMALICE_FOOD_LOG_DIR', 'LogDir',
      TPath.Combine(Result.DataDirectory, 'logs'));
    Result.TrustProxy := SameText(Value('RHEMALICE_FOOD_TRUST_PROXY', 'TrustProxy', 'false'), 'true');
    Result.TabletAllowHttp := SameText(Value('RHEMALICE_FOOD_TABLET_ALLOW_HTTP', 'TabletAllowHttp', 'false'), 'true');
  finally
    Ini.Free;
  end;
end;

function TServerSettings.Database: TDatabaseConfig;
begin
  Result := TDatabaseConfig.ForDataDirectory(DataDirectory);
end;

function TServerSettings.IsLoopbackOnly: Boolean;
begin
  Result := (BindAddress = '127.0.0.1') or SameText(BindAddress, 'localhost');
end;

function TServerSettings.Describe: string;
begin
  Result := Format('bind=%s port=%d hosts=%s origins=%s web_root=%s trust_proxy=%s tablet_allow_http=%s data=%s',
    [BindAddress, Port, string.Join(',', AllowedHosts), string.Join(',', AllowedOrigins),
     WebRoot, BoolToStr(TrustProxy, True), BoolToStr(TabletAllowHttp, True), DataDirectory]);
end;

end.
