unit RhemAliceFood.Infrastructure.Migrations.SqliteImport;

// Importação única do banco SQLite anterior (rhemalice-food.sqlite3) para o Firebird
// (ADR-0016). Usada por "AdminTool import-sqlite". Regras:
// - o arquivo SQLite é aberto somente para leitura e nunca é alterado nem apagado;
// - o destino precisa estar vazio (sem usuários, grupos ou empresas): nada é sobrescrito;
// - todas as linhas de todas as tabelas de negócio, segurança e auditoria são copiadas
//   em uma única transação; falha = nada gravado;
// - o histórico de dados de exemplo é mantido com o checksum da migração Firebird atual.
// As imagens de produto ficam em <DataDir>\images e não precisam ser copiadas.

interface

uses
  RhemAliceFood.Infrastructure.Context.Database;

type
  TImportSummary = record
    Tables: Integer;
    Rows: Int64;
  end;

  TSqliteImporter = class
  public
    class function Import(const ASqlitePath: string; const ATarget: TDatabaseConfig): TImportSummary; static;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.Variants, System.IOUtils, Data.DB,
  FireDAC.Comp.Client, FireDAC.Stan.Param, FireDAC.Stan.Def, FireDAC.Stan.Async, FireDAC.DApt,
  FireDAC.Phys.SQLite, FireDAC.Phys.SQLiteDef, FireDAC.Phys.SQLiteWrapper.Stat,
  RhemAliceFood.Infrastructure.Migrations.Runner,
  RhemAliceFood.Infrastructure.Migrations.Schema,
  RhemAliceFood.Infrastructure.Migrations.SampleData;

const
  // Ordem respeita as chaves estrangeiras.
  Tables: array[0..22] of string = ('economic_groups', 'companies', 'establishments', 'users', 'roles',
    'permissions', 'role_permissions', 'role_bindings', 'bootstrap_state', 'login_attempts', 'sessions',
    'audit_events', 'categories', 'units', 'products', 'product_images', 'product_availability', 'menus',
    'menu_items', 'prices', 'rooms', 'dining_tables', 'identity_lock');

function Column(const AName: string): string;
begin
  if SameText(AName, 'position') then
    Result := '"POSITION"'
  else if SameText(AName, 'value') then
    Result := '"VALUE"'
  else
    Result := AName;
end;

function SourceHasTable(const ASource: TFDConnection; const ATable: string): Boolean;
begin
  Result := Integer(ASource.ExecSQLScalar('SELECT count(*) FROM sqlite_master WHERE type=''table'' AND name=:n',
    [ATable])) > 0;
end;

function CopyTable(const ASource, ATarget: TFDConnection; const ATable: string): Int64;
var
  Reader: TFDQuery;
  Writer: TFDQuery;
  Names, Values: string;
  I: Integer;
begin
  Result := 0;
  Reader := TFDQuery.Create(nil);
  Writer := TFDQuery.Create(nil);
  try
    Reader.Connection := ASource;
    Writer.Connection := ATarget;
    Reader.Open('SELECT * FROM ' + ATable);
    Names := '';
    Values := '';
    for I := 0 to Reader.FieldCount - 1 do
    begin
      if I > 0 then
      begin
        Names := Names + ',';
        Values := Values + ',';
      end;
      Names := Names + Column(Reader.Fields[I].FieldName);
      Values := Values + ':p' + IntToStr(I);
    end;
    if ATable = 'permissions' then
      // Os códigos já vêm das migrações; só os desconhecidos são acrescentados.
      Writer.SQL.Text := 'UPDATE OR INSERT INTO permissions(' + Names + ') VALUES (' + Values + ') MATCHING (code)'
    else if ATable = 'identity_lock' then
      Writer.SQL.Text := 'UPDATE identity_lock SET "VALUE" = :p1 WHERE id = :p0'
    else
      Writer.SQL.Text := 'INSERT INTO ' + ATable + '(' + Names + ') VALUES (' + Values + ')';
    // Tipos dos parâmetros vêm do Firebird (prepare); NULL nunca troca o tipo entre linhas.
    Writer.Prepare;
    while not Reader.Eof do
    begin
      for I := 0 to Reader.FieldCount - 1 do
        if Writer.FindParam('p' + IntToStr(I)) <> nil then
          if Reader.Fields[I].IsNull then
            Writer.ParamByName('p' + IntToStr(I)).Clear
          else if Reader.Fields[I].DataType in [ftSmallint, ftInteger, ftLargeint, ftWord, ftShortint, ftLongWord] then
            Writer.ParamByName('p' + IntToStr(I)).Value := Reader.Fields[I].AsLargeInt
          else
            Writer.ParamByName('p' + IntToStr(I)).Value := Reader.Fields[I].AsWideString;
      Writer.ExecSQL;
      Inc(Result);
      Reader.Next;
    end;
  finally
    Writer.Free;
    Reader.Free;
  end;
end;

class function TSqliteImporter.Import(const ASqlitePath: string; const ATarget: TDatabaseConfig): TImportSummary;
var
  Source: TFDConnection;
  Target: TDbUnitOfWork;
  Table: string;
  Sample: TMigration;
  MaxAudit: Int64;
begin
  if not TFile.Exists(ASqlitePath) then
    raise EFileNotFoundException.Create('sqlite_source_not_found');
  Result := Default(TImportSummary);
  Source := TFDConnection.Create(nil);
  Target := TDbUnitOfWork.Create(ATarget);
  try
    Source.LoginPrompt := False;
    Source.DriverName := 'SQLite';
    Source.Params.Values['Database'] := ASqlitePath;
    Source.Params.Values['OpenMode'] := 'ReadOnly';
    Source.Connected := True;

    TMigrationRunner.Apply(Target.Connection, TProductionMigrations.All);
    if (Integer(Target.Connection.ExecSQLScalar('SELECT count(*) FROM users')) <> 0) or
      (Integer(Target.Connection.ExecSQLScalar('SELECT count(*) FROM economic_groups')) <> 0) then
      raise EInvalidOpException.Create('target_not_empty');

    Target.BeginTransaction;
    for Table in Tables do
      if SourceHasTable(Source, Table) then
      begin
        Inc(Result.Rows, CopyTable(Source, Target.Connection, Table));
        Inc(Result.Tables);
      end;
    if SourceHasTable(Source, 'sample_migrations') and
      (Integer(Source.ExecSQLScalar('SELECT count(*) FROM sample_migrations')) > 0) then
    begin
      Target.Commit;
      // Cria o histórico de exemplo vazio e registra a versão já presente nos dados importados.
      Sample := TSampleMigrations.All[0];
      Target.Connection.ExecSQL('CREATE TABLE sample_migrations (version INTEGER NOT NULL PRIMARY KEY, ' +
        'name VARCHAR(120) NOT NULL, checksum VARCHAR(64) NOT NULL, applied_at VARCHAR(24) NOT NULL)');
      Target.BeginTransaction;
      Target.Connection.ExecSQL('INSERT INTO sample_migrations(version, name, checksum, applied_at) ' +
        'VALUES (:v, :n, :c, utc_now())', [Sample.Version, Sample.Name, Sample.Checksum]);
    end;
    Target.Commit;
    // Identidade da auditoria continua depois do maior id importado. No Firebird 4+,
    // RESTART WITH n faz o PRÓXIMO valor gerado ser n: usar MAX(id) + 1.
    MaxAudit := Target.Connection.ExecSQLScalar('SELECT COALESCE(MAX(id), 0) FROM audit_events');
    Target.Connection.ExecSQL('ALTER TABLE audit_events ALTER COLUMN id RESTART WITH ' + IntToStr(MaxAudit + 1));
  finally
    Target.Free;
    Source.Free;
  end;
end;

end.
