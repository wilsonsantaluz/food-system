unit RhemAliceFood.OrganizationRepository.Tests;

// Repositórios de organização sobre o Trysil, contra o esquema real (migrações 001-006)
// num Firebird temporário: inserção, busca, atualização, versão, FK, CNPJ único,
// paginação e rollback.

interface

uses
  DUnitX.TestFramework, RhemAliceFood.Infrastructure.Core.Database,
  RhemAliceFood.Infrastructure.Context.AppDbContext,
  RhemAliceFood.Domain.Organization.EconomicGroupRepository,
  RhemAliceFood.Domain.Organization.CompanyRepository,
  RhemAliceFood.Domain.Organization.EstablishmentRepository;

type
  {$M+}
  [TestFixture]
  TOrganizationRepositoryTests = class
  private
    FDirectory: string;
    FConfig: TDatabaseConfig;
    FDb: TAppDbContext;
    FDbRef: IInterface;
    FGroups: IEconomicGroupRepository;
    FCompanies: ICompanyRepository;
    FEstablishments: IEstablishmentRepository;
    procedure OpenContext;
    procedure CloseContext;
    function AddGroup(const AName: string): string;
    function AddCompany(const AGroupId, AName: string): string;
  public
    [Setup] procedure Setup;
    [TearDown] procedure TearDown;
  published
    [Test] procedure AddPersistsWithVersionOneAndUtcTimestamps;
    [Test] procedure FindByIdReturnsNilWhenMissing;
    [Test] procedure UpdateIncrementsVersion;
    [Test] procedure ConcurrentWriterGetsVersionConflict;
    [Test] procedure InvalidParentIsRejected;
    [Test] procedure DuplicateCnpjIsRejectedAndNullCnpjAllowed;
    [Test] procedure ListFiltersPaginatesAndOrders;
    [Test] procedure RollbackDiscardsChanges;
  end;
  {$M-}

implementation

uses
  System.SysUtils, System.IOUtils,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.ValueObjects.EntityId,
  RhemAliceFood.Domain.Interfaces.Common,
  RhemAliceFood.Domain.Organization.EconomicGroup, RhemAliceFood.Domain.Organization.Company,
  RhemAliceFood.Domain.Organization.Establishment,
  RhemAliceFood.Infrastructure.Migrations.Runner, RhemAliceFood.Infrastructure.Migrations.Schema,
  RhemAliceFood.Infrastructure.Organization.EconomicGroupRepository,
  RhemAliceFood.Infrastructure.Organization.CompanyRepository,
  RhemAliceFood.Infrastructure.Organization.EstablishmentRepository;

procedure TOrganizationRepositoryTests.Setup;
var
  Database: TDbUnitOfWork;
begin
  FDirectory := TPath.Combine(TPath.GetTempPath, 'RhemAliceFood.OrgRepo.Tests.' + GUIDToString(TGUID.NewGuid));
  FConfig.DatabasePath := TPath.Combine(FDirectory, 'fixture.fdb');
  Database := TDbUnitOfWork.Create(FConfig);
  try
    TMigrationRunner.Apply(Database.Connection, TProductionMigrations.All);
  finally
    Database.Free;
  end;
  OpenContext;
end;

procedure TOrganizationRepositoryTests.TearDown;
begin
  CloseContext;
  // Diretório temporário exclusivo criado no Setup; nunca dados do usuário.
  TDirectory.Delete(FDirectory, True);
end;

procedure TOrganizationRepositoryTests.OpenContext;
begin
  FDb := TAppDbContext.Create(FConfig);
  FDbRef := FDb;
  FGroups := TEconomicGroupRepository.Create(FDb);
  FCompanies := TCompanyRepository.Create(FDb);
  FEstablishments := TEstablishmentRepository.Create(FDb);
end;

procedure TOrganizationRepositoryTests.CloseContext;
begin
  FGroups := nil;
  FCompanies := nil;
  FEstablishments := nil;
  FDbRef := nil; // libera conexão e entidades
  FDb := nil;
end;

function TOrganizationRepositoryTests.AddGroup(const AName: string): string;
var
  Group: TEconomicGroup;
begin
  Group := FGroups.New;
  Group.Define(AName);
  FGroups.Add(Group);
  Result := Group.Id;
end;

function TOrganizationRepositoryTests.AddCompany(const AGroupId, AName: string): string;
var
  Company: TCompany;
begin
  Company := FCompanies.New;
  Company.Define(AGroupId, AName);
  FCompanies.Add(Company);
  Result := Company.Id;
end;

procedure TOrganizationRepositoryTests.AddPersistsWithVersionOneAndUtcTimestamps;
var
  Id: string;
  Group: TEconomicGroup;
begin
  FDb.BeginTransaction;
  Id := AddGroup('Grupo A');
  FDb.Commit;
  CloseContext;
  OpenContext;
  FDb.BeginTransaction;
  Group := FGroups.FindById(Id);
  FDb.Commit;
  Assert.IsNotNull(Group);
  Assert.AreEqual('Grupo A', Group.Name);
  Assert.AreEqual(1, Integer(Group.Version));
  Assert.IsTrue(Group.Active);
  Assert.AreEqual(24, Length(Group.CreatedAt), 'formato yyyy-mm-ddThh:nn:ss.zzzZ');
  Assert.IsTrue(Group.CreatedAt.EndsWith('Z'));
end;

procedure TOrganizationRepositoryTests.FindByIdReturnsNilWhenMissing;
begin
  FDb.BeginTransaction;
  Assert.IsNull(FGroups.FindById(TEntityId.New));
  FDb.Rollback;
end;

procedure TOrganizationRepositoryTests.UpdateIncrementsVersion;
var
  Id: string;
  Company: TCompany;
begin
  FDb.BeginTransaction;
  Id := AddCompany(AddGroup('G'), 'Empresa');
  FDb.Commit;
  CloseContext;
  OpenContext;
  FDb.BeginTransaction;
  Company := FCompanies.FindById(Id);
  Company.Change('Empresa renomeada', False, 1);
  FCompanies.Update(Company);
  FDb.Commit;
  Assert.AreEqual(2, Integer(Company.Version));
  Assert.AreEqual(Integer(2), Integer(FDb.Connection.ExecSQLScalar('SELECT version FROM companies WHERE id=:id', [Id])));
  Assert.AreEqual('Empresa renomeada', string(FDb.Connection.ExecSQLScalar('SELECT name FROM companies WHERE id=:id', [Id])));
end;

procedure TOrganizationRepositoryTests.ConcurrentWriterGetsVersionConflict;
var
  Id: string;
  Company: TCompany;
begin
  FDb.BeginTransaction;
  Id := AddCompany(AddGroup('G'), 'Empresa');
  FDb.Commit;
  CloseContext;
  OpenContext;
  FDb.BeginTransaction;
  Company := FCompanies.FindById(Id);
  // Outro escritor altera a linha depois da leitura (mesma transação, outro caminho).
  FDb.Connection.ExecSQL('UPDATE companies SET version=version+1 WHERE id=:id', [Id]);
  Company.Change('Perdedor', True, 1);
  Assert.WillRaise(procedure begin FCompanies.Update(Company); end, EVersionConflict);
  FDb.Rollback;
end;

procedure TOrganizationRepositoryTests.InvalidParentIsRejected;
var
  Company: TCompany;
begin
  FDb.BeginTransaction;
  Company := FCompanies.New;
  Company.Define(TEntityId.New, 'Órfã');
  Assert.WillRaise(procedure begin FCompanies.Add(Company); end, EDomainValidation);
  FDb.Rollback;
end;

procedure TOrganizationRepositoryTests.DuplicateCnpjIsRejectedAndNullCnpjAllowed;
var
  CompanyId: string;
  First, Second, NoCnpj, OtherNoCnpj: TEstablishment;
begin
  FDb.BeginTransaction;
  CompanyId := AddCompany(AddGroup('G'), 'Empresa');
  NoCnpj := FEstablishments.New;
  NoCnpj.Define(CompanyId, 'Sem CNPJ 1', '');
  FEstablishments.Add(NoCnpj);
  OtherNoCnpj := FEstablishments.New;
  OtherNoCnpj.Define(CompanyId, 'Sem CNPJ 2', '');
  FEstablishments.Add(OtherNoCnpj);
  First := FEstablishments.New;
  First.Define(CompanyId, 'Primeira', '12.ABC.345/01DE-35');
  FEstablishments.Add(First);
  Second := FEstablishments.New;
  Second.Define(CompanyId, 'Segunda', '12ABC34501DE35');
  Assert.WillRaise(procedure begin FEstablishments.Add(Second); end, EDuplicateRecord);
  Assert.AreEqual(Integer(2), Integer(FDb.Connection.ExecSQLScalar('SELECT count(*) FROM establishments WHERE cnpj IS NULL')));
  FDb.Rollback;
end;

procedure TOrganizationRepositoryTests.ListFiltersPaginatesAndOrders;
var
  GroupId: string;
  I: Integer;
  Query: TListQuery;
  Page: TListResult<TCompany>;
begin
  FDb.BeginTransaction;
  GroupId := AddGroup('G');
  for I := 1 to 5 do
    AddCompany(GroupId, 'Loja ' + I.ToString);
  AddCompany(AddGroup('Outro'), 'Loja de outro grupo');
  Query := Default(TListQuery);
  Query.Page := 2;
  Query.PageSize := 2;
  Query.Active := 1;
  Query.Search := 'Loja';
  Query.ParentId := GroupId;
  Page := FCompanies.List(Query);
  FDb.Rollback;
  Assert.AreEqual(Int64(5), Page.Total);
  Assert.AreEqual(2, Length(Page.Items));
  Assert.IsTrue(Page.Items[0].Id < Page.Items[1].Id, 'ordenado por id');
end;

procedure TOrganizationRepositoryTests.RollbackDiscardsChanges;
begin
  FDb.BeginTransaction;
  AddGroup('Temporário');
  FDb.Rollback;
  Assert.AreEqual(Integer(0), Integer(FDb.Connection.ExecSQLScalar('SELECT count(*) FROM economic_groups')));
end;

initialization
  TDUnitX.RegisterTestFixture(TOrganizationRepositoryTests);
end.
