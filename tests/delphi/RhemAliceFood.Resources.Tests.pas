unit RhemAliceFood.Resources.Tests;

interface

uses
  DUnitX.TestFramework, RhemAliceFood.Domain.Rules.Resources;

type
  {$M+}
  [TestFixture]
  TResourceTests = class
  private
    function Raw(const AName, AText: string): TRawValue; overload;
    function Raw(const AName: string; const ANumber: Int64; const AInteger: Boolean = True): TRawValue; overload;
    function Flag(const AName: string; const AValue: Boolean): TRawValue;
  published
    [Test] procedure ProductRequiresCategoryAndUnit;
    [Test] procedure UnknownFieldsAreRejected;
    [Test] procedure MoneyMustBeNonNegativeIntegerCents;
    [Test] procedure InstantsAreNormalizedToUtc;
    [Test] procedure PriceWindowMustEndAfterStart;
    [Test] procedure OptionalDefaultsAreApplied;
    [Test] procedure CodesRejectSpacesAndControls;
    [Test] procedure ReferencesMustBeCanonicalIds;
    [Test] procedure UpdateRequiresActiveFlag;
    [Test] procedure PngAndJpegAreInspectedByContent;
    [Test] procedure ImagesRejectMismatchOversizeAndGarbage;
    [Test] procedure MigrationUpgradeGrantsNewPermissionsAndEnforcesOverlap;
  end;
  {$M-}

implementation

uses
  System.SysUtils, System.IOUtils, RhemAliceFood.Domain.Rules.Images,
  RhemAliceFood.Infrastructure.Context.Database, RhemAliceFood.Infrastructure.Migrations.Runner,
  RhemAliceFood.Infrastructure.Migrations.Schema;

const
  CategoryId = '11111111-1111-4111-8111-111111111111';
  UnitId = '22222222-2222-4222-8222-222222222222';

function TResourceTests.Raw(const AName, AText: string): TRawValue;
begin
  Result := Default(TRawValue); Result.Name := AName; Result.IsString := True; Result.Text := AText;
end;

function TResourceTests.Raw(const AName: string; const ANumber: Int64; const AInteger: Boolean): TRawValue;
begin
  Result := Default(TRawValue); Result.Name := AName; Result.IsNumber := True;
  Result.Number := ANumber; Result.IsInteger := AInteger;
end;

function TResourceTests.Flag(const AName: string; const AValue: Boolean): TRawValue;
begin
  Result := Default(TRawValue); Result.Name := AName; Result.IsBoolean := True; Result.Flag := AValue;
end;

procedure TResourceTests.ProductRequiresCategoryAndUnit;
var Rule: TResourceRule; Active: Boolean; Values: TResourceValues;
begin
  Rule := TResourceCatalog.ByRoute('products');
  Values := TResourceValidator.Normalize(Rule, [Raw('code', ' SUCO-1 '), Raw('description', 'Suco'),
    Raw('category_id', CategoryId), Raw('unit_id', UnitId)], Active, False);
  Assert.AreEqual('SUCO-1', TResourceValidator.ValueOf(Values, 'code').Text);
  Assert.IsTrue(Active);
  Assert.WillRaise(procedure begin
    TResourceValidator.Normalize(Rule, [Raw('code', 'A'), Raw('description', 'B'), Raw('category_id', CategoryId)], Active, False);
  end, EResourceValidation);
end;

procedure TResourceTests.UnknownFieldsAreRejected;
var Active: Boolean;
begin
  Assert.WillRaise(procedure begin
    TResourceValidator.Normalize(TResourceCatalog.ByRoute('rooms'), [Raw('name', 'Salão'), Raw('status', 'occupied')], Active, False);
  end, EResourceValidation);
  Assert.WillRaise(procedure begin
    TResourceValidator.Normalize(TResourceCatalog.ByRoute('rooms'), [Raw('name', 'A'), Raw('name', 'B')], Active, False);
  end, EResourceValidation);
end;

procedure TResourceTests.MoneyMustBeNonNegativeIntegerCents;
var Rule: TResourceRule; Active: Boolean; Base: TArray<TRawValue>; Values: TResourceValues;
begin
  Rule := TResourceCatalog.ByRoute('prices');
  Base := [Raw('product_id', CategoryId), Raw('channel', 'salon'), Raw('valid_from', '2026-01-01T00:00:00Z')];
  Values := TResourceValidator.Normalize(Rule, Base + [Raw('amount_cents', 99999999999)], Active, False);
  Assert.AreEqual(Int64(99999999999), TResourceValidator.ValueOf(Values, 'amount_cents').Number);
  Assert.WillRaise(procedure begin TResourceValidator.Normalize(Rule, Base + [Raw('amount_cents', -1)], Active, False); end,
    EResourceValidation);
  Assert.WillRaise(procedure begin TResourceValidator.Normalize(Rule, Base + [Raw('amount_cents', 12, False)], Active, False); end,
    EResourceValidation);
  Assert.WillRaise(procedure begin TResourceValidator.Normalize(Rule, Base + [Raw('amount_cents', 100000000000)], Active, False); end,
    EResourceValidation);
end;

procedure TResourceTests.InstantsAreNormalizedToUtc;
begin
  Assert.AreEqual('2026-03-01T15:00:00Z', TResourceValidator.NormalizeInstant('2026-03-01T12:00:00-03:00'));
  Assert.AreEqual('2026-03-01T12:00:00Z', TResourceValidator.NormalizeInstant('2026-03-01T12:00:00Z'));
  Assert.WillRaise(procedure begin TResourceValidator.NormalizeInstant('01/03/2026'); end, EResourceValidation);
  Assert.WillRaise(procedure begin TResourceValidator.NormalizeInstant('2026-13-01T00:00:00Z'); end, EResourceValidation);
end;

procedure TResourceTests.PriceWindowMustEndAfterStart;
var Rule: TResourceRule; Active: Boolean;
begin
  Rule := TResourceCatalog.ByRoute('prices');
  Assert.WillRaise(procedure begin
    TResourceValidator.Normalize(Rule, [Raw('product_id', CategoryId), Raw('channel', 'salon'),
      Raw('valid_from', '2026-01-01T00:00:00Z'), Raw('valid_until', '2026-01-01T00:00:00Z'),
      Raw('amount_cents', 100)], Active, False);
  end, EResourceValidation);
  Assert.WillRaise(procedure begin
    TResourceValidator.Normalize(Rule, [Raw('product_id', CategoryId), Raw('channel', 'pickup'),
      Raw('valid_from', '2026-01-01T00:00:00Z'), Raw('amount_cents', 100)], Active, False);
  end, EResourceValidation);
end;

procedure TResourceTests.OptionalDefaultsAreApplied;
var Values: TResourceValues; Active: Boolean;
begin
  Values := TResourceValidator.Normalize(TResourceCatalog.ByRoute('menu-items'),
    [Raw('menu_id', CategoryId), Raw('product_id', UnitId)], Active, False);
  Assert.AreEqual(Int64(1), TResourceValidator.ValueOf(Values, 'available').Number);
  Assert.AreEqual(Int64(0), TResourceValidator.ValueOf(Values, 'position').Number);
  Values := TResourceValidator.Normalize(TResourceCatalog.ByRoute('tables'),
    [Raw('room_id', CategoryId), Raw('identification', 'M01')], Active, False);
  Assert.IsTrue(TResourceValidator.ValueOf(Values, 'capacity').IsNull);
end;

procedure TResourceTests.CodesRejectSpacesAndControls;
var Active: Boolean;
begin
  Assert.WillRaise(procedure begin
    TResourceValidator.Normalize(TResourceCatalog.ByRoute('units'), [Raw('code', 'K G'), Raw('description', 'Quilo')], Active, False);
  end, EResourceValidation);
  Assert.WillRaise(procedure begin
    TResourceValidator.Normalize(TResourceCatalog.ByRoute('categories'), [Raw('name', 'A'#10'B')], Active, False);
  end, EResourceValidation);
end;

procedure TResourceTests.ReferencesMustBeCanonicalIds;
var Active: Boolean;
begin
  Assert.IsTrue(IsCanonicalId(CategoryId));
  Assert.IsFalse(IsCanonicalId('00000000-0000-0000-0000-000000000000'));
  Assert.IsFalse(IsCanonicalId('../../etc/passwd-0000-0000-000000000000'));
  Assert.WillRaise(procedure begin
    TResourceValidator.Normalize(TResourceCatalog.ByRoute('tables'), [Raw('room_id', 'abc'), Raw('identification', 'M1')], Active, False);
  end, EResourceValidation);
end;

procedure TResourceTests.UpdateRequiresActiveFlag;
var Active: Boolean;
begin
  Assert.WillRaise(procedure begin
    TResourceValidator.Normalize(TResourceCatalog.ByRoute('rooms'), [Raw('name', 'Salão')], Active, True);
  end, EResourceValidation);
  TResourceValidator.Normalize(TResourceCatalog.ByRoute('rooms'), [Raw('name', 'Salão'), Flag('active', False)], Active, True);
  Assert.IsFalse(Active);
end;

function PngBytes: TBytes;
const Header: array[0..32] of Byte = ($89, $50, $4E, $47, $0D, $0A, $1A, $0A, 0, 0, 0, 13,
  Ord('I'), Ord('H'), Ord('D'), Ord('R'), 0, 0, 0, 2, 0, 0, 0, 3, 8, 2, 0, 0, 0, 0, 0, 0, 0);
var I: Integer;
begin
  SetLength(Result, Length(Header));
  for I := 0 to High(Header) do Result[I] := Header[I];
end;

procedure TResourceTests.PngAndJpegAreInspectedByContent;
const Jpeg: array[0..20] of Byte = ($FF, $D8, $FF, $E0, 0, 4, 0, 0, $FF, $C0, 0, 11, 8, 0, 7, 0, 5, 3, 1, 1, 0);
var Info: TImageInfo; Bytes: TBytes; I: Integer;
begin
  Info := InspectImage(PngBytes, 'image/png');
  Assert.AreEqual(2, Info.Width); Assert.AreEqual(3, Info.Height);
  SetLength(Bytes, Length(Jpeg));
  for I := 0 to High(Jpeg) do Bytes[I] := Jpeg[I];
  Info := InspectImage(Bytes, 'image/jpeg');
  Assert.AreEqual(5, Info.Width); Assert.AreEqual(7, Info.Height);
end;

procedure TResourceTests.ImagesRejectMismatchOversizeAndGarbage;
var Big: TBytes;
begin
  Assert.WillRaise(procedure begin InspectImage(PngBytes, 'image/jpeg'); end, EResourceValidation);
  Assert.WillRaise(procedure begin InspectImage(TEncoding.UTF8.GetBytes('<svg onload=x>'), 'image/png'); end, EResourceValidation);
  Big := PngBytes; SetLength(Big, MaxImageBytes + 1);
  Assert.WillRaise(procedure begin InspectImage(Big, 'image/png'); end, EResourceValidation);
  Big := PngBytes; Big[19] := 0; Big[18] := $20; // largura 8192
  Assert.WillRaise(procedure begin InspectImage(Big, 'image/png'); end, EResourceValidation);
end;

procedure TResourceTests.MigrationUpgradeGrantsNewPermissionsAndEnforcesOverlap;
var
  Directory: string; Config: TDatabaseConfig; Database: TSqliteUnitOfWork;
  All, Old: TArray<TMigration>; I: Integer;
const
  Admin = '33333333-3333-4333-8333-333333333333';
  Role = '00000000-0000-4000-8000-000000000001';
  Group = '44444444-4444-4444-8444-444444444444';
  Company = '55555555-5555-4555-8555-555555555555';
  Unit_ = '66666666-6666-4666-8666-666666666666';
  Est = '77777777-7777-4777-8777-777777777777';
  Product = '88888888-8888-4888-8888-888888888888';
begin
  Directory := TPath.Combine(TPath.GetTempPath, 'RhemAliceFood.Resources.Tests.' + GUIDToString(TGUID.NewGuid));
  Config.DatabasePath := TPath.Combine(Directory, 'fixture.sqlite3');
  Database := TSqliteUnitOfWork.Create(Config);
  try
    // Instalação existente na versão 004, já inicializada.
    All := TProductionMigrations.All;
    SetLength(Old, 4);
    for I := 0 to 3 do Old[I] := All[I];
    TMigrationRunner.Apply(Database.Connection, Old);
    Database.Connection.ExecSQL('INSERT INTO users(id,login,display_name,password_hash,active,version,created_at,updated_at) ' +
      'VALUES (:id,''fixture'',''Fixture'',''$argon2id$v=19$fixture'',1,1,0,0)', [Admin]);
    Database.Connection.ExecSQL('INSERT INTO roles(id,name,scope_kind) VALUES (:id,''Admin'',''installation'')', [Role]);
    Database.Connection.ExecSQL('INSERT INTO bootstrap_state(id,initial_administrator_id,installation_role_id,initialized_at) ' +
      'VALUES (1,:a,:r,0)', [Admin, Role]);
    TMigrationRunner.Apply(Database.Connection, All);
    Assert.AreEqual(1, Integer(Database.Connection.ExecSQLScalar(
      'SELECT count(*) FROM role_permissions WHERE role_id=:r AND permission_code=''prices.write''', [Role])));
    // Gatilho de sobreposição e FK composta por empresa no próprio banco.
    Database.Connection.ExecSQL('INSERT INTO economic_groups(id,name) VALUES (:g,''G'')', [Group]);
    Database.Connection.ExecSQL('INSERT INTO companies(id,name,economic_group_id) VALUES (:c,''C'',:g)', [Company, Group]);
    Database.Connection.ExecSQL('INSERT INTO establishments(id,name,company_id) VALUES (:e,''E'',:c)', [Est, Company]);
    Database.Connection.ExecSQL('INSERT INTO categories(id,company_id,name) VALUES (:id,:c,''Cat'')', [CategoryId, Company]);
    Database.Connection.ExecSQL('INSERT INTO units(id,company_id,code,description) VALUES (:id,:c,''UN'',''Un'')', [Unit_, Company]);
    Database.Connection.ExecSQL('INSERT INTO products(id,company_id,code,description,category_id,unit_id) ' +
      'VALUES (:id,:c,''P1'',''P'',:cat,:u)', [Product, Company, CategoryId, Unit_]);
    Database.Connection.ExecSQL('INSERT INTO prices(id,company_id,establishment_id,product_id,channel,valid_from,valid_until,amount_cents) ' +
      'VALUES (:id,:c,:e,:p,''salon'',''2026-01-01T00:00:00Z'',''2026-02-01T00:00:00Z'',100)',
      ['99999999-9999-4999-8999-999999999991', Company, Est, Product]);
    Assert.WillRaiseAny(procedure begin
      Database.Connection.ExecSQL('INSERT INTO prices(id,company_id,establishment_id,product_id,channel,valid_from,amount_cents) ' +
        'VALUES (:id,:c,:e,:p,''salon'',''2026-01-31T00:00:00Z'',200)',
        ['99999999-9999-4999-8999-999999999992', Company, Est, Product]);
    end);
    Database.Connection.ExecSQL('INSERT INTO prices(id,company_id,establishment_id,product_id,channel,valid_from,amount_cents) ' +
      'VALUES (:id,:c,:e,:p,''salon'',''2026-02-01T00:00:00Z'',200)',
      ['99999999-9999-4999-8999-999999999993', Company, Est, Product]);
    Assert.WillRaiseAny(procedure begin
      Database.Connection.ExecSQL('INSERT INTO products(id,company_id,code,description,category_id,unit_id) ' +
        'VALUES (:id,:c,''p1'',''Duplicado sem distinguir caixa'',:cat,:u)',
        ['99999999-9999-4999-8999-999999999994', Company, CategoryId, Unit_]);
    end);
  finally
    Database.Free;
    TDirectory.Delete(Directory, True);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TResourceTests);
end.
