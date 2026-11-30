unit RhemAliceFood.Infrastructure.Migrations.Runner;

interface

uses
  FireDAC.Comp.Client;

type
  TMigration = record
    Version: Integer;
    Name: string;
    Statements: TArray<string>;
    function Checksum: string;
    class function New(const AVersion: Integer; const AName: string;
      const AStatements: array of string): TMigration; static;
  end;

  TMigrationRunner = class
  public
    // AHistory: 'schema_migrations' (produção) ou 'sample_migrations' (dados de exemplo,
    // histórico separado para nunca bloquear as próximas migrações de produção).
    class procedure Apply(const AConnection: TFDConnection;
      const AMigrations: array of TMigration; const AHistory: string = 'schema_migrations'); static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.DateUtils,
  System.Hash,
  FireDAC.Stan.Param,
  Data.DB,
  RhemAliceFood.Infrastructure.Context.Database;

class function TMigration.New(const AVersion: Integer; const AName: string;
  const AStatements: array of string): TMigration;
var
  I: Integer;
begin
  Result.Version := AVersion;
  Result.Name := AName;
  SetLength(Result.Statements, Length(AStatements));
  for I := 0 to High(AStatements) do
    Result.Statements[I] := AStatements[I];
end;

function TMigration.Checksum: string;
var
  Content, Statement: string;
begin
  Content := IntToStr(Version) + ':' + IntToStr(Length(Name)) + ':' + Name;
  for Statement in Statements do
    Content := Content + ':' + IntToStr(Length(Statement)) + ':' + Statement;
  Result := THashSHA2.GetHashString(Content);
end;

class procedure TMigrationRunner.Apply(const AConnection: TFDConnection;
  const AMigrations: array of TMigration; const AHistory: string);
var
  Query: TFDQuery;
  I, AppliedCount, PreviousVersion: Integer;
  Statement: string;
  Lock: TFileStream;
begin
  if AConnection.InTransaction then
    raise EInvalidOpException.Create('Migracoes exigem uma conexao sem transacao ativa.');
  if (AHistory <> 'schema_migrations') and (AHistory <> 'sample_migrations') then
    raise EArgumentException.Create('Tabela de historico de migracao invalida.');
  PreviousVersion := 0;
  for I := 0 to High(AMigrations) do
  begin
    if (AMigrations[I].Version <= PreviousVersion) or
      (Trim(AMigrations[I].Name) = '') or
      (Length(AMigrations[I].Statements) = 0) then
      raise EArgumentException.Create('Migracoes devem ter versoes positivas crescentes, nome e SQL.');
    PreviousVersion := AMigrations[I].Version;
  end;

  Lock := AcquireDatabaseLock(AConnection.Params.Values['Database']);
  Query := TFDQuery.Create(nil);
  try
    Query.Connection := AConnection;
    if Integer(AConnection.ExecSQLScalar('SELECT COUNT(*) FROM RDB$RELATIONS WHERE RDB$RELATION_NAME = :n',
      [UpperCase(AHistory)])) = 0 then
      AConnection.ExecSQL('CREATE TABLE ' + AHistory + ' (version INTEGER NOT NULL PRIMARY KEY, ' +
        'name VARCHAR(120) NOT NULL, checksum VARCHAR(64) NOT NULL, applied_at VARCHAR(24) NOT NULL)');
    Query.Open('SELECT version, name, checksum FROM ' + AHistory + ' ORDER BY version');
    AppliedCount := 0;
    while not Query.Eof do
    begin
      if AppliedCount >= Length(AMigrations) then
        raise EInvalidOpException.Create('Banco possui migracoes desconhecidas por esta versao.');
      if (Query.FieldByName('version').AsInteger <> AMigrations[AppliedCount].Version) or
        (Query.FieldByName('name').AsString <> AMigrations[AppliedCount].Name) or
        (Query.FieldByName('checksum').AsString <> AMigrations[AppliedCount].Checksum) then
        raise EInvalidOpException.Create('Historico ou checksum de migracao divergente.');
      Inc(AppliedCount);
      Query.Next;
    end;
    Query.Close;
    // No Firebird, objetos criados só podem ser usados depois do COMMIT da DDL: cada instrução
    // roda em autocommit e a migração só entra no histórico depois de todas. O lock acima
    // impede execução concorrente; uma falha interrompe a inicialização com o erro original.
    for I := AppliedCount to High(AMigrations) do
    begin
      for Statement in AMigrations[I].Statements do
        AConnection.ExecSQL(Statement);
      Query.SQL.Text := 'INSERT INTO ' + AHistory + '(version, name, checksum, applied_at) ' +
        'VALUES (:version, :name, :checksum, :applied_at)';
      Query.ParamByName('version').AsInteger := AMigrations[I].Version;
      Query.ParamByName('name').AsString := AMigrations[I].Name;
      Query.ParamByName('checksum').AsString := AMigrations[I].Checksum;
      Query.ParamByName('applied_at').AsString := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"."zzz"Z"',
        TTimeZone.Local.ToUniversalTime(Now));
      Query.ExecSQL;
    end;
  finally
    Query.Free;
    Lock.Free;
  end;
end;

end.
