unit RhemAliceFood.Bootstrap.Settings;

// Configuração do servidor (equivalente ao appsettings.json + variáveis de ambiente do
// ASP.NET Core). Fontes, em ordem de precedência:
//   1. variáveis de ambiente RHEMALICE_FOOD_*;
//   2. arquivo RhemAliceFood.Server.ini, seção [Server]: o indicado por RHEMALICE_FOOD_CONFIG;
//      senão o que estiver ao lado do executável; senão %ProgramData%\RhemAliceFood\ (instalador,
//      Fase 9.6: binários em Program Files, dados graváveis e configuração em ProgramData);
//   3. padrões seguros de desenvolvimento (loopback).
// Nenhum caminho depende do diretório de trabalho: o serviço do Windows inicia em System32.
//
// Chaves (.ini / ambiente):
//   DataDir        / RHEMALICE_FOOD_DATA_DIR         diretório do SQLite, imagens e logs
//   Bind           / RHEMALICE_FOOD_API_BIND         127.0.0.1 (padrão) | 0.0.0.0 (rede local) | IP
//   Port           / RHEMALICE_FOOD_API_PORT         8090
//   HttpsPort      / RHEMALICE_FOOD_HTTPS_PORT       0 (padrão, desligado) | ex.: 8443 — HTTPS nativo do
//                                                    HTTP.sys; certificado associado por netsh http add sslcert
//   PublicHost     / RHEMALICE_FOOD_PUBLIC_HOST      nome ou IP divulgado aos tablets (endereço e QR Code)
//   AllowedHosts   / RHEMALICE_FOOD_ALLOWED_HOSTS    nomes aceitos no cabeçalho Host (vírgulas)
//   AllowedOrigins / RHEMALICE_FOOD_ALLOWED_ORIGINS  origens de navegador aceitas (CORS)
//   WebRoot        / RHEMALICE_FOOD_WEB_ROOT         pasta do build React; vazio = a pasta "web" ao lado do
//                                                    executável, se tiver index.html; "none" = não servir
//   LogDir         / RHEMALICE_FOOD_LOG_DIR          padrão: <DataDir>\logs
//   TrustProxy     / RHEMALICE_FOOD_TRUST_PROXY      true atrás de reverse proxy HTTPS
//   TabletAllowHttp / RHEMALICE_FOOD_TABLET_ALLOW_HTTP true aceita tablets por HTTP na rede local
//                                                     (só desenvolvimento/homologação; produção usa HTTPS)
//   EstablishmentName / InstallationId / ServerIp      identidade da instalação para o certificado e a
//                                                     página de configuração dos dispositivos (Fase 9.8)
//   Host/Port/Security/Username/Password/FromName/FromEmail/NotifyEmail da seção [Smtp]
//     / RHEMALICE_FOOD_SMTP_*                          SMTP interno (oculto) para recuperação de senha e
//                                                     primeiro acesso; semeado em smtp-settings.json com DPAPI
//                                                     na primeira execução. Nunca versionado junto ao código.

interface

uses
  RhemAliceFood.Infrastructure.Context.Database;

type
  TServerSettings = record
    DataDirectory: string;
    BindAddress: string;
    Port: Word;
    HttpsPort: Word;
    PublicHost: string;
    ConfigFile: string;
    ServiceMode: Boolean;
    AllowedHosts: TArray<string>;
    AllowedOrigins: TArray<string>;
    WebRoot: string;
    LogDirectory: string;
    TrustProxy: Boolean;
    TabletAllowHttp: Boolean;
    // Identidade da instalação (Fase 9.8): nome visível, identificador persistente e IP divulgado.
    EstablishmentName: string;
    InstallationId: string;
    ServerIp: string;
    // SMTP interno (configuração oculta): usado para recuperação de senha e primeiro acesso.
    // Credenciais vêm da seção [Smtp] do .ini local ou de RHEMALICE_FOOD_SMTP_*; nunca do
    // código-fonte. Na primeira execução são semeadas em smtp-settings.json com DPAPI.
    SmtpHost: string;
    SmtpPort: Word;
    SmtpSecurity: string;
    SmtpUsername: string;
    SmtpPassword: string;
    SmtpFromName: string;
    SmtpFromEmail: string;
    SmtpNotifyEmail: string;
    // AServiceMode muda apenas o diretório de dados padrão (ProgramData em vez do perfil).
    class function Load(const AServiceMode: Boolean): TServerSettings; static;
    function Database: TDatabaseConfig;
    function IsLoopbackOnly: Boolean;
    function Describe: string;
    // Certificado da CA interna gerado pelo instalador (servido aos tablets para instalação).
    function CaCertificateFile: string;
  end;

const
  ServerIniName = 'RhemAliceFood.Server.ini';
  CaCertificateName = 'rhemalice-food-ca.crt';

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

  function SmtpValue(const AEnvironment, AKey, ADefault: string): string;
  begin
    Result := GetEnvironmentVariable(AEnvironment);
    if (Result = '') and Assigned(Ini) then
      Result := Trim(Ini.ReadString('Smtp', AKey, ''));
    if Result = '' then
      Result := ADefault;
  end;

begin
  IniPath := GetEnvironmentVariable('RHEMALICE_FOOD_CONFIG');
  if IniPath = '' then
  begin
    IniPath := TPath.Combine(ExtractFilePath(ParamStr(0)), ServerIniName);
    if not TFile.Exists(IniPath) then
      IniPath := TPath.Combine(TPath.Combine(GetEnvironmentVariable('ProgramData'), 'RhemAliceFood'), ServerIniName);
  end;
  Ini := nil;
  Result.ConfigFile := '';
  if TFile.Exists(IniPath) then
  begin
    Ini := TMemIniFile.Create(IniPath, TEncoding.UTF8);
    Result.ConfigFile := IniPath;
  end;
  Result.ServiceMode := AServiceMode;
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

    Text := Value('RHEMALICE_FOOD_HTTPS_PORT', 'HttpsPort', '0');
    if not TryStrToInt(Text, PortValue) or (PortValue < 0) or (PortValue > High(Word)) or
      ((PortValue <> 0) and (PortValue = Result.Port)) then
      raise EConvertError.Create('RHEMALICE_FOOD_HTTPS_PORT deve ser 0 (desligado) ou uma porta entre 1 e 65535 ' +
        'diferente da porta HTTP.');
    Result.HttpsPort := PortValue;
    Result.PublicHost := LowerCase(Value('RHEMALICE_FOOD_PUBLIC_HOST', 'PublicHost', ''));

    // Host sempre validado (proteção contra DNS rebinding). Loopback é aceito em qualquer modo.
    Result.AllowedHosts := ['127.0.0.1', 'localhost'] +
      SplitList(Value('RHEMALICE_FOOD_ALLOWED_HOSTS', 'AllowedHosts', ''));
    if not Result.IsLoopbackOnly and (Result.BindAddress <> '0.0.0.0') then
      Result.AllowedHosts := Result.AllowedHosts + [LowerCase(Result.BindAddress)];
    if Result.PublicHost <> '' then
      Result.AllowedHosts := Result.AllowedHosts + [Result.PublicHost];
    Result.AllowedOrigins := SplitList(Value('RHEMALICE_FOOD_ALLOWED_ORIGINS', 'AllowedOrigins', ''));

    Result.WebRoot := Value('RHEMALICE_FOOD_WEB_ROOT', 'WebRoot', '');
    if SameText(Result.WebRoot, 'none') then
      Result.WebRoot := ''
    else if (Result.WebRoot = '') and
      TFile.Exists(TPath.Combine(TPath.Combine(ExtractFilePath(ParamStr(0)), 'web'), 'index.html')) then
      // Pacote padrão (ADR-0018): o build do React numa pasta "web" ao lado do executável.
      Result.WebRoot := 'web';
    if (Result.WebRoot <> '') and not TPath.IsPathRooted(Result.WebRoot) then
      Result.WebRoot := TPath.Combine(ExtractFilePath(ParamStr(0)), Result.WebRoot);
    if Result.WebRoot <> '' then
      Result.WebRoot := IncludeTrailingPathDelimiter(TPath.GetFullPath(Result.WebRoot));

    Result.LogDirectory := Value('RHEMALICE_FOOD_LOG_DIR', 'LogDir',
      TPath.Combine(Result.DataDirectory, 'logs'));
    Result.TrustProxy := SameText(Value('RHEMALICE_FOOD_TRUST_PROXY', 'TrustProxy', 'false'), 'true');
    Result.TabletAllowHttp := SameText(Value('RHEMALICE_FOOD_TABLET_ALLOW_HTTP', 'TabletAllowHttp', 'false'), 'true');
    Result.EstablishmentName := Trim(Value('RHEMALICE_FOOD_ESTABLISHMENT_NAME', 'EstablishmentName', ''));
    Result.InstallationId := Trim(Value('RHEMALICE_FOOD_INSTALLATION_ID', 'InstallationId', ''));
    Result.ServerIp := Trim(Value('RHEMALICE_FOOD_SERVER_IP', 'ServerIp', ''));
    Result.SmtpHost := SmtpValue('RHEMALICE_FOOD_SMTP_HOST', 'Host', '');
    Text := SmtpValue('RHEMALICE_FOOD_SMTP_PORT', 'Port', '587');
    if not TryStrToInt(Text, PortValue) or (PortValue < 1) or (PortValue > High(Word)) then
      raise EConvertError.Create('RHEMALICE_FOOD_SMTP_PORT deve ser um numero entre 1 e 65535.');
    Result.SmtpPort := PortValue;
    Result.SmtpSecurity := LowerCase(SmtpValue('RHEMALICE_FOOD_SMTP_SECURITY', 'Security', 'starttls'));
    Result.SmtpUsername := SmtpValue('RHEMALICE_FOOD_SMTP_USERNAME', 'Username', '');
    Result.SmtpPassword := SmtpValue('RHEMALICE_FOOD_SMTP_PASSWORD', 'Password', '');
    Result.SmtpFromName := SmtpValue('RHEMALICE_FOOD_SMTP_FROM_NAME', 'FromName', 'RhemAlice-Food');
    Result.SmtpFromEmail := SmtpValue('RHEMALICE_FOOD_SMTP_FROM_EMAIL', 'FromEmail', Result.SmtpUsername);
    Result.SmtpNotifyEmail := SmtpValue('RHEMALICE_FOOD_SMTP_NOTIFY_EMAIL', 'NotifyEmail', '');
  finally
    Ini.Free;
  end;
end;

function TServerSettings.Database: TDatabaseConfig;
begin
  Result := TDatabaseConfig.ForDataDirectory(DataDirectory);
end;

function TServerSettings.CaCertificateFile: string;
begin
  Result := TPath.Combine(TPath.Combine(DataDirectory, 'certificates'), CaCertificateName);
end;

function TServerSettings.IsLoopbackOnly: Boolean;
begin
  Result := (BindAddress = '127.0.0.1') or SameText(BindAddress, 'localhost');
end;

function TServerSettings.Describe: string;
begin
  Result := Format('bind=%s port=%d https_port=%d hosts=%s origins=%s web_root=%s trust_proxy=%s tablet_allow_http=%s data=%s',
    [BindAddress, Port, HttpsPort, string.Join(',', AllowedHosts), string.Join(',', AllowedOrigins),
     WebRoot, BoolToStr(TrustProxy, True), BoolToStr(TabletAllowHttp, True), DataDirectory]);
end;

end.
