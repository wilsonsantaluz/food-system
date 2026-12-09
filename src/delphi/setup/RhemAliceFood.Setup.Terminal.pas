unit RhemAliceFood.Setup.Terminal;

// Modo "Terminal" do Setup: computador que só usa o Desktop de um servidor que já existe na rede
// (regra do produto: uma instalação de servidor por rede). Sem VCL. Este unit cuida só do que é do
// terminal: onde fica a configuração, o endereço do servidor e o teste de /health.
//
// Dois arquivos de configuração:
//   - terminal.ini em %ProgramData%\RhemAliceFood Terminal: marca "este computador é terminal" e guarda
//     a pasta dos programas, o endereço do servidor e a versão (detecção e atualização do Setup);
//   - station.ini em %LOCALAPPDATA%\RhemAliceFood\Desktop (ou RHEMALICE_FOOD_DESKTOP_DATA_DIR): o mesmo
//     arquivo e formato que "Configurar estação" do Desktop grava ([Station] ServerUrl=...), que é o que o
//     Desktop lê. Fica no perfil de quem executa o Setup elevado (mesmo usuário na maioria dos casos).

interface

uses
  System.SysUtils;

type
  TTerminalConfig = record
    InstallDir: string;
    ServerUrl: string;
    Version: string;
    Installed: Boolean;
  end;

  TSetupTerminal = class
  public
    const
      DefaultHttpPort = 8090;
      DefaultHttpsPort = 8443;
      DesktopExe = 'RhemAliceFood.Desktop.exe';
    // Dados do terminal (config, atualizações baixadas, backups, logs): ProgramData.
    class function DataDir: string; static;
    class function DefaultInstallDir: string; static;
    class function ConfigFile: string; static;
    class function StationFile: string; static;
    // Lê terminal.ini e o estado da pasta; sem terminal.ini devolve a pasta padrão e Installed = False.
    // O endereço vem de terminal.ini ou, na falta, do station.ini do usuário atual.
    class function Load: TTerminalConfig; static;
    class procedure Save(const AConfig: TTerminalConfig); static;
    class procedure Forget; static;
    // "192.168.10.113", "servidor:8090", "http://..." ou "https://host:8443" -> URL sem barra final.
    // Sem porta: http usa 8090 e https usa 8443. Falso para texto vazio, com espaços ou porta inválida.
    class function TryNormalizeUrl(const AText: string; out AUrl: string): Boolean; static;
    // station.ini no formato do Desktop; as demais chaves do arquivo são preservadas.
    class function ReadStationUrl(const AFile: string): string; static;
    class procedure WriteStationUrl(const AFile, AUrl: string); static;
    // GET <url>/health; só informa, nunca bloqueia a instalação.
    class function CheckServer(const AUrl: string; out AMessage: string): Boolean; static;
  end;

implementation

uses
  System.Classes, System.IOUtils, System.IniFiles, System.StrUtils, System.Net.HttpClient, System.Net.URLClient;

class function TSetupTerminal.DataDir: string;
begin
  Result := TPath.Combine(GetEnvironmentVariable('ProgramData'), 'RhemAliceFood Terminal');
end;

class function TSetupTerminal.DefaultInstallDir: string;
begin
  Result := TPath.Combine(GetEnvironmentVariable('ProgramFiles'), 'RhemAliceFood Terminal');
end;

class function TSetupTerminal.ConfigFile: string;
begin
  Result := TPath.Combine(DataDir, 'terminal.ini');
end;

class function TSetupTerminal.StationFile: string;
var
  Directory: string;
begin
  Directory := GetEnvironmentVariable('RHEMALICE_FOOD_DESKTOP_DATA_DIR');
  if Directory = '' then
    Directory := TPath.Combine(GetEnvironmentVariable('LOCALAPPDATA'), 'RhemAliceFood\Desktop');
  Result := TPath.Combine(Directory, 'station.ini');
end;

class function TSetupTerminal.Load: TTerminalConfig;
var
  Ini: TMemIniFile;
  VersionFile: string;
  HasConfig: Boolean;
begin
  Result := Default(TTerminalConfig);
  Result.InstallDir := DefaultInstallDir;
  HasConfig := TFile.Exists(ConfigFile);
  if HasConfig then
  begin
    Ini := TMemIniFile.Create(ConfigFile, TEncoding.UTF8);
    try
      Result.InstallDir := ExcludeTrailingPathDelimiter(Trim(Ini.ReadString('Terminal', 'InstallDir', Result.InstallDir)));
      Result.ServerUrl := Trim(Ini.ReadString('Terminal', 'ServerUrl', ''));
    finally
      Ini.Free;
    end;
  end;
  if Result.ServerUrl = '' then
    Result.ServerUrl := ReadStationUrl(StationFile);
  Result.Installed := HasConfig and TFile.Exists(TPath.Combine(Result.InstallDir, DesktopExe));
  VersionFile := TPath.Combine(Result.InstallDir, 'version.txt');
  if Result.Installed and TFile.Exists(VersionFile) then
    Result.Version := Trim(TFile.ReadAllText(VersionFile));
end;

class procedure TSetupTerminal.Save(const AConfig: TTerminalConfig);
var
  Ini: TMemIniFile;
begin
  ForceDirectories(DataDir);
  Ini := TMemIniFile.Create(ConfigFile, TEncoding.UTF8);
  try
    Ini.WriteString('Terminal', 'InstallDir', AConfig.InstallDir);
    Ini.WriteString('Terminal', 'ServerUrl', AConfig.ServerUrl);
    Ini.WriteString('Terminal', 'Version', AConfig.Version);
    Ini.UpdateFile;
  finally
    Ini.Free;
  end;
end;

class procedure TSetupTerminal.Forget;
begin
  if TFile.Exists(ConfigFile) then
    TFile.Delete(ConfigFile);
end;

class function TSetupTerminal.TryNormalizeUrl(const AText: string; out AUrl: string): Boolean;
var
  Scheme, Rest, Host, PortText: string;
  Slash, Colon, Port, DefaultPort: Integer;
begin
  Result := False;
  AUrl := '';
  Rest := Trim(AText);
  if (Rest = '') or (Pos(' ', Rest) > 0) then
    Exit;
  Scheme := 'http';
  if StartsText('https://', Rest) then
  begin
    Scheme := 'https';
    Rest := Rest.Substring(8);
  end
  else if StartsText('http://', Rest) then
    Rest := Rest.Substring(7)
  else if Pos('://', Rest) > 0 then
    Exit;
  // Caminho depois do endereço (ex.: /health) não faz parte da configuração.
  Slash := Pos('/', Rest);
  if Slash > 0 then
    Rest := Copy(Rest, 1, Slash - 1);
  if Rest = '' then
    Exit;
  if Scheme = 'https' then
    DefaultPort := DefaultHttpsPort
  else
    DefaultPort := DefaultHttpPort;
  Colon := Pos(':', Rest);
  if Colon > 0 then
  begin
    Host := Copy(Rest, 1, Colon - 1);
    PortText := Copy(Rest, Colon + 1, MaxInt);
    if (Host = '') or not TryStrToInt(PortText, Port) or (Port < 1) or (Port > 65535) or
      (IntToStr(Port) <> PortText) then
      Exit;
  end
  else
  begin
    Host := Rest;
    Port := DefaultPort;
  end;
  AUrl := Scheme + '://' + Host + ':' + IntToStr(Port);
  Result := True;
end;

class function TSetupTerminal.ReadStationUrl(const AFile: string): string;
var
  Lines: TStringList;
begin
  Result := '';
  if not TFile.Exists(AFile) then
    Exit;
  Lines := TStringList.Create;
  try
    try
      Lines.LoadFromFile(AFile, TEncoding.UTF8);
      Result := Trim(Lines.Values['ServerUrl']);
    except
      Result := '';
    end;
  finally
    Lines.Free;
  end;
  if not (StartsText('http://', Result) or StartsText('https://', Result)) then
    Result := '';
  while Result.EndsWith('/') do
    Result := Result.Substring(0, Result.Length - 1);
end;

class procedure TSetupTerminal.WriteStationUrl(const AFile, AUrl: string);
var
  Lines: TStringList;
begin
  ForceDirectories(ExtractFilePath(AFile));
  Lines := TStringList.Create;
  try
    if TFile.Exists(AFile) then
      Lines.LoadFromFile(AFile, TEncoding.UTF8);
    if Lines.IndexOf('[Station]') < 0 then
      Lines.Insert(0, '[Station]');
    Lines.Values['ServerUrl'] := AUrl;
    Lines.SaveToFile(AFile, TEncoding.UTF8);
  finally
    Lines.Free;
  end;
end;

class function TSetupTerminal.CheckServer(const AUrl: string; out AMessage: string): Boolean;
var
  Client: THTTPClient;
  Code: Integer;
begin
  Result := False;
  Client := THTTPClient.Create;
  try
    Client.ConnectionTimeout := 3000;
    Client.ResponseTimeout := 5000;
    Client.HandleRedirects := False;
    Client.ProxySettings := TProxySettings.Create('', 0);
    try
      Code := Client.Get(AUrl + '/health').StatusCode;
      Result := Code = 200;
      if Result then
        AMessage := 'Servidor respondeu em ' + AUrl + '.'
      else
        AMessage := Format('%s respondeu com o código %d: confira se é o servidor do RhemAlice-Food.', [AUrl, Code]);
    except
      on E: Exception do
        AMessage := 'Sem resposta em ' + AUrl + ' (' + E.Message + '). Confira o endereço, se o servidor está ligado, ' +
          'o firewall do servidor e, em HTTPS, se este computador confia na CA do servidor.';
    end;
  finally
    Client.Free;
  end;
end;

end.
