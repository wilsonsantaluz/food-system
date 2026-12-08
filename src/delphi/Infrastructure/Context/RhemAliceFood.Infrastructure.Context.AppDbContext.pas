unit RhemAliceFood.Infrastructure.Context.AppDbContext;

// Contexto de persistência (equivalente ao DbContext do Entity Framework), com Trysil
// (BSD-3-Clause, ADR-0014) sobre o Firebird 5 Embedded do produto (ADR-0016). Um por requisição.
//
// - Linhas do Trysil e entidades do domínio pertencem ao contexto e são
//   liberadas com ele: repositórios e serviços nunca chamam Free em entidades.
// - A conexão é uma subclasse de TTFirebirdSQLConnection com a MESMA configuração de
//   TDbUnitOfWork: read committed com espera de lock (WAIT).
// - A TFDConnection nativa fica exposta para o SQL que não é CRUD (autorização, auditoria),
//   de modo que tudo roda na mesma transação.
// - A chave técnica do Trysil (Int32) é a coluna rowid, preenchida pelo gerador seq_<tabela>
//   (TSequence). O UUID da coluna "id" continua sendo a chave de negócio; o rowid não sai da
//   Infrastructure.
// - O esquema exige version >= 1 (ETag inicial "1"), mas o INSERT do Trysil grava o literal 0.
//   A sintaxe de INSERT é substituída para gravar 1; o UPDATE continua sendo
//   "WHERE rowid = :pk AND version = :version" com version = version + 1.

interface

uses
  System.SysUtils, System.Generics.Collections, FireDAC.Comp.Client,
  Trysil.Context, Trysil.Data.SqlSyntax, Trysil.Data.FireDAC.FirebirdSQL,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Infrastructure.Core.Database;

type
  TRhemFirebirdConnection = class(TTFirebirdSQLConnection)
  strict private
    FNative: TFDConnection;
  strict protected
    function CreateSyntaxClasses: TTSyntaxClasses; override;
    procedure DoConfigureConnection(const AConnection: TFDConnection); override;
  public
    property Native: TFDConnection read FNative;
  end;

  // Uma instância por requisição; nunca compartilhar entre threads.
  // Dona da conexão, do contexto Trysil e das entidades; repositórios só os emprestam.
  TAppDbContext = class(TInterfacedObject, IUnitOfWork)
  private
    FConnection: TRhemFirebirdConnection;
    FContext: TTContext;
    FEntities: TDictionary<TObject, TObject>; // linha do ORM -> entidade do domínio (dona)
    FRows: TDictionary<TObject, TObject>;     // entidade -> linha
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
    // A entidade passa a pertencer ao contexto e é liberada com ele.
    procedure Attach(const ARow, AEntity: TObject);
    function TryGetEntity(const ARow: TObject; out AEntity: TObject): Boolean;
    function RowOf(const AEntity: TObject): TObject;
    property Context: TTContext read FContext;
    property Connection: TFDConnection read GetNative;
  end;

// Instante UTC no formato ISO-8601 do esquema (AAAA-MM-DDTHH:MM:SS.sssZ).
function UtcTimestamp: string;

implementation

uses
  System.Classes, System.DateUtils,
  FireDAC.Stan.Option, FireDAC.ConsoleUI.Wait, FireDAC.Phys.FB, Trysil.Data.SqlSyntax.FirebirdSQL;

type
  TVersionOneInsertSyntax = class(TTInsertSyntax)
  strict protected
    function GetParameters: String; override;
  end;

  TRhemFirebirdSyntaxClasses = class(TTFirebirdSQLSyntaxClasses)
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

{ TRhemFirebirdSyntaxClasses }

function TRhemFirebirdSyntaxClasses.Insert: TTCommandSyntaxClass;
begin
  Result := TVersionOneInsertSyntax;
end;

{ TRhemFirebirdConnection }

function TRhemFirebirdConnection.CreateSyntaxClasses: TTSyntaxClasses;
begin
  Result := TRhemFirebirdSyntaxClasses.Create;
end;

procedure TRhemFirebirdConnection.DoConfigureConnection(const AConnection: TFDConnection);
begin
  inherited;
  FNative := AConnection;
  ConfigureTransactions(AConnection);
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
      FirebirdParams(AConfig, Params);
      if TTFirebirdSQLConnection.Driver.VendorLib = '' then
      begin
        TTFirebirdSQLConnection.Driver.VendorLib := FirebirdClientLibrary;
        (TTFirebirdSQLConnection.Driver.DriverLink as TFDPhysFBDriverLink).Embedded := True;
      end;
      TTFirebirdSQLConnection.RegisterConnection(Result, Params);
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
  FConnection := TRhemFirebirdConnection.Create(RegisterDatabase(AConfig));
  // Identity map ligado: o contexto é dono de todas as entidades (como o DbContext do EF).
  FContext := TTContext.Create(FConnection, True);
  FEntities := TObjectDictionary<TObject, TObject>.Create([doOwnsValues]);
  FRows := TDictionary<TObject, TObject>.Create;
end;

destructor TAppDbContext.Destroy;
begin
  try
    if Assigned(FConnection) and Assigned(FConnection.Native) and FConnection.Native.InTransaction then
      FConnection.Native.Rollback;
  finally
    FRows.Free;
    FEntities.Free;
    FContext.Free;
    FConnection.Free;
    inherited;
  end;
end;

procedure TAppDbContext.Attach(const ARow, AEntity: TObject);
begin
  FEntities.Add(ARow, AEntity);
  FRows.Add(AEntity, ARow);
end;

function TAppDbContext.TryGetEntity(const ARow: TObject; out AEntity: TObject): Boolean;
begin
  Result := FEntities.TryGetValue(ARow, AEntity);
end;

function TAppDbContext.RowOf(const AEntity: TObject): TObject;
begin
  Result := FRows[AEntity];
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
