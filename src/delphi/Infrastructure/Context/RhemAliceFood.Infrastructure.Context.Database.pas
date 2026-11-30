unit RhemAliceFood.Infrastructure.Context.Database;

// Conexão com o banco do produto: Firebird 5 Embedded (ADR-0016). O engine roda dentro do
// processo (fbclient.dll + plugins\engine13.dll em <exe>\firebird); não há serviço, porta
// nem senha de servidor. ServerMode=SuperClassic (firebird.conf do projeto) permite que o
// servidor e o AdminTool abram o mesmo arquivo simultaneamente.
//
// Transações: READ COMMITTED (read consistency do Firebird 4+) com espera de lock (WAIT).
// Escritas concorrentes na mesma linha esperam a outra transação terminar, em vez de falhar.

interface

uses
  System.SysUtils, System.Classes, FireDAC.Comp.Client,
  RhemAliceFood.Application.Interfaces.UnitOfWork;

type
  TDatabaseConfig = record
    DatabasePath: string;
    class function FromEnvironment: TDatabaseConfig; static;
    // Diretório de dados explícito (configuração do servidor/serviço do Windows).
    class function ForDataDirectory(const ADirectory: string): TDatabaseConfig; static;
  end;

  // Uma instância por operação da aplicação; nunca compartilhar entre threads.
  TDbUnitOfWork = class(TInterfacedObject, IUnitOfWork)
  private
    FConnection: TFDConnection;
  public
    constructor Create(const AConfig: TDatabaseConfig);
    destructor Destroy; override;
    procedure BeginTransaction;
    procedure Commit;
    procedure Rollback;
    function IsActive: Boolean;
    // Repositórios da Infrastructure recebem esta conexão; a UI nunca.
    property Connection: TFDConnection read FConnection;
  end;

// fbclient.dll do Firebird Embedded: RHEMALICE_FOOD_FIREBIRD_DIR ou <exe>\firebird.
function FirebirdClientLibrary: string;
// Parâmetros FireDAC comuns (TDbUnitOfWork e TAppDbContext).
procedure FirebirdParams(const AConfig: TDatabaseConfig; const AParams: TStrings);
// Opções de transação/lock comuns.
procedure ConfigureTransactions(const AConnection: TFDConnection);
// Violação de unicidade (constraint UNIQUE/PK ou índice único, inclusive COMPUTED BY).
function IsDuplicateKey(const E: Exception): Boolean;
// Lock entre processos para criar/migrar o banco (<banco>.migrate.lock). O chamador libera.
function AcquireDatabaseLock(const ADatabasePath: string): TFileStream;

implementation

uses
  System.IOUtils,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Stan.Option,
  FireDAC.Stan.Intf,
  FireDAC.Stan.Error,
  FireDAC.DApt,
  FireDAC.Phys.FB,
  FireDAC.Phys.FBDef,
  FireDAC.ConsoleUI.Wait;

var
  DriverLink: TFDPhysFBDriverLink;

function IsAbsoluteDatabasePath(const APath: string): Boolean;
var
  Drive: string;
begin
  Drive := ExtractFileDrive(APath);
  Result := TPath.IsPathRooted(APath) and (Drive <> '') and
    (Length(APath) > Length(Drive)) and CharInSet(APath[Length(Drive) + 1], ['\', '/']);
end;

function FirebirdClientLibrary: string;
var
  Directory: string;
begin
  Directory := GetEnvironmentVariable('RHEMALICE_FOOD_FIREBIRD_DIR');
  if Directory = '' then
    Directory := TPath.Combine(ExtractFilePath(ParamStr(0)), 'firebird');
  Result := TPath.Combine(Directory, 'fbclient.dll');
  if not TFile.Exists(Result) then
    raise EFileNotFoundException.CreateFmt('Firebird Embedded ausente: %s (execute scripts\prepare-firebird.ps1 ' +
      'e o build).', [Result]);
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
  Result := ForDataDirectory(DataDirectory);
end;

class function TDatabaseConfig.ForDataDirectory(const ADirectory: string): TDatabaseConfig;
begin
  if not IsAbsoluteDatabasePath(ADirectory) then
    raise EArgumentException.Create('RHEMALICE_FOOD_DATA_DIR deve ser um caminho absoluto.');
  Result.DatabasePath := TPath.Combine(TPath.GetFullPath(ADirectory), 'rhemalice-food.fdb');
end;

procedure FirebirdParams(const AConfig: TDatabaseConfig; const AParams: TStrings);
begin
  AParams.Values['Database'] := AConfig.DatabasePath;
  AParams.Values['Protocol'] := 'Local';
  AParams.Values['User_Name'] := 'SYSDBA';
  AParams.Values['CharacterSet'] := 'UTF8';
  AParams.Values['SQLDialect'] := '3';
  AParams.Values['PageSize'] := '16384';
  // Cria o arquivo no primeiro uso (banco novo); depois apenas abre.
  AParams.Values['OpenMode'] := 'OpenOrCreate';
end;

procedure ConfigureTransactions(const AConnection: TFDConnection);
begin
  AConnection.UpdateOptions.LockWait := True;
  AConnection.TxOptions.Isolation := xiReadCommitted;
  AConnection.ResourceOptions.SilentMode := True;
end;

function IsDuplicateKey(const E: Exception): Boolean;
const
  isc_no_dup = 335544349;
  isc_unique_key_violation = 335544665;
begin
  Result := (E is EFDDBEngineException) and ((EFDDBEngineException(E).Kind = ekUKViolated) or
    (EFDDBEngineException(E).ErrorCode = isc_no_dup) or (EFDDBEngineException(E).ErrorCode = isc_unique_key_violation));
end;

function AcquireDatabaseLock(const ADatabasePath: string): TFileStream;
var
  Started: UInt64;
begin
  Started := TThread.GetTickCount64;
  while True do
    try
      Exit(TFileStream.Create(ADatabasePath + '.migrate.lock', fmCreate or fmShareExclusive));
    except
      on EFCreateError do
      begin
        if TThread.GetTickCount64 - Started > 60000 then
          raise EInvalidOpException.Create('Tempo esgotado aguardando outra criacao/migracao do banco.');
        Sleep(50);
      end;
    end;
end;

procedure EnsureDriver;
begin
  TMonitor.Enter(DriverLink);
  try
    if DriverLink.VendorLib = '' then
    begin
      DriverLink.VendorLib := FirebirdClientLibrary;
      DriverLink.Embedded := True;
    end;
  finally
    TMonitor.Exit(DriverLink);
  end;
end;

constructor TDbUnitOfWork.Create(const AConfig: TDatabaseConfig);
var
  Lock: TFileStream;
begin
  inherited Create;
  if not IsAbsoluteDatabasePath(AConfig.DatabasePath) then
    raise EArgumentException.Create('O caminho do banco deve ser absoluto.');
  try
    TDirectory.CreateDirectory(ExtractFileDir(AConfig.DatabasePath));
  except
    on E: EInOutError do
      // CreateDirectory pode perder uma corrida de criação. Aceita só a pós-condição verificada.
      if not TDirectory.Exists(ExtractFileDir(AConfig.DatabasePath)) then raise;
  end;
  EnsureDriver;
  FConnection := TFDConnection.Create(nil);
  FConnection.LoginPrompt := False;
  FConnection.DriverName := 'FB';
  FirebirdParams(AConfig, FConnection.Params);
  ConfigureTransactions(FConnection);
  if TFile.Exists(AConfig.DatabasePath) then
    FConnection.Connected := True
  else
  begin
    // Criação do arquivo serializada entre processos (OpenOrCreate não é atômico).
    Lock := AcquireDatabaseLock(AConfig.DatabasePath);
    try
      FConnection.Connected := True;
    finally
      Lock.Free;
    end;
  end;
end;

destructor TDbUnitOfWork.Destroy;
begin
  try
    if Assigned(FConnection) and FConnection.InTransaction then
      FConnection.Rollback;
  finally
    FConnection.Free;
    inherited;
  end;
end;

procedure TDbUnitOfWork.BeginTransaction;
begin
  if FConnection.InTransaction then
    raise EInvalidOpException.Create('Ja existe uma transacao ativa.');
  FConnection.StartTransaction;
end;

procedure TDbUnitOfWork.Commit;
begin
  if not FConnection.InTransaction then
    raise EInvalidOpException.Create('Nao existe transacao ativa.');
  FConnection.Commit;
end;

procedure TDbUnitOfWork.Rollback;
begin
  if not FConnection.InTransaction then
    raise EInvalidOpException.Create('Nao existe transacao ativa.');
  FConnection.Rollback;
end;

function TDbUnitOfWork.IsActive: Boolean;
begin
  Result := FConnection.InTransaction;
end;

initialization
  DriverLink := TFDPhysFBDriverLink.Create(nil);

finalization
  DriverLink.Free;

end.
