unit RhemAliceFood.Setup.Engine;

// Motor do Setup (sem VCL): descobre o estado da instalação, baixa e confere a versão publicada e
// executa instalar/atualizar/reparar/remover. Os passos do Windows (certificado, netsh, firewall,
// serviço) são os de scripts\install-server.ps1, que vem dentro do pacote assinado; aqui ficam o
// download, as conferências, o backup e a volta automática para a versão anterior.
//
// Atualização: confere assinatura do manifesto, tamanho e SHA-256 do pacote → extrai em
// <DataDir>\updates\<versão> → libera os arquivos (serviço e processos da pasta) → backup do banco
// e dos binários em <DataDir>\backups\<data>-<versão> (mantém os 3 últimos) → install-server.ps1 →
// /health. Falha depois do backup = binários e banco restaurados e serviço reiniciado.
// Origem: URL http(s) da pasta de releases ou pasta local com latest.json (instalação offline).

interface

uses
  System.SysUtils, System.Classes, RhemAliceFood.Setup.Release, RhemAliceFood.Setup.Terminal,
  RhemAliceFood.Application.Operations.Ports, RhemAliceFood.Infrastructure.Windows.Deployment;

type
  // Servidor: serviço, banco, certificados, HTTP.sys e firewall. Terminal: só o Desktop, apontado
  // para o servidor de outro computador (nada de serviço, banco, certificado ou firewall).
  TSetupMode = (smServer, smTerminal);

  TSetupOptions = record
    Mode: TSetupMode;
    ServerUrl: string;          // Terminal: endereço do servidor da rede (InstallDir = pasta do terminal)
    ServiceName: string;
    InstallDir: string;
    DataDir: string;
    Port: Integer;
    HttpsPort: Integer;
    HostNames: string;          // nomes extras (vírgulas)
    PublicHost: string;
    CertificateThumbprint: string;
    EstablishmentName: string;
    ServerIp: string;            // IP privado divulgado aos dispositivos (detectado/ editável)
    InstallationId: string;      // identidade persistente; nunca muda na atualização
    MigrateToLocalCa: Boolean;   // opção explícita: trocar certificado público pela CA da instalação
    LoadDemo: Boolean;           // instalação nova: carregar o restaurante de demonstração (cardápio, mesas, fotos)
    Source: string;             // pasta de releases (URL ou pasta local)
  end;

  TSetupState = record
    Options: TSetupOptions;
    Installed: Boolean;
    InstalledVersion: string;   // '' = instalado antes do Setup (sem version.txt)
    // Serviço registrado, mas sem os programas (pasta apagada à mão): é instalação incompleta, não atualização.
    Orphan: Boolean;
    Service: TServiceProbe;
    Certificate: TCertificateProbe;
    Firewall: TFirewallProbe;
    Healthy: Boolean;
    HealthUrl: string;
    WebPublished: Boolean;
    ManifestLoaded: Boolean;
    Manifest: TReleaseManifest;
    SourceError: string;
    // Fase 9.8: banco efetivamente configurado e identidade da instalação.
    ServiceIniPath: string;
    DatabasePath: string;
    DatabasePresent: Boolean;
    InstallationId: string;
    CaFingerprint: string;
    // Modo Terminal (terminal.ini + pasta do Desktop).
    Terminal: TTerminalConfig;
    TerminalHealthy: Boolean;
  end;

  TSetupAction = (saInstall, saUpdate, saRepair, saNone);

  TSetupLog = reference to procedure(const AText: string);
  TSetupProgress = reference to procedure(const AStep: string; const APercent: Integer);

  ESetupFailed = class(Exception);

  TSetupEngine = class
  private
    FLog: TSetupLog;
    FProgress: TSetupProgress;
    FLogFile: string;
    FWarning: string;
    function InstallTerminal(const AState: TSetupState; const AOptions: TSetupOptions): string;
    procedure UninstallTerminal(const AOptions: TSetupOptions);
    procedure WaitForFolderFree(const AFolder: string);
    procedure Say(const AText: string);
    procedure Step(const AText: string; const APercent: Integer);
    function RunPowerShell(const AScript: string; const AArguments: TArray<string>): Integer;
    function RunAndWait(const ACommand: string; const ATimeoutMs: Cardinal): Integer;
    procedure ReleaseInstallFolder(const AOptions: TSetupOptions);
    function Backup(const AState: TSetupState): string;
    procedure Restore(const AOptions: TSetupOptions; const ABackup: string);
    procedure PruneBackups(const ADataDir: string);
  public
    constructor Create(const ALog: TSetupLog; const AProgress: TSetupProgress);
    class function DefaultOptions: TSetupOptions; static;
    // Endereços IPv4 desta máquina para escolher o IP do servidor: rede local primeiro, VPN por último.
    class function ServerAddressChoices: TArray<string>; static;
    class function Detect(const ASource: string): TSetupState; static;
    class function ActionFor(const AState: TSetupState): TSetupAction; static;
    // Pasta dos programas instalados (serviço do Windows) ou a padrão; sem rede nem sondas.
    class function InstalledFolder: string; static;
    // Pasta do Desktop quando este computador é um Terminal ('' se não for).
    class function TerminalFolder: string; static;
    class function FetchManifest(const ASource: string): TReleaseManifest; static;
    class function ReadSource(const ASource, AFileName: string): TBytes; static;
    // Baixa (ou copia da pasta local) e confere tamanho e SHA-256.
    procedure Fetch(const ASource: string; const AFile: TReleaseFile; const ATarget: string);
    // Extrai sem aceitar caminhos fora da pasta de destino.
    class procedure Extract(const AZip, ATarget: string); static;
    procedure PrepareOrphan(const AState: TSetupState; const AOptions: TSetupOptions; const AFolder: string);
    function Install(const AState: TSetupState; const AOptions: TSetupOptions): string;
    procedure Uninstall(const AOptions: TSetupOptions; const ARemoveCertificates: Boolean);
    class function CheckHealth(const AOptions: TSetupOptions; out AUrl: string): Boolean; static;
    class function ProcessesInFolder(const AFolder: string): TArray<string>; static;
    property LogFile: string read FLogFile;
    // Aviso que não bloqueia (ex.: servidor do terminal sem resposta); vazio = nenhum.
    property Warning: string read FWarning;
  end;

const
  DefaultServiceName = 'RhemAliceFoodServer';
  IniName = 'RhemAliceFood.Server.ini';

implementation

uses
  Winapi.Windows, Winapi.WinSvc, Winapi.TlHelp32, System.IOUtils, System.IniFiles, System.Zip,
  System.Net.HttpClient, System.Net.URLClient, System.StrUtils, System.DateUtils, System.Generics.Collections,
  System.Win.Registry, System.Hash, RhemAliceFood.Setup.Completion,
  RhemAliceFood.Domain.Operations.DeploymentRules;

const
  PROCESS_QUERY_LIMITED_INFORMATION = $1000;

function QueryFullProcessImageNameW(hProcess: THandle; dwFlags: DWORD; lpExeName: PWideChar;
  var lpdwSize: DWORD): BOOL; stdcall; external kernel32;

{ ---- Serviço do Windows ----------------------------------------------------------------------- }

function ServiceBinaryFolder(const AName: string): string;
var
  Manager, Handle: SC_HANDLE;
  Needed: DWORD;
  Buffer: TBytes;
  Config: LPQUERY_SERVICE_CONFIG;
  Path: string;
  Stop: Integer;
begin
  Result := '';
  Manager := OpenSCManager(nil, nil, SC_MANAGER_CONNECT);
  if Manager = 0 then
    Exit;
  try
    Handle := OpenService(Manager, PChar(AName), SERVICE_QUERY_CONFIG);
    if Handle = 0 then
      Exit;
    try
      Needed := 0;
      QueryServiceConfig(Handle, nil, 0, Needed);
      SetLength(Buffer, Needed);
      Config := LPQUERY_SERVICE_CONFIG(@Buffer[0]);
      if not QueryServiceConfig(Handle, Config, Needed, Needed) then
        Exit;
      Path := Trim(Config.lpBinaryPathName);
      if Path.StartsWith('"') then
      begin
        Stop := Path.IndexOf('"', 1);
        Path := Path.Substring(1, Stop - 1);
      end
      else if Pos(' ', Path) > 0 then
        Path := Copy(Path, 1, Pos(' ', Path) - 1);
      Result := ExcludeTrailingPathDelimiter(ExtractFilePath(Path));
    finally
      CloseServiceHandle(Handle);
    end;
  finally
    CloseServiceHandle(Manager);
  end;
end;

function ServiceConfigPath(const AName: string): string;
var
  Registry: TRegistry;
  Values: TArray<string>;
  Value: string;
begin
  Result := '';
  Registry := TRegistry.Create(KEY_READ);
  try
    Registry.RootKey := HKEY_LOCAL_MACHINE;
    if not Registry.OpenKeyReadOnly('\SYSTEM\CurrentControlSet\Services\' + AName) then
      Exit;
    if not Registry.ValueExists('Environment') then
      Exit;
    Values := Registry.ReadMultiString('Environment');
    for Value in Values do
      if Value.StartsWith('RHEMALICE_FOOD_CONFIG=', True) then
        Exit(Trim(Value.Substring(Length('RHEMALICE_FOOD_CONFIG='))));
  finally
    Registry.Free;
  end;
end;

function ControlServiceState(const AName: string; const AStart: Boolean): Boolean;
var
  Manager, Handle: SC_HANDLE;
  Status: TServiceStatus;
  Started: UInt64;
  Arguments: PChar;
  Target: DWORD;
begin
  Result := False;
  Manager := OpenSCManager(nil, nil, SC_MANAGER_CONNECT);
  if Manager = 0 then
    Exit;
  try
    Handle := OpenService(Manager, PChar(AName), SERVICE_START or SERVICE_STOP or SERVICE_QUERY_STATUS);
    if Handle = 0 then
      Exit;
    try
      if AStart then
      begin
        Target := SERVICE_RUNNING;
        Arguments := nil;
        StartService(Handle, 0, Arguments);
      end
      else
      begin
        Target := SERVICE_STOPPED;
        ControlService(Handle, SERVICE_CONTROL_STOP, Status);
      end;
      Started := GetTickCount64;
      while QueryServiceStatus(Handle, Status) and (Status.dwCurrentState <> Target) and
        (GetTickCount64 - Started < 45000) do
        Sleep(250);
      Result := QueryServiceStatus(Handle, Status) and (Status.dwCurrentState = Target);
    finally
      CloseServiceHandle(Handle);
    end;
  finally
    CloseServiceHandle(Manager);
  end;
end;

{ ---- Estado ---------------------------------------------------------------------------------- }

class function TSetupEngine.ServerAddressChoices: TArray<string>;
var
  Address: string;
begin
  Result := nil;
  for Address in TDeploymentRules.PreferLan(TWindowsDeploymentProbe.Addresses) do
    if not Address.StartsWith('127.') and not Address.StartsWith('169.254.') then
      Result := Result + [Address];
end;

class function TSetupEngine.DefaultOptions: TSetupOptions;
begin
  Result.Mode := smServer;
  Result.ServerUrl := '';
  Result.ServiceName := DefaultServiceName;
  Result.InstallDir := TPath.Combine(GetEnvironmentVariable('ProgramFiles'), 'RhemAliceFood');
  Result.DataDir := TPath.Combine(GetEnvironmentVariable('ProgramData'), 'RhemAliceFood');
  Result.Port := 8090;
  Result.HttpsPort := 8443;
  Result.HostNames := '';
  Result.PublicHost := '';
  Result.CertificateThumbprint := '';
  Result.EstablishmentName := GetEnvironmentVariable('COMPUTERNAME');
  Result.ServerIp := '';
  Result.InstallationId := '';
  Result.MigrateToLocalCa := False;
  Result.Source := DefaultReleaseSource;
end;

function IsIpv4(const AText: string): Boolean;
var
  Parts: TArray<string>;
  Part: string;
  Value: Integer;
begin
  Parts := AText.Split(['.']);
  Result := Length(Parts) = 4;
  for Part in Parts do
    Result := Result and TryStrToInt(Part, Value) and (Value >= 0) and (Value <= 255);
end;

class function TSetupEngine.CheckHealth(const AOptions: TSetupOptions; out AUrl: string): Boolean;
var
  Client: THTTPClient;
begin
  if AOptions.HttpsPort > 0 then
    AUrl := Format('https://localhost:%d/health', [AOptions.HttpsPort])
  else
    AUrl := Format('http://127.0.0.1:%d/health', [AOptions.Port]);
  Client := THTTPClient.Create;
  try
    Client.ConnectionTimeout := 3000;
    Client.ResponseTimeout := 5000;
    Client.ProxySettings := TProxySettings.Create('', 0);
    try
      Result := Client.Get(AUrl).StatusCode = 200;
    except
      Result := False;
    end;
  finally
    Client.Free;
  end;
end;

class function TSetupEngine.Detect(const ASource: string): TSetupState;
var
  Ini: TMemIniFile;
  IniPath, Folder, WebRoot, Name, Hosts, Hex: string;
  Addresses: TArray<string>;
  I: Integer;
begin
  Result := Default(TSetupState);
  Result.Options := DefaultOptions;
  if ASource <> '' then
    Result.Options.Source := ASource;
  // A configuração do serviço existente manda: nunca assumir o .ini padrão e criar outro banco.
  IniPath := ServiceConfigPath(Result.Options.ServiceName);
  if (IniPath = '') or not TFile.Exists(IniPath) then
    IniPath := TPath.Combine(Result.Options.DataDir, IniName);
  Result.ServiceIniPath := IniPath;
  if TFile.Exists(IniPath) then
  begin
    Ini := TMemIniFile.Create(IniPath, TEncoding.UTF8);
    try
      Result.Options.DataDir := ExcludeTrailingPathDelimiter(
        Ini.ReadString('Server', 'DataDir', Result.Options.DataDir));
      Result.Options.Port := Ini.ReadInteger('Server', 'Port', Result.Options.Port);
      Result.Options.HttpsPort := Ini.ReadInteger('Server', 'HttpsPort', Result.Options.HttpsPort);
      Result.Options.PublicHost := Ini.ReadString('Server', 'PublicHost', '');
      Result.Options.EstablishmentName := Trim(Ini.ReadString('Server', 'EstablishmentName',
        Result.Options.EstablishmentName));
      Result.Options.ServerIp := Trim(Ini.ReadString('Server', 'ServerIp', ''));
      Result.Options.InstallationId := Trim(Ini.ReadString('Server', 'InstallationId', ''));
      Result.InstallationId := Result.Options.InstallationId;
      WebRoot := Ini.ReadString('Server', 'WebRoot', '');
      Hosts := '';
      for Name in Ini.ReadString('Server', 'AllowedHosts', '').Split([',', ';']) do
        if (Trim(Name) <> '') and not IsIpv4(Trim(Name)) and not SameText(Trim(Name), Result.Options.PublicHost) then
          Hosts := Hosts + IfThen(Hosts <> '', ',') + Trim(Name);
      Result.Options.HostNames := Hosts;
      if WebRoot <> '' then
        Result.Options.InstallDir := ExcludeTrailingPathDelimiter(ExtractFilePath(ExcludeTrailingPathDelimiter(WebRoot)));
    finally
      Ini.Free;
    end;
  end;
  Result.Service := TWindowsDeploymentProbe.Service(Result.Options.ServiceName);
  if Result.Service.Installed then
  begin
    Folder := ServiceBinaryFolder(Result.Options.ServiceName);
    if Folder <> '' then
      Result.Options.InstallDir := Folder;
  end;
  Result.Installed := Result.Service.Installed or
    TFile.Exists(TPath.Combine(Result.Options.InstallDir, 'RhemAliceFood.Server.exe'));
  Result.Orphan := Result.Service.Installed and
    not TFile.Exists(TPath.Combine(Result.Options.InstallDir, 'RhemAliceFood.Server.exe'));
  if TFile.Exists(TPath.Combine(Result.Options.InstallDir, 'version.txt')) then
    Result.InstalledVersion := Trim(TFile.ReadAllText(TPath.Combine(Result.Options.InstallDir, 'version.txt')));
  Result.WebPublished := TFile.Exists(TPath.Combine(Result.Options.InstallDir, 'web\index.html'));
  Result.DatabasePath := TPath.Combine(Result.Options.DataDir, 'rhemalice-food.fdb');
  Result.DatabasePresent := TFile.Exists(Result.DatabasePath) and (TFile.GetSize(Result.DatabasePath) > 0);
  // IP gravado de uma instalação anterior que seja de VPN (ex.: 26.x) não vale se há endereço de rede local.
  if (Result.Options.ServerIp <> '') and (TDeploymentRules.AddressRank(Result.Options.ServerIp) = 2) then
  begin
    Addresses := TDeploymentRules.PreferLan(TWindowsDeploymentProbe.Addresses);
    if (Length(Addresses) > 0) and (TDeploymentRules.AddressRank(Addresses[0]) < 2) then
      Result.Options.ServerIp := '';
  end;
  if Result.Options.ServerIp = '' then
  begin
    // A rede local vem antes de VPN/sobreposição (ex.: 26.x do Radmin/Hamachi).
    Addresses := TDeploymentRules.PreferLan(TWindowsDeploymentProbe.Addresses);
    for I := 0 to High(Addresses) do
      if not Addresses[I].StartsWith('127.') and not Addresses[I].StartsWith('169.254.') then
      begin
        Result.Options.ServerIp := Addresses[I];
        Break;
      end;
  end;
  Hex := '';
  WebRoot := TPath.Combine(TPath.Combine(Result.Options.DataDir, 'certificates'), 'rhemalice-food-ca.crt');
  if TFile.Exists(WebRoot) then
    Hex := UpperCase(THashSHA2.GetHashStringFromFile(WebRoot));
  for I := 1 to Length(Hex) do
  begin
    if (I > 1) and Odd(I) then
      Result.CaFingerprint := Result.CaFingerprint + ':';
    Result.CaFingerprint := Result.CaFingerprint + Hex[I];
  end;
  Result.Certificate := TWindowsDeploymentProbe.Certificate(Result.Options.HttpsPort);
  Result.Firewall := TWindowsDeploymentProbe.Firewall(Result.Options.Port, Result.Options.HttpsPort);
  if Result.Installed then
    Result.Healthy := CheckHealth(Result.Options, Result.HealthUrl);
  // Terminal: configuração própria; a máquina que só tem o Desktop abre já nesse modo.
  Result.Terminal := TSetupTerminal.Load;
  Result.Options.ServerUrl := Result.Terminal.ServerUrl;
  if Result.Terminal.Installed and (Result.Terminal.ServerUrl <> '') then
    Result.TerminalHealthy := TSetupTerminal.CheckServer(Result.Terminal.ServerUrl, Name);
  if Result.Terminal.Installed and not Result.Installed then
    Result.Options.Mode := smTerminal;
  try
    Result.Manifest := FetchManifest(Result.Options.Source);
    Result.ManifestLoaded := True;
  except
    on E: Exception do
      Result.SourceError := E.Message;
  end;
end;

class function TSetupEngine.InstalledFolder: string;
begin
  Result := ServiceBinaryFolder(DefaultServiceName);
  if Result = '' then
    Result := DefaultOptions.InstallDir;
end;

class function TSetupEngine.TerminalFolder: string;
var
  Config: TTerminalConfig;
begin
  Config := TSetupTerminal.Load;
  if Config.Installed then
    Result := Config.InstallDir
  else
    Result := '';
end;

class function TSetupEngine.ActionFor(const AState: TSetupState): TSetupAction;
var
  Comparison: Integer;
  Installed: Boolean;
  Version: string;
begin
  if not AState.ManifestLoaded then
    Exit(saNone);
  if AState.Options.Mode = smTerminal then
  begin
    Installed := AState.Terminal.Installed;
    Version := AState.Terminal.Version;
  end
  else
  begin
    Installed := AState.Installed;
    Version := AState.InstalledVersion;
  end;
  if not Installed or ((AState.Options.Mode <> smTerminal) and AState.Orphan) then
    Exit(saInstall);
  if Version = '' then
    Exit(saUpdate);
  Comparison := TRelease.CompareVersions(AState.Manifest.Version, Version);
  if Comparison > 0 then
    Result := saUpdate
  else if Comparison = 0 then
    Result := saRepair
  else
    // Nunca rebaixar silenciosamente: a fonte publicada é mais antiga que a instalação.
    Result := saNone;
end;

{ ---- Origem e download ----------------------------------------------------------------------- }

function IsUrl(const ASource: string): Boolean;
begin
  Result := StartsText('https://', ASource) or StartsText('http://', ASource);
end;

class function TSetupEngine.ReadSource(const ASource, AFileName: string): TBytes;
var
  Client: THTTPClient;
  Response: IHTTPResponse;
  Stream: TBytesStream;
begin
  if not IsUrl(ASource) then
    Exit(TFile.ReadAllBytes(TPath.Combine(ASource, AFileName)));
  Client := THTTPClient.Create;
  Stream := TBytesStream.Create;
  try
    Client.ConnectionTimeout := 10000;
    Client.ResponseTimeout := 30000;
    Client.CustomHeaders['Cache-Control'] := 'no-cache';
    Response := Client.Get(TRelease.FileUrl(ASource, AFileName), Stream);
    if Response.StatusCode <> 200 then
      raise ESetupFailed.CreateFmt('%s respondeu %d.', [TRelease.FileUrl(ASource, AFileName), Response.StatusCode]);
    Result := Copy(Stream.Bytes, 0, Stream.Size);
  finally
    Stream.Free;
    Client.Free;
  end;
end;

class function TSetupEngine.FetchManifest(const ASource: string): TReleaseManifest;
var
  Attempt: Integer;
begin
  // O manifesto e a assinatura são trocados juntos no servidor; uma leitura no meio da troca é
  // repetida uma vez antes de acusar assinatura inválida.
  for Attempt := 1 to 2 do
    try
      Exit(TRelease.Parse(ReadSource(ASource, 'latest.json'),
        TEncoding.UTF8.GetString(ReadSource(ASource, 'latest.json.sig'))));
    except
      on E: EReleaseInvalid do
        if Attempt = 2 then raise else Sleep(1500);
    end;
end;

procedure TSetupEngine.Fetch(const ASource: string; const AFile: TReleaseFile; const ATarget: string);
var
  Client: THTTPClient;
  Response: IHTTPResponse;
  Stream: TFileStream;
  Received: Int64;
begin
  ForceDirectories(ExtractFilePath(ATarget));
  if TFile.Exists(ATarget) and (TFile.GetSize(ATarget) = AFile.Size) and
    (TRelease.FileSha256Hex(ATarget) = AFile.Sha256) then
  begin
    Say('Arquivo já baixado e conferido: ' + AFile.FileName);
    Exit;
  end;
  if not IsUrl(ASource) then
    TFile.Copy(TPath.Combine(ASource, AFile.FileName), ATarget, True)
  else
  begin
    Client := THTTPClient.Create;
    Stream := TFileStream.Create(ATarget, fmCreate);
    try
      Client.ConnectionTimeout := 10000;
      Client.ResponseTimeout := 60000;
      Received := 0;
      Client.ReceiveDataCallBack :=
        procedure(const Sender: TObject; AContentLength, AReadCount: Int64; var AAbort: Boolean)
        begin
          if (AFile.Size > 0) and (AReadCount - Received > 1024 * 1024) then
          begin
            Received := AReadCount;
            Step(Format('Baixando %s (%d de %d MB)', [AFile.FileName, AReadCount div 1048576,
              AFile.Size div 1048576]), 5 + Round(25 * AReadCount / AFile.Size));
          end;
        end;
      Response := Client.Get(TRelease.FileUrl(ASource, AFile.FileName), Stream);
      if Response.StatusCode <> 200 then
        raise ESetupFailed.CreateFmt('Download de %s respondeu %d.', [AFile.FileName, Response.StatusCode]);
    finally
      Stream.Free;
      Client.Free;
    end;
  end;
  if (TFile.GetSize(ATarget) <> AFile.Size) or (TRelease.FileSha256Hex(ATarget) <> AFile.Sha256) then
  begin
    TFile.Delete(ATarget);
    raise ESetupFailed.CreateFmt('%s não confere com o manifesto assinado (tamanho ou SHA-256).', [AFile.FileName]);
  end;
  Say('Baixado e conferido (SHA-256): ' + AFile.FileName);
end;

class procedure TSetupEngine.Extract(const AZip, ATarget: string);
var
  Zip: TZipFile;
  Name: string;
  Root: string;
begin
  if TDirectory.Exists(ATarget) then
    TDirectory.Delete(ATarget, True);
  ForceDirectories(ATarget);
  Root := IncludeTrailingPathDelimiter(TPath.GetFullPath(ATarget));
  Zip := TZipFile.Create;
  try
    Zip.Open(AZip, zmRead);
    for Name in Zip.FileNames do
      if (Pos('..', Name) > 0) or (Pos(':', Name) > 0) or Name.StartsWith('/') or Name.StartsWith('\') or
        not TPath.GetFullPath(TPath.Combine(Root, Name.Replace('/', '\'))).StartsWith(Root, True) then
        raise ESetupFailed.Create('Pacote com caminho inválido: ' + Name);
    Zip.ExtractAll(ATarget);
  finally
    Zip.Free;
  end;
end;

{ ---- Execução -------------------------------------------------------------------------------- }

constructor TSetupEngine.Create(const ALog: TSetupLog; const AProgress: TSetupProgress);
begin
  inherited Create;
  FLog := ALog;
  FProgress := AProgress;
end;

procedure TSetupEngine.Say(const AText: string);
begin
  if FLogFile <> '' then
    try
      TFile.AppendAllText(FLogFile, FormatDateTime('hh:nn:ss ', Now) + AText + sLineBreak, TEncoding.UTF8);
    except
      // Log em disco é conveniência; a tela continua mostrando tudo.
    end;
  if Assigned(FLog) then
    FLog(AText);
end;

procedure TSetupEngine.Step(const AText: string; const APercent: Integer);
begin
  if Assigned(FProgress) then
    FProgress(AText, APercent);
end;

function TSetupEngine.RunPowerShell(const AScript: string; const AArguments: TArray<string>): Integer;
var
  Security: TSecurityAttributes;
  ReadPipe, WritePipe: THandle;
  StartInfo: TStartupInfo;
  Info: TProcessInformation;
  Command, Argument, Pending, Line: string;
  Buffer: array[0..4095] of Byte;
  Count: DWORD;
  Encoding: TEncoding;
  ExitCode_: DWORD;
  Break_: Integer;
  Chunk: TBytes;
begin
  Command := Format('powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "%s"', [AScript]);
  for Argument in AArguments do
    if Argument.StartsWith('-') then
      Command := Command + ' ' + Argument
    else
      Command := Command + ' "' + Argument.Replace('"', '') + '"';
  Security.nLength := SizeOf(Security);
  Security.bInheritHandle := True;
  Security.lpSecurityDescriptor := nil;
  if not CreatePipe(ReadPipe, WritePipe, @Security, 0) then
    RaiseLastOSError;
  SetHandleInformation(ReadPipe, HANDLE_FLAG_INHERIT, 0);
  FillChar(StartInfo, SizeOf(StartInfo), 0);
  StartInfo.cb := SizeOf(StartInfo);
  StartInfo.dwFlags := STARTF_USESTDHANDLES or STARTF_USESHOWWINDOW;
  StartInfo.wShowWindow := SW_HIDE;
  StartInfo.hStdOutput := WritePipe;
  StartInfo.hStdError := WritePipe;
  StartInfo.hStdInput := GetStdHandle(STD_INPUT_HANDLE);
  UniqueString(Command);
  if not CreateProcess(nil, PChar(Command), nil, nil, True, CREATE_NO_WINDOW, nil, nil, StartInfo, Info) then
  begin
    CloseHandle(ReadPipe);
    CloseHandle(WritePipe);
    RaiseLastOSError;
  end;
  CloseHandle(WritePipe);
  // Saída redirecionada do Windows PowerShell 5.1 sai na página de código OEM.
  Encoding := TEncoding.GetEncoding(GetOEMCP);
  try
    Pending := '';
    while ReadFile(ReadPipe, Buffer, SizeOf(Buffer), Count, nil) and (Count > 0) do
    begin
      SetLength(Chunk, Count);
      Move(Buffer[0], Chunk[0], Count);
      Pending := Pending + Encoding.GetString(Chunk);
      Break_ := Pending.IndexOf(#10);
      while Break_ >= 0 do
      begin
        Line := Pending.Substring(0, Break_).TrimRight;
        Pending := Pending.Substring(Break_ + 1);
        if Line <> '' then
          Say('  ' + Line);
        Break_ := Pending.IndexOf(#10);
      end;
    end;
    if Trim(Pending) <> '' then
      Say('  ' + Trim(Pending));
  finally
    Encoding.Free;
    CloseHandle(ReadPipe);
  end;
  WaitForSingleObject(Info.hProcess, INFINITE);
  GetExitCodeProcess(Info.hProcess, ExitCode_);
  CloseHandle(Info.hProcess);
  CloseHandle(Info.hThread);
  Result := ExitCode_;
end;

function TSetupEngine.RunAndWait(const ACommand: string; const ATimeoutMs: Cardinal): Integer;
var
  StartInfo: TStartupInfo;
  Info: TProcessInformation;
  Command: string;
  Wait: DWORD;
  Code: DWORD;
begin
  FillChar(StartInfo, SizeOf(StartInfo), 0);
  StartInfo.cb := SizeOf(StartInfo);
  StartInfo.dwFlags := STARTF_USESHOWWINDOW;
  StartInfo.wShowWindow := SW_HIDE;
  Command := ACommand;
  UniqueString(Command);
  if not CreateProcess(nil, PChar(Command), nil, nil, False, CREATE_NO_WINDOW, nil, nil, StartInfo, Info) then
    RaiseLastOSError;
  try
    Wait := WaitForSingleObject(Info.hProcess, ATimeoutMs);
    if Wait = WAIT_TIMEOUT then
    begin
      TerminateProcess(Info.hProcess, 1);
      Exit(-1);
    end;
    if not GetExitCodeProcess(Info.hProcess, Code) then
      RaiseLastOSError;
    Result := Code;
  finally
    CloseHandle(Info.hProcess);
    CloseHandle(Info.hThread);
  end;
end;

class function TSetupEngine.ProcessesInFolder(const AFolder: string): TArray<string>;
var
  Snapshot, Process: THandle;
  Entry: TProcessEntry32;
  Path: array[0..MAX_PATH * 2] of Char;
  Size: DWORD;
  Folder: string;
begin
  Result := nil;
  Folder := IncludeTrailingPathDelimiter(TPath.GetFullPath(AFolder));
  Snapshot := CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if Snapshot = INVALID_HANDLE_VALUE then
    Exit;
  try
    Entry.dwSize := SizeOf(Entry);
    if Process32First(Snapshot, Entry) then
      repeat
        if (Entry.th32ProcessID = GetCurrentProcessId) or not StartsText('RhemAliceFood', Entry.szExeFile) then
          Continue;
        Process := OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, False, Entry.th32ProcessID);
        if Process = 0 then
          Continue;
        try
          Size := Length(Path);
          if QueryFullProcessImageNameW(Process, 0, @Path[0], Size) and StartsText(Folder, string(Path)) then
            Result := Result + [string(Entry.szExeFile)];
        finally
          CloseHandle(Process);
        end;
      until not Process32Next(Snapshot, Entry);
  finally
    CloseHandle(Snapshot);
  end;
end;

procedure TSetupEngine.ReleaseInstallFolder(const AOptions: TSetupOptions);
var
  StopEvent: THandle;
  Started: UInt64;
  Busy: TArray<string>;
  Script, Exe: string;
  Code: Integer;
begin
  Script := TPath.Combine(AOptions.InstallDir, 'scripts\install-service.ps1');
  Exe := TPath.Combine(AOptions.InstallDir, 'RhemAliceFood.Server.exe');
  if TFile.Exists(Script) and TFile.ReadAllText(Script).Contains('[switch]$Stop') then
  begin
    Say('Parando o serviço ' + AOptions.ServiceName + ' com verificação de processo...');
    Code := RunPowerShell(Script, ['-Stop', '-Name', AOptions.ServiceName, '-BinaryPath', Exe]);
    if Code <> 0 then
      raise ESetupFailed.CreateFmt('O serviço %s não parou com segurança (código %d). Reinicie o Windows e tente novamente.',
        [AOptions.ServiceName, Code]);
  end
  else if TWindowsDeploymentProbe.Service(AOptions.ServiceName).State = 'running' then
  begin
    Say('Parando o serviço ' + AOptions.ServiceName + ' (instalação anterior)...');
    if not ControlServiceState(AOptions.ServiceName, False) then
      raise ESetupFailed.Create('O serviço não parou em 45 segundos.');
  end;
  // Servidor iniciado pelo Desktop sem serviço (--background) desta sessão.
  StopEvent := OpenEvent(EVENT_MODIFY_STATE, False, 'Local\RhemAliceFoodServerStop');
  if StopEvent <> 0 then
  begin
    SetEvent(StopEvent);
    CloseHandle(StopEvent);
  end;
  Started := GetTickCount64;
  repeat
    Busy := ProcessesInFolder(AOptions.InstallDir);
    if Length(Busy) = 0 then
      Exit;
    Sleep(500);
  until GetTickCount64 - Started > 15000;
  raise ESetupFailed.Create('Feche estes programas antes de continuar: ' + string.Join(', ', Busy) + '.');
end;

procedure TSetupEngine.PruneBackups(const ADataDir: string);
var
  Folders: TArray<string>;
  I: Integer;
begin
  if not TDirectory.Exists(TPath.Combine(ADataDir, 'backups')) then
    Exit;
  Folders := TDirectory.GetDirectories(TPath.Combine(ADataDir, 'backups'));
  TArray.Sort<string>(Folders);
  for I := 0 to Length(Folders) - 4 do
    try
      TDirectory.Delete(Folders[I], True);
    except
      on E: Exception do
        Say('Backup antigo não removido: ' + Folders[I]);
    end;
end;

procedure CopyTree(const ASource, ATarget: string);
var
  FileName, Relative: string;
begin
  for FileName in TDirectory.GetFiles(ASource, '*', TSearchOption.soAllDirectories) do
  begin
    Relative := FileName.Substring(Length(IncludeTrailingPathDelimiter(ASource)));
    ForceDirectories(ExtractFilePath(TPath.Combine(ATarget, Relative)));
    TFile.Copy(FileName, TPath.Combine(ATarget, Relative), True);
  end;
end;

function TSetupEngine.Backup(const AState: TSetupState): string;
var
  Database, GBak, Target, Folder: string;
  Code: Integer;
begin
  Result := TPath.Combine(TPath.Combine(AState.Options.DataDir, 'backups'),
    FormatDateTime('yyyymmdd-hhnnss', Now) + '-' + IfThen(AState.InstalledVersion <> '', AState.InstalledVersion, 'anterior'));
  ForceDirectories(Result);
  Database := AState.DatabasePath;
  if Database = '' then
    Database := TPath.Combine(AState.Options.DataDir, 'rhemalice-food.fdb');
  if not TFile.Exists(Database) or (TFile.GetSize(Database) = 0) then
    raise ESetupFailed.Create('Banco de dados não encontrado em ' + Database + '. Nada foi alterado.');
  GBak := TPath.Combine(AState.Options.InstallDir, 'firebird\gbak.exe');
  if not TFile.Exists(GBak) then
    raise ESetupFailed.Create('gbak.exe não encontrado na instalação; backup consistente impossível. Nada foi alterado.');
  Target := TPath.Combine(Result, 'database.fbk');
  Code := RunAndWait(Format('"%s" -b -g -user SYSDBA "%s" "%s"', [GBak, Database, Target]), 300000);
  if (Code <> 0) or not TFile.Exists(Target) or (TFile.GetSize(Target) = 0) then
    raise ESetupFailed.CreateFmt('Backup do banco falhou (gbak %d). Nada foi alterado.', [Code]);
  Say('Backup consistente do banco: ' + Target);
  if (AState.ServiceIniPath <> '') and TFile.Exists(AState.ServiceIniPath) then
  begin
    ForceDirectories(TPath.Combine(Result, 'config'));
    TFile.Copy(AState.ServiceIniPath, TPath.Combine(Result, 'config\RhemAliceFood.Server.ini'), True);
  end;
  Folder := TPath.Combine(AState.Options.DataDir, 'certificates');
  if TDirectory.Exists(Folder) then
    CopyTree(Folder, TPath.Combine(Result, 'certificates'));
  Folder := TPath.Combine(AState.Options.DataDir, 'images');
  if TDirectory.Exists(Folder) then
    CopyTree(Folder, TPath.Combine(Result, 'images'));
  if TDirectory.Exists(AState.Options.InstallDir) then
  begin
    CopyTree(AState.Options.InstallDir, TPath.Combine(Result, 'bin'));
    Say('Backup dos programas: ' + TPath.Combine(Result, 'bin'));
  end;
  PruneBackups(AState.Options.DataDir);
end;

procedure TSetupEngine.Restore(const AOptions: TSetupOptions; const ABackup: string);
var
  Url, GBak, Database, BackupDatabase: string;
begin
  Say('Restaurando a versão anterior...');
  ControlServiceState(AOptions.ServiceName, False);
  if TDirectory.Exists(TPath.Combine(ABackup, 'bin')) then
    CopyTree(TPath.Combine(ABackup, 'bin'), AOptions.InstallDir);
  if TDirectory.Exists(TPath.Combine(ABackup, 'config')) and TFile.Exists(
    TPath.Combine(ABackup, 'config\RhemAliceFood.Server.ini')) then
    TFile.Copy(TPath.Combine(ABackup, 'config\RhemAliceFood.Server.ini'),
      TPath.Combine(AOptions.DataDir, 'RhemAliceFood.Server.ini'), True);
  if TDirectory.Exists(TPath.Combine(ABackup, 'certificates')) then
    CopyTree(TPath.Combine(ABackup, 'certificates'), TPath.Combine(AOptions.DataDir, 'certificates'));
  if TDirectory.Exists(TPath.Combine(ABackup, 'images')) then
    CopyTree(TPath.Combine(ABackup, 'images'), TPath.Combine(AOptions.DataDir, 'images'));
  BackupDatabase := TPath.Combine(ABackup, 'database.fbk');
  if TFile.Exists(BackupDatabase) then
  begin
    GBak := TPath.Combine(AOptions.InstallDir, 'firebird\gbak.exe');
    Database := TPath.Combine(AOptions.DataDir, 'rhemalice-food.fdb');
    if not TFile.Exists(GBak) then
      raise ESetupFailed.Create('gbak.exe ausente para restaurar o banco. Backup preservado em ' + ABackup + '.');
    if TFile.Exists(Database) then
      TFile.Delete(Database);
    if RunAndWait(Format('"%s" -c -user SYSDBA "%s" "%s"', [GBak, BackupDatabase, Database]), 300000) <> 0 then
      raise ESetupFailed.Create('A restauração do banco falhou. Backup preservado em ' + ABackup + '.');
  end;
  if ControlServiceState(AOptions.ServiceName, True) and CheckHealth(AOptions, Url) then
    Say('Versão anterior restaurada e respondendo em ' + Url + '.')
  else
    Say('ATENÇÃO: a versão anterior foi restaurada, mas o serviço não respondeu. Backup em ' + ABackup + '.');
end;

function InstallerArguments(const AOptions: TSetupOptions; const APackage: string): TArray<string>;
var
  Name: string;
begin
  Result := ['-PackageDir', APackage, '-InstallDir', AOptions.InstallDir, '-DataDir', AOptions.DataDir,
    '-Port', IntToStr(AOptions.Port), '-HttpsPort', IntToStr(AOptions.HttpsPort), '-Name', AOptions.ServiceName,
    '-EstablishmentName', AOptions.EstablishmentName, '-InstallationId', AOptions.InstallationId];
  if Trim(AOptions.ServerIp) <> '' then
    Result := Result + ['-ServerIp', Trim(AOptions.ServerIp)];
  if AOptions.MigrateToLocalCa then
    Result := Result + ['-NewCertificateAuthority']
  else if Trim(AOptions.CertificateThumbprint) <> '' then
    Result := Result + ['-CertificateThumbprint', Trim(AOptions.CertificateThumbprint)];
  if Trim(AOptions.HostNames) <> '' then
  begin
    Result := Result + ['-HostNames'];
    for Name in AOptions.HostNames.Split([',', ';', ' ']) do
      if Trim(Name) <> '' then
        Result := Result + [Trim(Name)];
  end;
  if Trim(AOptions.PublicHost) <> '' then
    Result := Result + ['-PublicHost', Trim(AOptions.PublicHost)];
  if AOptions.LoadDemo then
    Result := Result + ['-LoadDemo'];
end;

// Serviço registrado sem a pasta dos programas (apagada à mão): não há o que parar nem o que salvar nos
// programas. Com banco, guarda uma cópia do arquivo e deixa o instalador refazer o serviço mantendo os
// dados; sem banco, remove o serviço abandonado para a instalação seguir como nova.
procedure TSetupEngine.PrepareOrphan(const AState: TSetupState; const AOptions: TSetupOptions; const AFolder: string);
var
  Target: string;
  Code: Integer;
begin
  Say('Instalação anterior incompleta: o serviço ' + AOptions.ServiceName + ' existe, mas os programas não estão em ' +
    AOptions.InstallDir + '.');
  if AState.DatabasePresent then
  begin
    Target := TPath.Combine(TPath.Combine(TPath.Combine(AOptions.DataDir, 'backups'),
      FormatDateTime('yyyymmdd-hhnnss', Now) + '-incompleta'), 'rhemalice-food.fdb');
    ForceDirectories(ExtractFilePath(Target));
    TFile.Copy(AState.DatabasePath, Target, True);
    Say('Cópia do banco existente guardada em ' + Target + '; o banco será mantido.');
  end
  else
  begin
    Say('Nenhum banco de dados encontrado: seguindo como instalação nova (removendo o serviço abandonado).');
    Code := RunPowerShell(TPath.Combine(AFolder, 'scripts\install-service.ps1'),
      ['-Uninstall', '-Name', AOptions.ServiceName]);
    if Code <> 0 then
      raise ESetupFailed.CreateFmt('Não foi possível remover o serviço abandonado %s (código %d). Nada foi alterado.',
        [AOptions.ServiceName, Code]);
  end;
end;

function TSetupEngine.Install(const AState: TSetupState; const AOptions: TSetupOptions): string;
var
  Package, Folder, BackupFolder, Url: string;
  Manifest: TReleaseManifest;
  Code: Integer;
begin
  if AOptions.Mode = smTerminal then
    Exit(InstallTerminal(AState, AOptions));
  ForceDirectories(TPath.Combine(AOptions.DataDir, 'logs'));
  FLogFile := TPath.Combine(TPath.Combine(AOptions.DataDir, 'logs'), 'setup-' + FormatDateTime('yyyy-mm-dd', Now) + '.log');
  Step('Conferindo a versão publicada', 2);
  Manifest := FetchManifest(AOptions.Source);
  Say(Format('Versão publicada %s (assinatura conferida). Instalada: %s.',
    [Manifest.Version, IfThen(AState.InstalledVersion <> '', AState.InstalledVersion,
     IfThen(AState.Installed, 'anterior ao Setup', 'nenhuma'))]));
  Package := TPath.Combine(TPath.Combine(AOptions.DataDir, 'updates'), Manifest.Package.FileName);
  Fetch(AOptions.Source, Manifest.Package, Package);
  Step('Extraindo o pacote', 32);
  Folder := TPath.Combine(TPath.Combine(AOptions.DataDir, 'updates'), Manifest.Version);
  Extract(Package, Folder);
  if not TFile.Exists(TPath.Combine(Folder, 'scripts\install-server.ps1')) then
    raise ESetupFailed.Create('Pacote sem scripts\install-server.ps1.');
  BackupFolder := '';
  if AState.Orphan then
    PrepareOrphan(AState, AOptions, Folder)
  else if AState.Installed and not AState.DatabasePresent then
    raise ESetupFailed.Create('O banco de dados da instalação existente não foi encontrado em ' +
      AState.DatabasePath + '. Atualização abortada; nada foi alterado.');
  if AState.Installed and not AState.Orphan then
  begin
    Step('Liberando os arquivos da instalação atual', 38);
    ReleaseInstallFolder(AOptions);
    Step('Fazendo backup do banco e dos programas', 42);
    BackupFolder := Backup(AState);
  end;
  Step('Instalando (serviço, certificado, firewall)', 50);
  Code := RunPowerShell(TPath.Combine(Folder, 'scripts\install-server.ps1'), InstallerArguments(AOptions, Folder));
  if Code <> 0 then
  begin
    Say(Format('O instalador terminou com erro (%d).', [Code]));
    if BackupFolder <> '' then
      Restore(AOptions, BackupFolder);
    raise ESetupFailed.CreateFmt('A instalação falhou (código %d). Detalhes em %s.', [Code, FLogFile]);
  end;
  Step('Conferindo o servidor', 95);
  if not CheckHealth(AOptions, Url) then
  begin
    if BackupFolder <> '' then
      Restore(AOptions, BackupFolder);
    raise ESetupFailed.Create('O servidor não respondeu depois da instalação. Detalhes em ' + FLogFile + '.');
  end;
  TDirectory.Delete(Folder, True);
  Step('Concluído', 100);
  Say('RhemAlice-Food ' + Manifest.Version + ' instalado e respondendo em ' + Url + '.');
  Result := Manifest.Version;
end;

procedure TSetupEngine.Uninstall(const AOptions: TSetupOptions; const ARemoveCertificates: Boolean);
var
  Script, Copy_: string;
  Arguments: TArray<string>;
  Code: Integer;
begin
  if AOptions.Mode = smTerminal then
  begin
    UninstallTerminal(AOptions);
    Exit;
  end;
  ForceDirectories(TPath.Combine(AOptions.DataDir, 'logs'));
  FLogFile := TPath.Combine(TPath.Combine(AOptions.DataDir, 'logs'), 'setup-' + FormatDateTime('yyyy-mm-dd', Now) + '.log');
  Script :=TPath.Combine(AOptions.InstallDir, 'scripts\install-server.ps1');
  if not TFile.Exists(Script) then
    raise ESetupFailed.Create('Instalação sem scripts\install-server.ps1; remova pelo pacote original.');
  Step('Liberando os arquivos', 10);
  ReleaseInstallFolder(AOptions);
  // O script apaga a pasta de programas (-RemoveFiles): roda a partir de uma cópia temporária.
  Copy_ := TPath.Combine(TPath.GetTempPath, 'RhemAliceFood.Uninstall');
  ForceDirectories(Copy_);
  TFile.Copy(Script, TPath.Combine(Copy_, 'install-server.ps1'), True);
  TFile.Copy(TPath.Combine(AOptions.InstallDir, 'scripts\install-service.ps1'), TPath.Combine(Copy_, 'install-service.ps1'), True);
  Arguments := ['-Uninstall', '-RemoveFiles', '-InstallDir', AOptions.InstallDir, '-DataDir', AOptions.DataDir,
    '-Port', IntToStr(AOptions.Port), '-HttpsPort', IntToStr(AOptions.HttpsPort), '-Name', AOptions.ServiceName];
  if ARemoveCertificates then
    Arguments := Arguments + ['-RemoveCertificates'];
  Step('Removendo serviço, firewall, HTTP.sys e programas', 40);
  Code := RunPowerShell(TPath.Combine(Copy_, 'install-server.ps1'), Arguments);
  TDirectory.Delete(Copy_, True);
  if Code <> 0 then
    raise ESetupFailed.CreateFmt('A remoção falhou (código %d). Detalhes em %s.', [Code, FLogFile]);
  Step('Concluído', 100);
  Say('RhemAlice-Food removido. Banco, imagens, logs e configuração continuam em ' + AOptions.DataDir + '.');
end;

{ ---- Terminal: só o Desktop ------------------------------------------------------------------- }

const
  // O que o Desktop precisa para rodar sozinho: o executável, a libsodium (senhas/assinaturas), os
  // estilos visuais (opcionais) e version.txt. Servidor, banco (Firebird), web e fiscal ficam de fora.
  TerminalFiles: array[0..2] of string = ('RhemAliceFood.Desktop.exe', 'libsodium.dll', 'RhemAliceFood.Setup.exe');

procedure TSetupEngine.WaitForFolderFree(const AFolder: string);
var
  Started: UInt64;
  Busy: TArray<string>;
begin
  if not TDirectory.Exists(AFolder) then
    Exit;
  Started := GetTickCount64;
  repeat
    Busy := ProcessesInFolder(AFolder);
    if Length(Busy) = 0 then
      Exit;
    Sleep(500);
  until GetTickCount64 - Started > 15000;
  raise ESetupFailed.Create('Feche estes programas antes de continuar: ' + string.Join(', ', Busy) + '.');
end;

function TSetupEngine.InstallTerminal(const AState: TSetupState; const AOptions: TSetupOptions): string;
var
  DataDir, Package, Folder, BackupFolder, Url, Item, Target, HealthText, TerminalDir: string;
  Manifest: TReleaseManifest;
  Config: TTerminalConfig;
  Existed: Boolean;
begin
  FWarning := '';
  if not TSetupTerminal.TryNormalizeUrl(AOptions.ServerUrl, Url) then
    raise ESetupFailed.Create('Informe o endereço do servidor da rede, por exemplo 192.168.10.113:8090 ou ' +
      'https://servidor:8443.');
  TerminalDir := ExcludeTrailingPathDelimiter(Trim(AOptions.InstallDir));
  if (TerminalDir = '') or SameText(TerminalDir, ExcludeTrailingPathDelimiter(DefaultOptions.InstallDir)) or
    SameText(TerminalDir, ExcludeTrailingPathDelimiter(AState.Options.InstallDir)) then
    raise ESetupFailed.Create('A pasta do terminal não pode ser a pasta do servidor. Use outra pasta.');
  DataDir := TSetupTerminal.DataDir;
  ForceDirectories(TPath.Combine(DataDir, 'logs'));
  FLogFile := TPath.Combine(TPath.Combine(DataDir, 'logs'), 'setup-' + FormatDateTime('yyyy-mm-dd', Now) + '.log');
  Say('Modo Terminal: instala só o Desktop; sem serviço, banco, certificado, HTTP.sys nem firewall.');
  Step('Conferindo a versão publicada', 2);
  Manifest := FetchManifest(AOptions.Source);
  Say(Format('Versão publicada %s (assinatura conferida). Terminal instalado: %s.',
    [Manifest.Version, IfThen(AState.Terminal.Installed, IfThen(AState.Terminal.Version <> '',
      AState.Terminal.Version, 'anterior ao Setup'), 'nenhum')]));
  Package := TPath.Combine(TPath.Combine(DataDir, 'updates'), Manifest.Package.FileName);
  Fetch(AOptions.Source, Manifest.Package, Package);
  Step('Extraindo o pacote', 32);
  Folder := TPath.Combine(TPath.Combine(DataDir, 'updates'), Manifest.Version);
  Extract(Package, Folder);
  for Item in TerminalFiles do
    if (Item <> 'RhemAliceFood.Setup.exe') and not TFile.Exists(TPath.Combine(Folder, Item)) then
      raise ESetupFailed.Create('Pacote sem ' + Item + '.');
  Step('Liberando a pasta do terminal', 40);
  WaitForFolderFree(TerminalDir);
  Existed := TDirectory.Exists(TerminalDir);
  BackupFolder := '';
  if Existed and (Length(TDirectory.GetFiles(TerminalDir, '*', TSearchOption.soAllDirectories)) > 0) then
  begin
    Step('Guardando a versão atual do terminal', 45);
    BackupFolder := TPath.Combine(TPath.Combine(TPath.Combine(DataDir, 'backups'),
      FormatDateTime('yyyymmdd-hhnnss', Now) + '-' + IfThen(AState.Terminal.Version <> '', AState.Terminal.Version,
      'anterior')), 'bin');
    CopyTree(TerminalDir, BackupFolder);
    PruneBackups(DataDir);
  end;
  Step('Copiando o Desktop', 55);
  try
    ForceDirectories(TerminalDir);
    for Item in TerminalFiles do
      if TFile.Exists(TPath.Combine(Folder, Item)) then
        TFile.Copy(TPath.Combine(Folder, Item), TPath.Combine(TerminalDir, Item), True);
    Target := TPath.Combine(TerminalDir, 'styles');
    if TDirectory.Exists(TPath.Combine(Folder, 'styles')) then
    begin
      if TDirectory.Exists(Target) then
        TDirectory.Delete(Target, True);
      CopyTree(TPath.Combine(Folder, 'styles'), Target);
    end;
    TFile.WriteAllText(TPath.Combine(TerminalDir, 'version.txt'), Manifest.Version, TEncoding.ASCII);
  except
    on E: Exception do
    begin
      Say('Falha ao copiar o Desktop: ' + E.Message);
      if BackupFolder <> '' then
      begin
        Say('Restaurando a versão anterior do terminal...');
        try
          CopyTree(BackupFolder, TerminalDir);
        except
          on R: Exception do
            Say('ATENÇÃO: a restauração falhou: ' + R.Message + '. Backup em ' + BackupFolder + '.');
        end;
      end
      else if not Existed then
        try
          TDirectory.Delete(TerminalDir, True);
        except
          // A pasta recém-criada fica para a próxima tentativa.
        end;
      raise ESetupFailed.Create('A instalação do terminal falhou: ' + E.Message);
    end;
  end;
  Step('Gravando a configuração da estação', 80);
  Config := Default(TTerminalConfig);
  Config.InstallDir := TerminalDir;
  Config.ServerUrl := Url;
  Config.Version := Manifest.Version;
  TSetupTerminal.Save(Config);
  try
    TSetupTerminal.WriteStationUrl(TSetupTerminal.StationFile, Url);
  except
    on E: Exception do
      raise ESetupFailed.Create('Não foi possível gravar a configuração da estação em ' +
        TSetupTerminal.StationFile + ': ' + E.Message);
  end;
  Say('Servidor da estação: ' + Url + ' (' + TSetupTerminal.StationFile + ', perfil do usuário que executou o Setup). ' +
    'Outro usuário do Windows nesta máquina deve usar "Configurar estação" no Desktop.');
  Step('Conferindo o servidor da rede', 92);
  if TSetupTerminal.CheckServer(Url, HealthText) then
    Say(HealthText)
  else
  begin
    FWarning := HealthText;
    Say('AVISO: ' + HealthText + ' O terminal foi instalado mesmo assim.');
  end;
  try
    TDirectory.Delete(Folder, True);
  except
    on E: Exception do
      Say('Pasta temporária não removida: ' + Folder);
  end;
  Step('Concluído', 100);
  Say('Terminal RhemAlice-Food ' + Manifest.Version + ' instalado em ' + TerminalDir + '.');
  Result := Manifest.Version;
end;

procedure TSetupEngine.UninstallTerminal(const AOptions: TSetupOptions);
var
  DataDir, TerminalDir: string;
  Config: TTerminalConfig;
begin
  Config := TSetupTerminal.Load;
  if not Config.Installed then
    raise ESetupFailed.Create('Este computador não tem um terminal instalado pelo Setup.');
  TerminalDir := Config.InstallDir;
  DataDir := TSetupTerminal.DataDir;
  ForceDirectories(TPath.Combine(DataDir, 'logs'));
  FLogFile := TPath.Combine(TPath.Combine(DataDir, 'logs'), 'setup-' + FormatDateTime('yyyy-mm-dd', Now) + '.log');
  Step('Liberando os arquivos', 10);
  WaitForFolderFree(TerminalDir);
  Step('Removendo o Desktop do terminal', 40);
  if TSetupCompletion.RemoveDesktopShortcut(TerminalDir) then
    Say('Atalho da Área de Trabalho removido.');
  if TDirectory.Exists(TerminalDir) then
    TDirectory.Delete(TerminalDir, True);
  TSetupTerminal.Forget;
  if TDirectory.Exists(TPath.Combine(DataDir, 'updates')) then
    TDirectory.Delete(TPath.Combine(DataDir, 'updates'), True);
  Step('Concluído', 100);
  Say('Terminal removido. A configuração da estação (' + TSetupTerminal.StationFile + ') e os logs foram preservados.');
end;

end.
