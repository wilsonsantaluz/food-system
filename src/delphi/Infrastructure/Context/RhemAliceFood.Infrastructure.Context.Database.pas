unit RhemAliceFood.Infrastructure.Context.Database;

interface

uses
  FireDAC.Comp.Client,
  RhemAliceFood.Application.Interfaces.UnitOfWork;

type
  TDatabaseConfig = record
    DatabasePath: string;
    class function FromEnvironment: TDatabaseConfig; static;
  end;

  // One instance per application operation; never share across request threads.
  TSqliteUnitOfWork = class(TInterfacedObject, IUnitOfWork)
  private
    FConnection: TFDConnection;
  public
    constructor Create(const AConfig: TDatabaseConfig);
    destructor Destroy; override;
    procedure BeginTransaction;
    procedure Commit;
    procedure Rollback;
    function IsActive: Boolean;
    // Infrastructure repositories receive this connection, not UI code.
    property Connection: TFDConnection read FConnection;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Stan.Option,
  FireDAC.DApt,
  FireDAC.Phys.SQLite,
  FireDAC.Phys.SQLiteDef,
  FireDAC.Phys.SQLiteWrapper.Stat;

function IsAbsoluteDatabasePath(const APath: string): Boolean;
var
  Drive: string;
begin
  Drive := ExtractFileDrive(APath);
  Result := TPath.IsPathRooted(APath) and (Drive <> '') and
    (Length(APath) > Length(Drive)) and CharInSet(APath[Length(Drive) + 1], ['\', '/']);
end;

class function TDatabaseConfig.FromEnvironment: TDatabaseConfig;
var
  DataDirectory: string;
begin
  DataDirectory := GetEnvironmentVariable('RHEMALICE_FOOD_DATA_DIR');
  if DataDirectory = '' then
  begin
    DataDirectory := GetEnvironmentVariable('LOCALAPPDATA');
    if DataDirectory = '' then
      raise EInvalidOpException.Create('LOCALAPPDATA indisponivel; configure RHEMALICE_FOOD_DATA_DIR.');
    DataDirectory := TPath.Combine(DataDirectory, 'RhemAliceFood');
  end;
  if not IsAbsoluteDatabasePath(DataDirectory) then
    raise EArgumentException.Create('RHEMALICE_FOOD_DATA_DIR deve ser um caminho absoluto.');
  Result.DatabasePath := TPath.Combine(TPath.GetFullPath(DataDirectory), 'rhemalice-food.sqlite3');
end;

constructor TSqliteUnitOfWork.Create(const AConfig: TDatabaseConfig);
begin
  inherited Create;
  if not IsAbsoluteDatabasePath(AConfig.DatabasePath) then
    raise EArgumentException.Create('O caminho do banco deve ser absoluto.');
  try
    TDirectory.CreateDirectory(ExtractFileDir(AConfig.DatabasePath));
  except
    on E: EInOutError do
      // ForceDirectories can lose a creation race. Accept only a verified
      // directory postcondition; all other IO failures remain errors.
      if not TDirectory.Exists(ExtractFileDir(AConfig.DatabasePath)) then raise;
  end;
  FConnection := TFDConnection.Create(nil);
  FConnection.LoginPrompt := False;
  FConnection.Params.DriverID := 'SQLite';
  FConnection.Params.Database := AConfig.DatabasePath;
  FConnection.Params.Values['LockingMode'] := 'Normal';
  FConnection.Params.Values['BusyTimeout'] := '5000';
  // FireDAC enables SQLite shared cache by default. In shared-cache mode concurrent
  // connections of the same process get SQLITE_LOCKED_SHAREDCACHE (262) immediately,
  // bypassing BusyTimeout. Each request has its own connection, so disable it.
  FConnection.Params.Values['SharedCache'] := 'False';
  FConnection.Params.Values['Synchronous'] := 'Full';
  FConnection.Params.Values['JournalMode'] := 'Delete';
  FConnection.UpdateOptions.LockWait := True;
  // SQLite BEGIN IMMEDIATE reserves the writer before reading mutable state.
  // This prevents deferred-read/write-upgrade deadlocks in migration/bootstrap races.
  FConnection.TxOptions.Isolation := xiSnapshot;
  FConnection.Connected := True;
  FConnection.ExecSQL('PRAGMA foreign_keys = ON');
end;

destructor TSqliteUnitOfWork.Destroy;
begin
  try
    if Assigned(FConnection) and FConnection.InTransaction then
      FConnection.Rollback;
  finally
    FConnection.Free;
    inherited;
  end;
end;

procedure TSqliteUnitOfWork.BeginTransaction;
begin
  if FConnection.InTransaction then
    raise EInvalidOpException.Create('Ja existe uma transacao ativa.');
  FConnection.StartTransaction;
end;

procedure TSqliteUnitOfWork.Commit;
begin
  if not FConnection.InTransaction then
    raise EInvalidOpException.Create('Nao existe transacao ativa.');
  FConnection.Commit;
end;

procedure TSqliteUnitOfWork.Rollback;
begin
  if not FConnection.InTransaction then
    raise EInvalidOpException.Create('Nao existe transacao ativa.');
  FConnection.Rollback;
end;

function TSqliteUnitOfWork.IsActive: Boolean;
begin
  Result := FConnection.InTransaction;
end;

end.
