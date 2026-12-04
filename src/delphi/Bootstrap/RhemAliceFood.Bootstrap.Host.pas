unit RhemAliceFood.Bootstrap.Host;

// Ciclo de vida do servidor, compartilhado pelo modo console e pelo serviço do Windows
// (equivalente ao IHost do ASP.NET Core). Start: configuração → log → migrações (ADR-0002)
// → Composition Root → HTTP. Stop: drena requisições ativas e libera transporte, factories,
// libsodium e log. Nenhuma das etapas depende do diretório de trabalho.

interface

uses
  RhemAliceFood.Application.Interfaces.ServerLog, RhemAliceFood.Bootstrap.Settings,
  RhemAliceFood.Api.Server;

type
  TServerHost = class
  private
    FServiceMode: Boolean;
    FSettings: TServerSettings;
    FLog: IServerLog;
    FServer: TRhemAliceFoodApiServer;
  public
    constructor Create(const AServiceMode: Boolean);
    destructor Destroy; override;
    procedure Start;
    procedure Stop;
    property Settings: TServerSettings read FSettings;
  end;

implementation

uses
  System.SysUtils, System.IOUtils,
  RhemAliceFood.Infrastructure.Context.Database,
  RhemAliceFood.Infrastructure.Migrations.Runner,
  RhemAliceFood.Infrastructure.Migrations.Schema,
  RhemAliceFood.Infrastructure.Logging.FileLog,
  RhemAliceFood.Infrastructure.Backup.LocalBackup,
  RhemAliceFood.Bootstrap.DependencyInjection;

constructor TServerHost.Create(const AServiceMode: Boolean);
begin
  inherited Create;
  FServiceMode := AServiceMode;
end;

destructor TServerHost.Destroy;
begin
  Stop;
  inherited;
end;

procedure TServerHost.Start;
var
  Database: TDbUnitOfWork;
  Scheme, Error: string;
begin
  if Assigned(FServer) then
    Exit;
  FSettings := TServerSettings.Load(FServiceMode);
  FLog := TFileServerLog.Create(FSettings.LogDirectory, not FServiceMode);
  try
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
      FreeAndNil(FServer);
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
      FLog.Info('API encerrada.');
  finally
    TMonitor.Exit(Self);
  end;
end;

end.
