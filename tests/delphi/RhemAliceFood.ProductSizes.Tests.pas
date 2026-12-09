unit RhemAliceFood.ProductSizes.Tests;

// Tamanhos de produto no banco (migração 050), em Firebird temporário: nome único por produto,
// preço por tamanho sem sobreposição, tamanho do produto certo e item de pedido com tamanho.

interface

uses
  DUnitX.TestFramework, RhemAliceFood.Infrastructure.Core.Database;

type
  {$M+}
  [TestFixture]
  TProductSizesPersistenceTests = class
  private
    FDirectory: string;
    FDatabase: TDbUnitOfWork;
    procedure InsertSize(const AId, AProduct, AName: string);
    procedure InsertPrice(const AId, AProduct, ASize, AFrom, AUntil: string; const ACents: Integer);
  public
    [Setup] procedure Setup;
    [TearDown] procedure TearDown;
  published
    [Test] procedure SizeNamesAreUniquePerProductIgnoringCase;
    [Test] procedure InactiveSizeFreesItsName;
    [Test] procedure SamePriceWindowForDifferentSizesIsAllowed;
    [Test] procedure OverlappingPriceForTheSameSizeIsRejected;
    [Test] procedure PriceWithoutSizeDoesNotConflictWithSizedPrice;
    [Test] procedure SizeMustBelongToThePricedProduct;
    [Test] procedure ProductCompositionIsStored;
  end;
  {$M-}

implementation

uses
  System.SysUtils, System.IOUtils, System.Variants, RhemAliceFood.Infrastructure.Migrations.Runner,
  RhemAliceFood.Infrastructure.Migrations.Schema;

const
  Admin = '33333333-3333-4333-8333-333333333333';
  Role = '00000000-0000-4000-8000-000000000001';
  Group = '44444444-4444-4444-8444-444444444444';
  Company = '55555555-5555-4555-8555-555555555555';
  Est = '77777777-7777-4777-8777-777777777777';
  CategoryId = '11111111-1111-4111-8111-111111111111';
  Unit_ = '66666666-6666-4666-8666-666666666666';
  Pizza = '88888888-8888-4888-8888-888888888881';
  Drink = '88888888-8888-4888-8888-888888888882';

function Id(const AIndex: Integer): string;
begin
  Result := Format('99999999-9999-4999-8999-%.12d', [AIndex]);
end;

procedure TProductSizesPersistenceTests.Setup;
var
  Config: TDatabaseConfig;
  All, Old: TArray<TMigration>;
  I: Integer;
begin
  FDirectory := TPath.Combine(TPath.GetTempPath, 'RhemAliceFood.Sizes.Tests.' + GUIDToString(TGUID.NewGuid));
  Config.DatabasePath := TPath.Combine(FDirectory, 'fixture.fdb');
  FDatabase := TDbUnitOfWork.Create(Config);
  All := TProductionMigrations.All;
  SetLength(Old, 4);
  for I := 0 to 3 do Old[I] := All[I];
  TMigrationRunner.Apply(FDatabase.Connection, Old);
  FDatabase.Connection.ExecSQL('INSERT INTO users(id,login,display_name,password_hash,active,version,created_at,updated_at) ' +
    'VALUES (:id,''fixture'',''Fixture'',''$argon2id$v=19$fixture'',1,1,0,0)', [Admin]);
  FDatabase.Connection.ExecSQL('INSERT INTO roles(id,name,scope_kind) VALUES (:id,''Admin'',''installation'')', [Role]);
  FDatabase.Connection.ExecSQL('INSERT INTO bootstrap_state(id,initial_administrator_id,installation_role_id,initialized_at) ' +
    'VALUES (1,:a,:r,0)', [Admin, Role]);
  TMigrationRunner.Apply(FDatabase.Connection, All);
  FDatabase.Connection.ExecSQL('INSERT INTO economic_groups(id,name) VALUES (:g,''G'')', [Group]);
  FDatabase.Connection.ExecSQL('INSERT INTO companies(id,name,economic_group_id) VALUES (:c,''C'',:g)', [Company, Group]);
  FDatabase.Connection.ExecSQL('INSERT INTO establishments(id,name,company_id) VALUES (:e,''E'',:c)', [Est, Company]);
  FDatabase.Connection.ExecSQL('INSERT INTO categories(id,company_id,name) VALUES (:id,:c,''Cat'')', [CategoryId, Company]);
  FDatabase.Connection.ExecSQL('INSERT INTO units(id,company_id,code,description) VALUES (:id,:c,''UN'',''Un'')', [Unit_, Company]);
  FDatabase.Connection.ExecSQL('INSERT INTO products(id,company_id,code,description,category_id,unit_id,composition) ' +
    'VALUES (:id,:c,''PZ'',''Pizza'',:cat,:u,''Molho e queijo'')', [Pizza, Company, CategoryId, Unit_]);
  FDatabase.Connection.ExecSQL('INSERT INTO products(id,company_id,code,description,category_id,unit_id) ' +
    'VALUES (:id,:c,''SC'',''Suco'',:cat,:u)', [Drink, Company, CategoryId, Unit_]);
end;

procedure TProductSizesPersistenceTests.TearDown;
begin
  FDatabase.Free;
  if TDirectory.Exists(FDirectory) then TDirectory.Delete(FDirectory, True);
end;

procedure TProductSizesPersistenceTests.InsertSize(const AId, AProduct, AName: string);
begin
  FDatabase.Connection.ExecSQL('INSERT INTO product_sizes(id,company_id,product_id,name) VALUES (:id,:c,:p,:n)',
    [AId, Company, AProduct, AName]);
end;

procedure TProductSizesPersistenceTests.InsertPrice(const AId, AProduct, ASize, AFrom, AUntil: string;
  const ACents: Integer);
begin
  FDatabase.Connection.ExecSQL('INSERT INTO prices(id,company_id,establishment_id,product_id,size_id,channel,valid_from,' +
    'valid_until,amount_cents) VALUES (:id,:c,:e,:p,NULLIF(:s,''''),''salon'',:f,NULLIF(:u,''''),:a)',
    [AId, Company, Est, AProduct, ASize, AFrom, AUntil, ACents]);
end;

procedure TProductSizesPersistenceTests.SizeNamesAreUniquePerProductIgnoringCase;
begin
  InsertSize(Id(1), Pizza, 'Grande');
  Assert.WillRaiseAny(procedure begin InsertSize(Id(2), Pizza, 'grande'); end);
  // Outro produto pode ter o mesmo nome de tamanho.
  InsertSize(Id(3), Drink, 'Grande');
end;

procedure TProductSizesPersistenceTests.InactiveSizeFreesItsName;
begin
  InsertSize(Id(1), Pizza, 'Grande');
  FDatabase.Connection.ExecSQL('UPDATE product_sizes SET active=0 WHERE id=:id', [Id(1)]);
  InsertSize(Id(2), Pizza, 'Grande');
end;

procedure TProductSizesPersistenceTests.SamePriceWindowForDifferentSizesIsAllowed;
begin
  InsertSize(Id(1), Pizza, 'Pequena');
  InsertSize(Id(2), Pizza, 'Grande');
  InsertPrice(Id(11), Pizza, Id(1), '2026-01-01T00:00:00Z', '', 3000);
  InsertPrice(Id(12), Pizza, Id(2), '2026-01-01T00:00:00Z', '', 5000);
end;

procedure TProductSizesPersistenceTests.OverlappingPriceForTheSameSizeIsRejected;
begin
  InsertSize(Id(1), Pizza, 'Grande');
  InsertPrice(Id(11), Pizza, Id(1), '2026-01-01T00:00:00Z', '2026-02-01T00:00:00Z', 5000);
  Assert.WillRaiseAny(procedure begin
    InsertPrice(Id(12), Pizza, Id(1), '2026-01-31T00:00:00Z', '', 5500);
  end);
  // Vigência seguinte, sem sobrepor, vale.
  InsertPrice(Id(13), Pizza, Id(1), '2026-02-01T00:00:00Z', '', 5500);
end;

procedure TProductSizesPersistenceTests.PriceWithoutSizeDoesNotConflictWithSizedPrice;
begin
  InsertSize(Id(1), Pizza, 'Grande');
  InsertPrice(Id(11), Pizza, '', '2026-01-01T00:00:00Z', '', 4000);
  InsertPrice(Id(12), Pizza, Id(1), '2026-01-01T00:00:00Z', '', 5000);
  // Dois preços únicos (sem tamanho) continuam em conflito, como antes.
  Assert.WillRaiseAny(procedure begin InsertPrice(Id(13), Pizza, '', '2026-01-15T00:00:00Z', '', 4100); end);
end;

procedure TProductSizesPersistenceTests.SizeMustBelongToThePricedProduct;
begin
  InsertSize(Id(1), Pizza, 'Grande');
  Assert.WillRaiseAny(procedure begin InsertPrice(Id(11), Drink, Id(1), '2026-01-01T00:00:00Z', '', 100); end);
end;

procedure TProductSizesPersistenceTests.ProductCompositionIsStored;
begin
  Assert.AreEqual('Molho e queijo', VarToStr(FDatabase.Connection.ExecSQLScalar(
    'SELECT composition FROM products WHERE id=:id', [Pizza])));
  Assert.IsTrue(VarIsNull(FDatabase.Connection.ExecSQLScalar('SELECT composition FROM products WHERE id=:id', [Drink])));
end;

initialization
  TDUnitX.RegisterTestFixture(TProductSizesPersistenceTests);

end.
