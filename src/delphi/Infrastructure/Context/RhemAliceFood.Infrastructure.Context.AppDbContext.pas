unit RhemAliceFood.Infrastructure.Context.AppDbContext;

// Contexto de persistência (equivalente ao DbContext do Entity Framework), com Trysil
// (BSD-3-Clause, ADR-0014) sobre o SQLite do produto. Um por requisição.
//
// - As entidades carregadas ou criadas pertencem ao contexto (identity map) e são
//   liberadas com ele: repositórios e serviços nunca chamam Free em entidades.
// - A conexão é uma subclasse de TTSQLiteConnection que aplica a MESMA configuração de
//   TSqliteUnitOfWork (ADR-0002/0006): BEGIN IMMEDIATE (xiSnapshot), LockWait, BusyTimeout 5 s,
//   sem shared cache, journal DELETE, synchronous FULL e foreign_keys ON.
// - A TFDConnection nativa fica exposta para o SQL que não é CRUD (autorização, auditoria),
//   de modo que tudo roda na mesma transação.
// - A chave técnica do Trysil (Int32) é o rowid implícito do SQLite. O UUID da coluna "id"
//   continua sendo a chave de negócio; o rowid não sai da Infrastructure.
// - O esquema exige version >= 1 (ETag inicial "1"), mas o INSERT do Trysil grava o literal 0.
//   A sintaxe de INSERT é substituída para gravar 1; o UPDATE continua sendo
//   "WHERE rowid = :pk AND version = :version" com version = version + 1.

interface

uses
  System.SysUtils, FireDAC.Comp.Client,
  Trysil.Context, Trysil.Data.SqlSyntax, Trysil.Data.FireDAC.SQLite,
  RhemAliceFood.Application.Interfaces.UnitOfWork, RhemAliceFood.Infrastructure.Context.Database;

type
  TRhemSQLiteConnection = class(TTSQLiteConnection)
  strict private
    FNative: TFDConnection;
  strict protected
    function CreateSyntaxClasses: TTSyntaxClasses; override;
    procedure DoConfigureConnection(const AConnection: TFDConnection); override;
  public
    procedure AfterConstruction; override;
    property Native: TFDConnection read FNative;
  end;

  // Uma instância por requisição; nunca compartilhar entre threads.
  // Dona da conexão, do contexto Trysil e das entidades; repositórios só os emprestam.
  TAppDbContext = class(TInterfacedObject, IUnitOfWork)
  private
    FConnection: TRhemSQLiteConnection;
    FContext: TTContext;
    function GetNative: TFDConnection;
  public
    // Registra a definição de conexão do banco (uma vez por caminho); seguro entre threads.
    class function RegisterDatabase(const AConfig: TDatabaseConfig): string; static;
    constructor Create(const AConfig: TDatabaseConfig);
    destructor Destroy; override;
    procedure BeginTransaction;
    procedure Commit;
    procedure Rollback;
    function IsActive: Boolean;
    property Context: TTContext read FContext;
    property Connection: TFDConnection read GetNative;
  end;

// Instante UTC no mesmo formato do DEFAULT do esquema: strftime('%Y-%m-%dT%H:%M:%fZ','now').
function UtcTimestamp: string;

implementation

uses
  System.Classes, System.DateUtils, System.Generics.Collections,
  FireDAC.Stan.Option, FireDAC.ConsoleUI.Wait, Trysil.Data.SqlSyntax.SQLite;

type
  TVersionOneInsertSyntax = class(TTInsertSyntax)
  strict protected
    function GetParameters: String; override;
  end;

  TRhemSQLiteSyntaxClasses = class(TTSQLiteSyntaxClasses)
  public
    function Insert: TTCommandSyntaxClass; override;
  end;

var
  RegisteredLock: TObject;
  Registered: TDictionary<string, string>;

function UtcTimestamp: string;
begin
  Result := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"."zzz"Z"', TTimeZone.Local.ToUniversalTime(Now));
end;

{ TVersionOneInsertSyntax }

function TVersionOneInsertSyntax.GetParameters: String;
var
  Items: TArray<string>;
  I: Integer;
begin
  // Cada item é ":parametro", exceto o literal da coluna de versão, que o Trysil grava como 0.
  Items := inherited GetParameters.Split([', ']);
  for I := 0 to High(Items) do
    if Items[I] = '0' then
      Items[I] := '1';
  Result := String.Join(', ', Items);
end;

{ TRhemSQLiteSyntaxClasses }

function TRhemSQLiteSyntaxClasses.Insert: TTCommandSyntaxClass;
begin
  Result := TVersionOneInsertSyntax;
end;

{ TRhemSQLiteConnection }

function TRhemSQLiteConnection.CreateSyntaxClasses: TTSyntaxClasses;
begin
  Result := TRhemSQLiteSyntaxClasses.Create;
end;

procedure TRhemSQLiteConnection.DoConfigureConnection(const AConnection: TFDConnection);
begin
  inherited;
  FNative := AConnection;
  // Mesmas opções de TSqliteUnitOfWork: reserva o escritor antes da leitura e respeita BusyTimeout.
  AConnection.UpdateOptions.LockWait := True;
  AConnection.TxOptions.Isolation := xiSnapshot;
end;

procedure TRhemSQLiteConnection.AfterConstruction;
begin
  inherited;
  FNative.ExecSQL('PRAGMA foreign_keys = ON');
end;

{ TAppDbContext }

class function TAppDbContext.RegisterDatabase(const AConfig: TDatabaseConfig): string;
var
  Params: TStringList;
begin
  TMonitor.Enter(RegisteredLock);
  try
    if Registered.TryGetValue(AConfig.DatabasePath, Result) then
      Exit;
    Result := 'RhemAliceFood.' + IntToStr(Registered.Count + 1);
    Params := TStringList.Create;
    try
      Params.Add('Database=' + AConfig.DatabasePath);
      Params.Add('LockingMode=Normal');
      Params.Add('BusyTimeout=5000');
      // Shared cache do FireDAC devolve SQLITE_LOCKED sob concorrência (ver TSqliteUnitOfWork).
      Params.Add('SharedCache=False');
      Params.Add('Synchronous=Full');
      Params.Add('JournalMode=Delete');
      TTSQLiteConnection.RegisterConnection(Result, Params);
    finally
      Params.Free;
    end;
    Registered.Add(AConfig.DatabasePath, Result);
  finally
    TMonitor.Exit(RegisteredLock);
  end;
end;

constructor TAppDbContext.Create(const AConfig: TDatabaseConfig);
begin
  inherited Create;
  FConnection := TRhemSQLiteConnection.Create(RegisterDatabase(AConfig));
  // Identity map ligado: o contexto é dono de todas as entidades (como o DbContext do EF).
  FContext := TTContext.Create(FConnection, True);
end;

destructor TAppDbContext.Destroy;
begin
  try
    if Assigned(FConnection) and Assigned(FConnection.Native) and FConnection.Native.InTransaction then
      FConnection.Native.Rollback;
  finally
    FContext.Free;
    FConnection.Free;
    inherited;
  end;
end;

function TAppDbContext.GetNative: TFDConnection;
begin
  Result := FConnection.Native;
end;

procedure TAppDbContext.BeginTransaction;
begin
  if Connection.InTransaction then
    raise EInvalidOpException.Create('Ja existe uma transacao ativa.');
  Connection.StartTransaction;
end;

procedure TAppDbContext.Commit;
begin
  if not Connection.InTransaction then
    raise EInvalidOpException.Create('Nao existe transacao ativa.');
  Connection.Commit;
end;

procedure TAppDbContext.Rollback;
begin
  if not Connection.InTransaction then
    raise EInvalidOpException.Create('Nao existe transacao ativa.');
  Connection.Rollback;
end;

function TAppDbContext.IsActive: Boolean;
begin
  Result := Connection.InTransaction;
end;

initialization
  RegisteredLock := TObject.Create;
  Registered := TDictionary<string, string>.Create;

finalization
  Registered.Free;
  RegisteredLock.Free;

end.
