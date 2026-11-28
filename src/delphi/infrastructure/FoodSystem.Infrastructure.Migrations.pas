unit FoodSystem.Infrastructure.Migrations;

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
    class procedure Apply(const AConnection: TFDConnection;
      const AMigrations: array of TMigration); static;
  end;

implementation

uses
  System.SysUtils,
  System.Hash,
  FireDAC.Stan.Param,
  Data.DB;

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
  const AMigrations: array of TMigration);
var
  Query: TFDQuery;
  I, AppliedCount, PreviousVersion: Integer;
  Statement: string;
begin
  if AConnection.InTransaction then
    raise EInvalidOpException.Create('Migracoes exigem uma conexao sem transacao ativa.');
  PreviousVersion := 0;
  for I := 0 to High(AMigrations) do
  begin
    if (AMigrations[I].Version <= PreviousVersion) or
      (Trim(AMigrations[I].Name) = '') or
      (Length(AMigrations[I].Statements) = 0) then
      raise EArgumentException.Create('Migracoes devem ter versoes positivas crescentes, nome e SQL.');
    PreviousVersion := AMigrations[I].Version;
  end;

  Query := TFDQuery.Create(nil);
  try
    Query.Connection := AConnection;
    AConnection.StartTransaction;
    try
      AConnection.ExecSQL('CREATE TABLE IF NOT EXISTS schema_migrations (' +
        'version INTEGER PRIMARY KEY, name TEXT NOT NULL, checksum TEXT NOT NULL, ' +
        'applied_at TEXT NOT NULL DEFAULT (strftime(''%Y-%m-%dT%H:%M:%fZ'', ''now'')))');
      Query.Open('SELECT version, name, checksum FROM schema_migrations ORDER BY version');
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
      for I := AppliedCount to High(AMigrations) do
      begin
        for Statement in AMigrations[I].Statements do
          AConnection.ExecSQL(Statement);
        Query.SQL.Text := 'INSERT INTO schema_migrations(version, name, checksum) ' +
          'VALUES (:version, :name, :checksum)';
        Query.ParamByName('version').AsInteger := AMigrations[I].Version;
        Query.ParamByName('name').AsString := AMigrations[I].Name;
        Query.ParamByName('checksum').AsString := AMigrations[I].Checksum;
        Query.ExecSQL;
      end;
      AConnection.Commit;
    except
      if AConnection.InTransaction then
        AConnection.Rollback;
      raise;
    end;
  finally
    Query.Free;
  end;
end;

end.
