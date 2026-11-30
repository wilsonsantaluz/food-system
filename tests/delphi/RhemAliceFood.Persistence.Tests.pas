unit RhemAliceFood.Persistence.Tests;

interface

uses
  DUnitX.TestFramework,
  RhemAliceFood.Infrastructure.Context.Database,
  RhemAliceFood.Infrastructure.Migrations.Runner;

type
  {$M+}
  [TestFixture]
  TPersistenceTests = class
  private
    FDirectory: string;
    FDatabase: TDbUnitOfWork;
    function FixtureMigration: TMigration;
    function Scalar(const ASql: string): Integer;
  public
    [Setup] procedure Setup;
    [TearDown] procedure TearDown;
  published
    [Test] procedure NewDatabaseAndRepeat;
    [Test] procedure UpgradePreservesData;
    [Test] procedure ChangedChecksumIsRejected;
    [Test] procedure FailedBatchRollsBackSchemaAndHistory;
    [Test] procedure UnknownHistoryIsRejected;
    [Test] procedure InvalidOrderIsRejected;
    [Test] procedure UncommittedWorkIsRolledBack;
    [Test] procedure CommitPersistsAcrossConnections;
    [Test] procedure ForeignKeysAreEnforced;
    [Test] procedure RelativePathsAreRejected;
  end;
  {$M-}

implementation

uses
  System.SysUtils,
  System.IOUtils;

procedure TPersistenceTests.Setup;
var
  Id: TGUID;
  Config: TDatabaseConfig;
begin
  CreateGUID(Id);
  FDirectory := TPath.Combine(TPath.GetTempPath, 'RhemAliceFood.Tests.' + GUIDToString(Id));
  Config.DatabasePath := TPath.Combine(FDirectory, 'fixture.fdb');
  FDatabase := TDbUnitOfWork.Create(Config);
end;

procedure TPersistenceTests.TearDown;
begin
  FreeAndNil(FDatabase);
  // Only the unique fixture directory created by Setup is removed.
  TDirectory.Delete(FDirectory, True);
end;

function TPersistenceTests.FixtureMigration: TMigration;
begin
  Result := TMigration.New(1, '001_test_fixture',
    ['CREATE TABLE fixture (id INTEGER NOT NULL PRIMARY KEY, content VARCHAR(100) NOT NULL)']);
end;

function TPersistenceTests.Scalar(const ASql: string): Integer;
begin
  Result := FDatabase.Connection.ExecSQLScalar(ASql);
end;

procedure TPersistenceTests.NewDatabaseAndRepeat;
begin
  TMigrationRunner.Apply(FDatabase.Connection, []);
  Assert.AreEqual(0, Scalar('SELECT count(*) FROM schema_migrations'));
  TMigrationRunner.Apply(FDatabase.Connection, [FixtureMigration]);
  TMigrationRunner.Apply(FDatabase.Connection, [FixtureMigration]);
  Assert.AreEqual(1, Scalar('SELECT count(*) FROM schema_migrations'));
end;

procedure TPersistenceTests.UpgradePreservesData;
begin
  TMigrationRunner.Apply(FDatabase.Connection, [FixtureMigration]);
  FDatabase.Connection.ExecSQL('INSERT INTO fixture(id, content) VALUES (:id, :content)', [1, 'preserved']);
  TMigrationRunner.Apply(FDatabase.Connection, [FixtureMigration,
    TMigration.New(2, '002_test_upgrade', ['ALTER TABLE fixture ADD detail VARCHAR(50)'])]);
  Assert.AreEqual(2, Scalar('SELECT count(*) FROM schema_migrations'));
  Assert.AreEqual(1, Scalar('SELECT count(*) FROM fixture WHERE content = ''preserved'''));
end;

procedure TPersistenceTests.ChangedChecksumIsRejected;
begin
  TMigrationRunner.Apply(FDatabase.Connection, [FixtureMigration]);
  Assert.WillRaise(procedure
    begin
      TMigrationRunner.Apply(FDatabase.Connection, [TMigration.New(1, '001_test_fixture',
        ['CREATE TABLE changed (id INTEGER)'])]);
    end, EInvalidOpException);
  Assert.AreEqual(1, Scalar('SELECT count(*) FROM schema_migrations'));
end;

procedure TPersistenceTests.FailedBatchRollsBackSchemaAndHistory;
begin
  TMigrationRunner.Apply(FDatabase.Connection, []);
  Assert.WillRaise(procedure
    begin
      TMigrationRunner.Apply(FDatabase.Connection, [FixtureMigration,
        TMigration.New(2, '002_failure', ['INSERT INTO missing_table VALUES (1)'])]);
    end);
  // Firebird: a DDL só é visível após o COMMIT, então cada migração concluída fica registrada;
  // a que falhou não entra no histórico e o erro chega ao chamador (ADR-0016).
  Assert.AreEqual(1, Scalar('SELECT count(*) FROM schema_migrations'));
  Assert.AreEqual(1, Scalar('SELECT count(*) FROM RDB$RELATIONS WHERE RDB$RELATION_NAME = ''FIXTURE'''));
  TMigrationRunner.Apply(FDatabase.Connection, [FixtureMigration]);
end;

procedure TPersistenceTests.UnknownHistoryIsRejected;
begin
  TMigrationRunner.Apply(FDatabase.Connection, [FixtureMigration]);
  Assert.WillRaise(procedure
    begin
      TMigrationRunner.Apply(FDatabase.Connection, []);
    end, EInvalidOpException);
end;

procedure TPersistenceTests.InvalidOrderIsRejected;
begin
  Assert.WillRaise(procedure
    begin
      TMigrationRunner.Apply(FDatabase.Connection, [FixtureMigration, FixtureMigration]);
    end, EArgumentException);
end;

procedure TPersistenceTests.UncommittedWorkIsRolledBack;
var
  Config: TDatabaseConfig;
begin
  TMigrationRunner.Apply(FDatabase.Connection, [FixtureMigration]);
  Config.DatabasePath := FDatabase.Connection.Params.Database;
  FDatabase.BeginTransaction;
  FDatabase.Connection.ExecSQL('INSERT INTO fixture VALUES (1, ''rollback'')');
  FreeAndNil(FDatabase);
  FDatabase := TDbUnitOfWork.Create(Config);
  Assert.AreEqual(0, Scalar('SELECT count(*) FROM fixture'));
end;

procedure TPersistenceTests.CommitPersistsAcrossConnections;
var
  Config: TDatabaseConfig;
begin
  TMigrationRunner.Apply(FDatabase.Connection, [FixtureMigration]);
  Config.DatabasePath := FDatabase.Connection.Params.Database;
  FDatabase.BeginTransaction;
  FDatabase.Connection.ExecSQL('INSERT INTO fixture VALUES (1, ''commit'')');
  FDatabase.Commit;
  FreeAndNil(FDatabase);
  FDatabase := TDbUnitOfWork.Create(Config);
  Assert.AreEqual(1, Scalar('SELECT count(*) FROM fixture'));
end;

procedure TPersistenceTests.ForeignKeysAreEnforced;
begin
  TMigrationRunner.Apply(FDatabase.Connection, [FixtureMigration,
    TMigration.New(2, '002_test_relation',
      ['CREATE TABLE fixture_child (parent_id INTEGER REFERENCES fixture(id))'])]);
  Assert.WillRaise(procedure
    begin
      FDatabase.Connection.ExecSQL('INSERT INTO fixture_child VALUES (99)');
    end);
end;

procedure TPersistenceTests.RelativePathsAreRejected;
var
  Config: TDatabaseConfig;
begin
  Config.DatabasePath := 'C:relative.fdb';
  Assert.WillRaise(procedure
    var Database: TDbUnitOfWork;
    begin
      Database := TDbUnitOfWork.Create(Config);
      Database.Free;
    end, EArgumentException);
  Config.DatabasePath := '\relative.sqlite3';
  Assert.WillRaise(procedure
    var Database: TDbUnitOfWork;
    begin
      Database := TDbUnitOfWork.Create(Config);
      Database.Free;
    end, EArgumentException);
end;

initialization
  TDUnitX.RegisterTestFixture(TPersistenceTests);

end.
