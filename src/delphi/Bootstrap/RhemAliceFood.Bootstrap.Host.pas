unit RhemAliceFood.Bootstrap.Host;

// Ciclo de vida do servidor, compartilhado pelo modo console e pelo serviço do Windows
// (equivalente ao IHost do ASP.NET Core). Start: configuração → log → migrações (ADR-0002)
// → Composition Root → HTTP. Stop: drena requisições ativas e libera transporte, factories,
// libsodium e log. Nenhuma das etapas depende do diretório de trabalho.

interface

uses
  RhemAliceFood.Application.Core.ServerLog, RhemAliceFood.Bootstrap.Settings,
  RhemAliceFood.Api.Server, RhemAliceFood.Infrastructure.Windows.InstanceGuard;

type
  TServerHost = class
  private
    FServiceMode: Boolean;
    FSettings: TServerSettings;
    FLog: IServerLog;
    FServer: TRhemAliceFoodApiServer;
    FGuard: TInstanceGuard;
    FMarkerPath: string;
    procedure AcquireSingleInstance;
    procedure CheckPreviousRun;
    procedure ReleaseRunMarker;
    function Mode: string;
  public
    constructor Create(const AServiceMode: Boolean);
    destructor Destroy; override;
    procedure Start;
    procedure Stop;
    property Settings: TServerSettings read FSettings;
  end;

implementation

uses
  Winapi.Windows, System.SysUtils, System.IOUtils,
  RhemAliceFood.Infrastructure.Core.Database,
  RhemAliceFood.Infrastructure.Migrations.Runner,
  RhemAliceFood.Infrastructure.Migrations.Schema,
  RhemAliceFood.Infrastructure.Logging.FileLog,
  RhemAliceFood.Infrastructure.Backup.LocalBackup,
  RhemAliceFood.Bootstrap.DependencyInjection;

function AppVersion: string;
var
  FileName: string;
begin
  FileName := TPath.Combine(ExtractFilePath(ParamStr(0)), 'version.txt');
  if TFile.Exists(FileName) then
    Result := Trim(TFile.ReadAllText(FileName))
  else
    Result := 'desenvolvimento';
end;

constructor TServerHost.Create(const AServiceMode: Boolean);
begin
  inherited Create;
  FServiceMode := AServiceMode;
end;

destructor TServerHost.Destroy;
begin
  Stop;
  FGuard.Free;
  inherited;
end;

function TServerHost.Mode: string;
begin
  if FServiceMode then
    Result := 'servico'
  else if SameText(ParamStr(1), '--background') then
    Result := 'background'
  else
    Result := 'console';
end;

procedure TServerHost.AcquireSingleInstance;
var
  Others, Msg: string;
begin
  FGuard := TInstanceGuard.Create;
  if FGuard.TryAcquire then
    Exit;
  Others := TInstanceGuard.OtherInstances;
  if Others = '' then
    Others := '(processo nao localizado; pode pertencer a outra conta)';
  Msg := Format('instance_conflict modo=%s pid=%d: outra instancia do servidor ja esta em execucao %s. ' +
    'Nao inicie o executavel manualmente quando o servico "RhemAliceFoodServer" esta instalado: ' +
    'pare o processo duplicado (Gerenciador de Tarefas) e use apenas o servico.',
    [Mode, GetCurrentProcessId, Others]);
  FLog.Error(Msg);
  TFileServerLog.Bootstrap(Msg);
  FreeAndNil(FGuard);
  raise EInstanceConflict.Create(Msg);
end;

procedure TServerHost.CheckPreviousRun;
begin
  // Marcador gravado no início e removido no encerramento limpo: se ainda existe, o processo
  // anterior morreu sem passar por Stop (kill, queda de energia ou falha fatal).
  FMarkerPath := TPath.Combine(FSettings.LogDirectory, 'server.running');
  try
    if TFile.Exists(FMarkerPath) then
      FLog.Error('encerramento_anterior_nao_limpo ' + Trim(TFile.ReadAllText(FMarkerPath)));
    TFile.WriteAllText(FMarkerPath, Format('pid=%d modo=%s inicio=%s', [GetCurrentProcessId, Mode,
      FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss', Now)]));
  except
    // Marcador é só diagnóstico.
  end;
end;

procedure TServerHost.ReleaseRunMarker;
begin
  try
    if (FMarkerPath <> '') and TFile.Exists(FMarkerPath) then
      TFile.Delete(FMarkerPath);
  except
  end;
end;

procedure TServerHost.Start;
var
  Database: TDbUnitOfWork;
  Scheme, Error: string;
begin
  if Assigned(FServer) then
    Exit;
  try
    FSettings := TServerSettings.Load(FServiceMode);
  except
    on E: Exception do
    begin
      // Ainda não há log normal: registra no log de bootstrap (ProgramData).
      TFileServerLog.Bootstrap(Format('startup_failed modo=%s pid=%d configuracao: %s: %s',
        [Mode, GetCurrentProcessId, E.ClassName, E.Message]));
      raise;
    end;
  end;
  FLog := TFileServerLog.Create(FSettings.LogDirectory, not FServiceMode);
  try
    FLog.Info(Format('inicio modo=%s pid=%d sessao=%d versao=%s exe=%s dados=%s porta=%d', [Mode,
      GetCurrentProcessId, TInstanceGuard.SessionId, AppVersion, ParamStr(0), FSettings.DataDirectory,
      FSettings.Port]));
    AcquireSingleInstance;
    CheckPreviousRun;
    // Restauração preparada pela API é aplicada com o banco fechado, antes das migrações.
    if not TLocalBackup.ApplyPendingRestore(FSettings.DataDirectory, FSettings.Database.DatabasePath,
      FSettings.ConfigFile, Error) then
      FLog.Error('restore_failed ' + Error);
    // Migrações versionadas antes de abrir a porta (ADR-0002).
    Database := TDbUnitOfWork.Create(FSettings.Database);
    try
      TMigrationRunner.Apply(Database.Connection, TProductionMigrations.All);
    finally
      Database.Free;
    end;
    FServer := TCompositionRoot.CreateApiServer(FSettings, FLog,
      TPath.Combine(ExtractFilePath(ParamStr(0)), 'libsodium.dll'));
    FServer.Start;
  except
    on E: Exception do
    begin
      FLog.Error('startup_failed ' + E.ClassName + ': ' + E.Message);
      if not (E is EInstanceConflict) and (TInstanceGuard.OtherInstances <> '') then
        FLog.Error('outras_instancias ' + TInstanceGuard.OtherInstances);
      FreeAndNil(FServer);
      ReleaseRunMarker;
      raise;
    end;
  end;
  Scheme := FSettings.BindAddress;
  if Scheme = '0.0.0.0' then
    Scheme := '0.0.0.0 (rede local)';
  FLog.Info(Format('API ativa em http://%s:%d/ (%s).', [Scheme, FSettings.Port, FSettings.Describe]));
  if FSettings.HttpsPort <> 0 then
    FLog.Info(Format('HTTPS ativo na porta %d (certificado associado pelo instalador).', [FSettings.HttpsPort]));
end;

procedure TServerHost.Stop;
begin
  // Idempotente e serializado: pode ser chamado pelo console (Enter/Ctrl+C) ou pelo SCM.
  TMonitor.Enter(Self);
  try
    if not Assigned(FServer) then
      Exit;
    FServer.Stop;
    FreeAndNil(FServer);
    if Assigned(FLog) then
      FLog.Info(Format('API encerrada (pid=%d).', [GetCurrentProcessId]));
    ReleaseRunMarker;
  finally
    TMonitor.Exit(Self);
  end;
end;

end.
