unit RhemAliceFood.Organization.Tests;

// Regras de domínio de organização (entidades e Value Objects) e garantias do esquema.

interface

uses
  DUnitX.TestFramework, RhemAliceFood.Infrastructure.Core.Database,
  RhemAliceFood.Domain.Organization.EconomicGroup, RhemAliceFood.Domain.Organization.Company;

type
  {$M+}
  [TestFixture]
  TOrganizationTests = class
  private
    FDirectory: string;
    FDatabase: TDbUnitOfWork;
    FGroup: TEconomicGroup;
    FCompany: TCompany;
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
  System.SysUtils, System.IOUtils, System.Rtti,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.ValueObjects.EntityId,
  RhemAliceFood.Domain.ValueObjects.Cnpj, RhemAliceFood.Domain.Organization.Establishment,
  RhemAliceFood.Infrastructure.Migrations.Runner, RhemAliceFood.Infrastructure.Migrations.Schema;

// Simula uma entidade carregada do banco com a versão informada (fora do ORM).
procedure ForceVersion(const AEntity: TObject; const AVersion: Integer);
var
  Context: TRttiContext;
begin
  Context.GetType(AEntity.ClassType).GetField('FVersion').SetValue(AEntity, AVersion);
end;

procedure TOrganizationTests.Setup;
var
  Config: TDatabaseConfig;
begin
  FDirectory := TPath.Combine(TPath.GetTempPath, 'RhemAliceFood.Organization.Tests.' + GUIDToString(TGUID.NewGuid));
  Config.DatabasePath := TPath.Combine(FDirectory, 'fixture.fdb');
  FDatabase := TDbUnitOfWork.Create(Config);
  TMigrationRunner.Apply(FDatabase.Connection, TProductionMigrations.All);
  FGroup := TEconomicGroup.Create;
  FGroup.Define('Fixture group');
  FCompany := TCompany.Create;
  FCompany.Define(FGroup.Id, 'Fixture company');
  FDatabase.Connection.ExecSQL('INSERT INTO economic_groups(id,name) VALUES (:id,:name)', [FGroup.Id, FGroup.Name]);
  FDatabase.Connection.ExecSQL('INSERT INTO companies(id,economic_group_id,name) VALUES (:id,:parent,:name)',
    [FCompany.Id, FGroup.Id, FCompany.Name]);
end;

procedure TOrganizationTests.TearDown;
begin
  FCompany.Free;
  FGroup.Free;
  FDatabase.Free;
  // Diretório temporário exclusivo criado no Setup; nunca dados do usuário.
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
  Assert.WillRaise(procedure
    var Company: TCompany;
    begin
      Company := TCompany.Create;
      try Company.Define('', 'Company'); finally Company.Free; end;
    end, EOrganizationValidation);
  Assert.WillRaise(procedure
    var Establishment: TEstablishment;
    begin
      Establishment := TEstablishment.Create;
      try Establishment.Define('', 'Unit', ''); finally Establishment.Free; end;
    end, EOrganizationValidation);
end;

procedure TOrganizationTests.CnpjBelongsOnlyToEstablishment;
var
  Establishment: TEstablishment;
begin
  // Grupo e empresa não têm campo de CNPJ (garantido pelo tipo); a filial valida o valor.
  Establishment := TEstablishment.Create;
  try
    Establishment.Define(FCompany.Id, 'Unit', '12.ABC.345/01DE-35');
    Assert.AreEqual('12ABC34501DE35', Establishment.Cnpj);
    Assert.WillRaise(procedure begin Establishment.Define(FCompany.Id, 'Unit', '12ABC34501DE34'); end,
      EOrganizationValidation);
  finally
    Establishment.Free;
  end;
end;

procedure TOrganizationTests.NamesAreTrimmedAndValidated;
var
  Group: TEconomicGroup;
begin
  Group := TEconomicGroup.Create;
  try
    Group.Define(' Trimmed ');
    Assert.AreEqual('Trimmed', Group.Name);
    Assert.WillRaise(procedure begin Group.Define(' '); end, EOrganizationValidation);
    Assert.WillRaise(procedure begin Group.Define('Line' + #10 + 'break'); end, EOrganizationValidation);
  finally
    Group.Free;
  end;
end;

procedure TOrganizationTests.IdsAreCanonicalAndNeverEmpty;
begin
  Assert.AreEqual(FGroup.Id, TEntityId.Normalize('{' + UpperCase(FGroup.Id) + '}'));
  Assert.WillRaise(procedure begin TEntityId.Normalize(GUIDToString(TGUID.Empty)); end, EOrganizationValidation);
  Assert.WillRaise(procedure begin TEntityId.Normalize('not-a-guid'); end, EOrganizationValidation);
end;

procedure TOrganizationTests.ChangesRequireExpectedVersion;
begin
  ForceVersion(FCompany, 1);
  FCompany.Change('Changed', False, 1);
  Assert.AreEqual('Changed', FCompany.Name);
  Assert.AreEqual(FGroup.Id, FCompany.EconomicGroupId);
  Assert.IsFalse(FCompany.Active);
  ForceVersion(FCompany, 2);
  Assert.WillRaise(procedure begin FCompany.Change('Stale', True, 1); end, EOrganizationConflict);
  ForceVersion(FCompany, High(Integer));
  Assert.WillRaise(procedure begin FCompany.Change('Limit', True, High(Integer)); end, EOrganizationConflict);
end;

procedure TOrganizationTests.MigrationIsRepeatable;
var
  Count: Integer;
begin
  TMigrationRunner.Apply(FDatabase.Connection, TProductionMigrations.All);
  Count := FDatabase.Connection.ExecSQLScalar('SELECT count(*) FROM schema_migrations');
  Assert.AreEqual(Length(TProductionMigrations.All), Count);
end;

procedure TOrganizationTests.ForeignKeysRejectOrphansAndParentDeletion;
begin
  Assert.WillRaise(procedure begin
    FDatabase.Connection.ExecSQL('INSERT INTO establishments(id,company_id,name) VALUES (:id,:parent,:name)',
      [TEntityId.New, FGroup.Id, 'Orphan']);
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
var
  Establishment: TEstablishment;
begin
  Establishment := TEstablishment.Create;
  try
    Establishment.Define(FCompany.Id, 'Fixture unit', '12.ABC.345/01DE-35');
    FDatabase.Connection.ExecSQL('INSERT INTO establishments(id,company_id,name,cnpj) VALUES (:id,:parent,:name,:cnpj)',
      [Establishment.Id, Establishment.CompanyId, Establishment.Name, Establishment.Cnpj]);
  finally
    Establishment.Free;
  end;
  Assert.AreEqual('12ABC34501DE35', string(FDatabase.Connection.ExecSQLScalar('SELECT cnpj FROM establishments')));
end;

procedure TOrganizationTests.OptimisticUpdateRejectsStaleWriter;
var
  Rows: Int64;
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
  finally
    FDatabase.Rollback;
  end;
  Assert.AreEqual(FCompany.Name, string(FDatabase.Connection.ExecSQLScalar('SELECT name FROM companies')));
end;

procedure TOrganizationTests.CnpjIsUniqueAcrossCompaniesAndInactiveRecords;
var
  Company: TCompany;
  First, Second: TEstablishment;
begin
  Company := TCompany.Create;
  First := TEstablishment.Create;
  Second := TEstablishment.Create;
  try
    Company.Define(FGroup.Id, 'Another fixture company');
    FDatabase.Connection.ExecSQL('INSERT INTO companies(id,economic_group_id,name) VALUES (:id,:parent,:name)',
      [Company.Id, Company.EconomicGroupId, Company.Name]);
    First.Define(FCompany.Id, 'First fixture', '12ABC34501DE35');
    Second.Define(Company.Id, 'Second fixture', '12ABC34501DE35');
    FDatabase.Connection.ExecSQL('INSERT INTO establishments(id,company_id,name,cnpj,active) VALUES (:id,:parent,:name,:cnpj,0)',
      [First.Id, First.CompanyId, First.Name, First.Cnpj]);
    Assert.WillRaise(procedure begin
      FDatabase.Connection.ExecSQL('INSERT INTO establishments(id,company_id,name,cnpj) VALUES (:id,:parent,:name,:cnpj)',
        [Second.Id, Second.CompanyId, Second.Name, Second.Cnpj]);
    end);
  finally
    Second.Free;
    First.Free;
    Company.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TOrganizationTests);
end.
