unit RhemAliceFood.Organization.Tests;

interface

uses
  DUnitX.TestFramework, RhemAliceFood.Domain.Organization,
  RhemAliceFood.Infrastructure.Database;

type
  {$M+}
  [TestFixture]
  TOrganizationTests = class
  private
    FDirectory: string;
    FDatabase: TSqliteUnitOfWork;
    FGroup, FCompany: TOrganizationEntity;
  public
    [Setup] procedure Setup;
    [TearDown] procedure TearDown;
  published
    [Test] procedure CnpjSupportsOfficialAlphanumericVector;
    [Test] procedure CnpjPreservesNumericLeadingZeroes;
    [Test] procedure CnpjOptionalIsEmpty;
    [Test] procedure CnpjRejectsInvalidCheckDigits;
    [Test] procedure CnpjRejectsMalformedInput;
    [Test] procedure HierarchyRequiresParent;
    [Test] procedure CnpjBelongsOnlyToEstablishment;
    [Test] procedure NamesAreTrimmedAndValidated;
    [Test] procedure IdsAreCanonicalAndNeverEmpty;
    [Test] procedure ChangesRequireExpectedVersion;
    [Test] procedure MigrationIsRepeatable;
    [Test] procedure ForeignKeysRejectOrphansAndParentDeletion;
    [Test] procedure SchemaRejectsInvalidIdentifiers;
    [Test] procedure SchemaPreservesAlphanumericCnpj;
    [Test] procedure OptimisticUpdateRejectsStaleWriter;
    [Test] procedure FailureRollsBackWholeOrganizationOperation;
    [Test] procedure CnpjIsUniqueAcrossCompaniesAndInactiveRecords;
  end;
  {$M-}

implementation

uses
  System.SysUtils, System.IOUtils,
  RhemAliceFood.Infrastructure.Migrations, RhemAliceFood.Infrastructure.Schema;

procedure TOrganizationTests.Setup;
var Config: TDatabaseConfig;
begin
  FDirectory := TPath.Combine(TPath.GetTempPath, 'RhemAliceFood.Organization.Tests.' + GUIDToString(TGUID.NewGuid));
  Config.DatabasePath := TPath.Combine(FDirectory, 'fixture.sqlite3');
  FDatabase := TSqliteUnitOfWork.Create(Config);
  TMigrationRunner.Apply(FDatabase.Connection, TProductionMigrations.All);
  FGroup := TOrganizationEntity.New(okEconomicGroup, '', 'Fixture group', '');
  FCompany := TOrganizationEntity.New(okCompany, FGroup.Id, 'Fixture company', '');
  FDatabase.Connection.ExecSQL('INSERT INTO economic_groups(id,name) VALUES (:id,:name)', [FGroup.Id, FGroup.Name]);
  FDatabase.Connection.ExecSQL('INSERT INTO companies(id,economic_group_id,name) VALUES (:id,:parent,:name)',
    [FCompany.Id, FGroup.Id, FCompany.Name]);
end;

procedure TOrganizationTests.TearDown;
begin
  FDatabase.Free;
  // Unique temporary fixture created by Setup; never a user's data directory.
  TDirectory.Delete(FDirectory, True);
end;

procedure TOrganizationTests.CnpjSupportsOfficialAlphanumericVector;
begin
  Assert.AreEqual('12ABC34501DE35', TCnpj.Optional('12.ABC.345/01DE-35').Value);
  Assert.AreEqual('12ABC34501DE35', TCnpj.Optional(' 12abc34501de35 ').Value);
end;

procedure TOrganizationTests.CnpjPreservesNumericLeadingZeroes;
begin
  Assert.AreEqual('04252011000110', TCnpj.Optional('04.252.011/0001-10').Value);
end;

procedure TOrganizationTests.CnpjOptionalIsEmpty;
begin
  Assert.AreEqual('', TCnpj.Optional('  ').Value);
end;

procedure TOrganizationTests.CnpjRejectsInvalidCheckDigits;
begin
  Assert.WillRaise(procedure begin TCnpj.Optional('12ABC34501DE34'); end, EOrganizationValidation);
  Assert.WillRaise(procedure begin TCnpj.Optional('00000000000000'); end, EOrganizationValidation);
end;

procedure TOrganizationTests.CnpjRejectsMalformedInput;
begin
  Assert.WillRaise(procedure begin TCnpj.Optional('12#ABC34501DE35'); end, EOrganizationValidation);
  Assert.WillRaise(procedure begin TCnpj.Optional('12 ABC 345 01DE 35'); end, EOrganizationValidation);
  Assert.WillRaise(procedure begin TCnpj.Optional('12ABC34501DE3A'); end, EOrganizationValidation);
end;

procedure TOrganizationTests.HierarchyRequiresParent;
begin
  Assert.WillRaise(procedure begin TOrganizationEntity.New(okCompany, '', 'Company', ''); end, EOrganizationValidation);
  Assert.WillRaise(procedure begin TOrganizationEntity.New(okEstablishment, '', 'Unit', ''); end, EOrganizationValidation);
  Assert.WillRaise(procedure begin TOrganizationEntity.New(okEconomicGroup, FGroup.Id, 'Group', ''); end, EOrganizationValidation);
end;

procedure TOrganizationTests.CnpjBelongsOnlyToEstablishment;
begin
  Assert.WillRaise(procedure begin
    TOrganizationEntity.New(okCompany, FGroup.Id, 'Company', '12ABC34501DE35');
  end, EOrganizationValidation);
end;

procedure TOrganizationTests.NamesAreTrimmedAndValidated;
begin
  Assert.AreEqual('Trimmed', TOrganizationEntity.New(okEconomicGroup, '', ' Trimmed ', '').Name);
  Assert.WillRaise(procedure begin TOrganizationEntity.New(okEconomicGroup, '', ' ', ''); end, EOrganizationValidation);
  Assert.WillRaise(procedure begin TOrganizationEntity.New(okEconomicGroup, '', 'Line' + #10 + 'break', ''); end, EOrganizationValidation);
end;

procedure TOrganizationTests.IdsAreCanonicalAndNeverEmpty;
begin
  Assert.AreEqual(FGroup.Id, TOrganizationEntity.NormalizeId('{' + UpperCase(FGroup.Id) + '}'));
  Assert.WillRaise(procedure begin TOrganizationEntity.NormalizeId(GUIDToString(TGUID.Empty)); end, EOrganizationValidation);
  Assert.WillRaise(procedure begin TOrganizationEntity.NormalizeId('not-a-guid'); end, EOrganizationValidation);
end;

procedure TOrganizationTests.ChangesRequireExpectedVersion;
var Changed: TOrganizationEntity;
begin
  Changed := FCompany.Change('Changed', '', False, 1);
  Assert.AreEqual(2, Changed.Version);
  Assert.AreEqual(FGroup.Id, Changed.ParentId);
  Assert.IsFalse(Changed.Active);
  Assert.WillRaise(procedure begin Changed.Change('Stale', '', True, 1); end, EOrganizationConflict);
end;

procedure TOrganizationTests.MigrationIsRepeatable;
var Count: Integer;
begin
  TMigrationRunner.Apply(FDatabase.Connection, TProductionMigrations.All);
  Count := FDatabase.Connection.ExecSQLScalar('SELECT count(*) FROM schema_migrations');
  Assert.AreEqual(Length(TProductionMigrations.All), Count);
end;

procedure TOrganizationTests.ForeignKeysRejectOrphansAndParentDeletion;
begin
  Assert.WillRaise(procedure begin
    FDatabase.Connection.ExecSQL('INSERT INTO establishments(id,company_id,name) VALUES (:id,:parent,:name)',
      [TOrganizationEntity.NormalizeId(GUIDToString(TGUID.NewGuid)), FGroup.Id, 'Orphan']);
  end);
  Assert.WillRaise(procedure begin
    FDatabase.Connection.ExecSQL('DELETE FROM economic_groups WHERE id=:id', [FGroup.Id]);
  end);
end;

procedure TOrganizationTests.SchemaRejectsInvalidIdentifiers;
begin
  Assert.WillRaise(procedure begin
    FDatabase.Connection.ExecSQL('INSERT INTO economic_groups(id,name) VALUES (:id,:name)', ['invalid', 'Fixture']);
  end);
end;

procedure TOrganizationTests.SchemaPreservesAlphanumericCnpj;
var UnitEntity: TOrganizationEntity;
begin
  UnitEntity := TOrganizationEntity.New(okEstablishment, FCompany.Id, 'Fixture unit', '12.ABC.345/01DE-35');
  FDatabase.Connection.ExecSQL('INSERT INTO establishments(id,company_id,name,cnpj) VALUES (:id,:parent,:name,:cnpj)',
    [UnitEntity.Id, UnitEntity.ParentId, UnitEntity.Name, UnitEntity.Cnpj.Value]);
  Assert.AreEqual('12ABC34501DE35', string(FDatabase.Connection.ExecSQLScalar('SELECT cnpj FROM establishments')));
end;

procedure TOrganizationTests.OptimisticUpdateRejectsStaleWriter;
var Rows: Int64;
begin
  Rows := FDatabase.Connection.ExecSQL('UPDATE companies SET name=:name, version=version+1 WHERE id=:id AND version=:version',
    ['First writer', FCompany.Id, 1]);
  Assert.AreEqual(Int64(1), Rows);
  Rows := FDatabase.Connection.ExecSQL('UPDATE companies SET name=:name, version=version+1 WHERE id=:id AND version=:version',
    ['Stale writer', FCompany.Id, 1]);
  Assert.AreEqual(Int64(0), Rows);
  Assert.AreEqual('First writer', string(FDatabase.Connection.ExecSQLScalar('SELECT name FROM companies')));
end;

procedure TOrganizationTests.FailureRollsBackWholeOrganizationOperation;
begin
  FDatabase.BeginTransaction;
  try
    FDatabase.Connection.ExecSQL('UPDATE companies SET name=:name WHERE id=:id', ['Uncommitted', FCompany.Id]);
    Assert.WillRaise(procedure begin
      FDatabase.Connection.ExecSQL('INSERT INTO establishments(id,company_id,name) VALUES (:id,:parent,:name)',
        [FGroup.Id, 'missing', 'Orphan']);
    end);
  finally FDatabase.Rollback; end;
  Assert.AreEqual(FCompany.Name, string(FDatabase.Connection.ExecSQLScalar('SELECT name FROM companies')));
end;

procedure TOrganizationTests.CnpjIsUniqueAcrossCompaniesAndInactiveRecords;
var Company, First, Second: TOrganizationEntity;
begin
  Company := TOrganizationEntity.New(okCompany, FGroup.Id, 'Another fixture company', '');
  FDatabase.Connection.ExecSQL('INSERT INTO companies(id,economic_group_id,name) VALUES (:id,:parent,:name)',
    [Company.Id, Company.ParentId, Company.Name]);
  First := TOrganizationEntity.New(okEstablishment, FCompany.Id, 'First fixture', '12ABC34501DE35');
  Second := TOrganizationEntity.New(okEstablishment, Company.Id, 'Second fixture', '12ABC34501DE35');
  FDatabase.Connection.ExecSQL('INSERT INTO establishments(id,company_id,name,cnpj,active) VALUES (:id,:parent,:name,:cnpj,0)',
    [First.Id, First.ParentId, First.Name, First.Cnpj.Value]);
  Assert.WillRaise(procedure begin
    FDatabase.Connection.ExecSQL('INSERT INTO establishments(id,company_id,name,cnpj) VALUES (:id,:parent,:name,:cnpj)',
      [Second.Id, Second.ParentId, Second.Name, Second.Cnpj.Value]);
  end);
end;

initialization
  TDUnitX.RegisterTestFixture(TOrganizationTests);
end.
