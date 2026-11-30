unit RhemAliceFood.Infrastructure.Migrations.Schema;

// Esquema de produção no Firebird 5 (ADR-0016). Baseline equivalente às migrações 001-006
// publicadas para o SQLite: mesmas tabelas, colunas, chaves compostas, unicidades
// (inclusive parciais e sem distinção de maiúsculas), CHECKs, gatilho de vigência de preços e
// valores monetários em centavos (BIGINT). Diferenças técnicas do dialeto:
// - "position" e "value" são palavras reservadas: aparecem entre aspas maiúsculas;
// - created_at/updated_at são preenchidos por gatilho (utc_now) quando omitidos;
// - as tabelas mapeadas pelo Trysil têm a coluna técnica rowid (gerador seq_<tabela>);
// - ON DELETE RESTRICT do SQLite = NO ACTION (padrão) no Firebird;
// - em SIMILAR TO o hífen é especial: aparece como [-].
// Migrações publicadas são imutáveis: mudanças futuras entram como novas versões.

interface

uses
  RhemAliceFood.Infrastructure.Migrations.Runner;

type
  TProductionMigrations = class
  public
    class function All: TArray<TMigration>; static;
  end;

implementation

uses
  System.SysUtils;

const
  Uuid = '''[0-9a-f]{8}[-][0-9a-f]{4}[-][0-9a-f]{4}[-][0-9a-f]{4}[-][0-9a-f]{12}''';
  IdColumn = 'id VARCHAR(36) NOT NULL PRIMARY KEY CHECK (id SIMILAR TO ' + Uuid +
    ' AND id <> ''00000000-0000-0000-0000-000000000000'')';
  Stamps = 'created_at VARCHAR(24) NOT NULL, updated_at VARCHAR(24) NOT NULL';
  Common = 'active SMALLINT DEFAULT 1 NOT NULL CHECK (active IN (0,1)), ' +
    'version INTEGER DEFAULT 1 NOT NULL CHECK (version BETWEEN 1 AND 2147483647), ' + Stamps;
  OrgFields = 'rowid INTEGER NOT NULL UNIQUE, ' +
    'name VARCHAR(160) NOT NULL CHECK (CHAR_LENGTH(TRIM(name)) BETWEEN 1 AND 160), ' + Common;
  Instant = '''[0-9]{4}[-][0-1][0-9][-][0-3][0-9]T[0-2][0-9]:[0-5][0-9]:[0-5][0-9]Z''';
  PriceOverlap = 'SELECT 1 FROM prices p WHERE p.active = 1 AND p.establishment_id = NEW.establishment_id ' +
    'AND p.product_id = NEW.product_id AND p.channel = NEW.channel AND p.id <> NEW.id ' +
    'AND p.valid_from < COALESCE(NEW.valid_until, ''9999-12-31T23:59:59Z'') ' +
    'AND NEW.valid_from < COALESCE(p.valid_until, ''9999-12-31T23:59:59Z'')';

// Preenche created_at/updated_at (e rowid, nas tabelas do Trysil) quando o INSERT os omite.
function StampTrigger(const ATable: string; const AUpdated: Boolean = True; const ASequence: Boolean = False): string;
begin
  Result := Format('CREATE TRIGGER %0:s_stamp FOR %0:s ACTIVE BEFORE INSERT AS BEGIN ' +
    'IF (NEW.created_at IS NULL) THEN NEW.created_at = utc_now(); ', [ATable]);
  if AUpdated then
    Result := Result + 'IF (NEW.updated_at IS NULL) THEN NEW.updated_at = NEW.created_at; ';
  if ASequence then
    Result := Result + Format('IF (NEW.rowid IS NULL) THEN NEW.rowid = NEXT VALUE FOR seq_%s; ', [ATable]);
  Result := Result + 'END';
end;

function Permissions(const ACodes: array of string; const AScopes: array of string): TArray<string>;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to High(ACodes) do
    Result := Result + [Format('INSERT INTO permissions(code, scope_kind) VALUES (''%s'', ''%s'')',
      [ACodes[I], AScopes[I]])];
end;

function GrantToInstallationRole(const ACodes: array of string): string;
var
  Codes: string;
  Code: string;
begin
  Codes := '';
  for Code in ACodes do
  begin
    if Codes <> '' then
      Codes := Codes + ',';
    Codes := Codes + QuotedStr(Code);
  end;
  Result := 'INSERT INTO role_permissions(role_id, permission_code) SELECT b.installation_role_id, p.code ' +
    'FROM bootstrap_state b CROSS JOIN permissions p WHERE p.code IN (' + Codes + ')';
end;

class function TProductionMigrations.All: TArray<TMigration>;
const
  OrgCodes: array[0..5] of string = ('groups.read', 'groups.write', 'companies.read', 'companies.write',
    'establishments.read', 'establishments.write');
  OrgScopes: array[0..5] of string = ('installation', 'installation', 'installation', 'installation',
    'installation', 'installation');
  ModuleCodes: array[0..13] of string = ('users.read', 'users.write', 'roles.read', 'roles.write',
    'catalog.read', 'catalog.write', 'availability.read', 'availability.write', 'menus.read', 'menus.write',
    'prices.read', 'prices.write', 'floor.read', 'floor.write');
  ModuleScopes: array[0..13] of string = ('installation', 'installation', 'installation', 'installation',
    'establishment', 'company', 'establishment', 'establishment', 'establishment', 'establishment',
    'establishment', 'establishment', 'establishment', 'establishment');
begin
  Result := [TMigration.New(1, '001_organization', [
    // Instante UTC ISO-8601 com milissegundos, igual ao formato publicado pela API.
    'CREATE FUNCTION utc_now RETURNS VARCHAR(24) AS BEGIN RETURN REPLACE(SUBSTRING(CAST(CAST(' +
      'CURRENT_TIMESTAMP AT TIME ZONE ''UTC'' AS TIMESTAMP) AS VARCHAR(30)) FROM 1 FOR 23), '' '', ''T'') || ''Z''; END',
    'CREATE SEQUENCE seq_economic_groups',
    'CREATE SEQUENCE seq_companies',
    'CREATE SEQUENCE seq_establishments',
    'CREATE TABLE economic_groups (' + IdColumn + ', ' + OrgFields + ')',
    StampTrigger('economic_groups', True, True),
    'CREATE TABLE companies (' + IdColumn + ', ' + OrgFields + ', ' +
      'economic_group_id VARCHAR(36) NOT NULL REFERENCES economic_groups(id), ' +
      'CONSTRAINT uq_companies_group UNIQUE (id, economic_group_id))',
    StampTrigger('companies', True, True),
    'CREATE INDEX ix_companies_group ON companies(economic_group_id, id)',
    'CREATE TABLE establishments (' + IdColumn + ', ' + OrgFields + ', ' +
      'company_id VARCHAR(36) NOT NULL REFERENCES companies(id), ' +
      'cnpj VARCHAR(14) CHECK (cnpj IS NULL OR cnpj SIMILAR TO ''[A-Z0-9]{12}[0-9]{2}''), ' +
      'CONSTRAINT uq_establishments_company UNIQUE (id, company_id))',
    StampTrigger('establishments', True, True),
    'CREATE INDEX ix_establishments_company ON establishments(company_id, id)'
  ]), TMigration.New(2, '002_identity_sessions', [
    'CREATE TABLE identity_lock (id INTEGER NOT NULL PRIMARY KEY CHECK (id = 1), "VALUE" INTEGER NOT NULL)',
    'INSERT INTO identity_lock(id, "VALUE") VALUES (1, 0)',
    'CREATE TABLE users (' + IdColumn + ', login VARCHAR(80) NOT NULL UNIQUE ' +
      'CHECK (login SIMILAR TO ''[-a-z0-9._]{3,80}''), ' +
      'display_name VARCHAR(160) NOT NULL CHECK (CHAR_LENGTH(TRIM(display_name)) BETWEEN 1 AND 160), ' +
      'password_hash VARCHAR(255) NOT NULL CHECK (password_hash LIKE ''$argon2id$v=19$%''), ' +
      'active SMALLINT NOT NULL CHECK (active IN (0,1)), version INTEGER NOT NULL CHECK (version >= 1), ' +
      'created_at BIGINT NOT NULL, updated_at BIGINT NOT NULL)',
    'CREATE TABLE roles (' + IdColumn + ', name VARCHAR(160) NOT NULL, ' +
      'scope_kind VARCHAR(20) NOT NULL CHECK (scope_kind IN (''installation'',''company'',''establishment'')), ' +
      'company_id VARCHAR(36) REFERENCES companies(id), active SMALLINT DEFAULT 1 NOT NULL CHECK (active IN (0,1)), ' +
      'version INTEGER DEFAULT 1 NOT NULL CHECK (version >= 1), ' +
      'CONSTRAINT uq_roles_scope UNIQUE (id, scope_kind), CONSTRAINT uq_roles_scope_company UNIQUE (id, scope_kind, company_id), ' +
      'CHECK ((scope_kind = ''installation'' AND company_id IS NULL) OR (scope_kind <> ''installation'' AND company_id IS NOT NULL)))',
    'CREATE TABLE permissions (code VARCHAR(80) NOT NULL PRIMARY KEY, scope_kind VARCHAR(20) NOT NULL ' +
      'CHECK (scope_kind IN (''installation'',''company'',''establishment'')))',
    'CREATE TABLE role_permissions (role_id VARCHAR(36) NOT NULL REFERENCES roles(id), ' +
      'permission_code VARCHAR(80) NOT NULL REFERENCES permissions(code), PRIMARY KEY (role_id, permission_code))',
    'CREATE TABLE role_bindings (' + IdColumn + ', user_id VARCHAR(36) NOT NULL REFERENCES users(id), ' +
      'role_id VARCHAR(36) NOT NULL, scope_kind VARCHAR(20) NOT NULL, company_id VARCHAR(36) REFERENCES companies(id), ' +
      'establishment_id VARCHAR(36), FOREIGN KEY (role_id, scope_kind) REFERENCES roles(id, scope_kind), ' +
      'FOREIGN KEY (role_id, scope_kind, company_id) REFERENCES roles(id, scope_kind, company_id), ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id), ' +
      'CHECK ((scope_kind = ''installation'' AND company_id IS NULL AND establishment_id IS NULL) OR ' +
      '(scope_kind = ''company'' AND company_id IS NOT NULL AND establishment_id IS NULL) OR ' +
      '(scope_kind = ''establishment'' AND company_id IS NOT NULL AND establishment_id IS NOT NULL)))',
    'CREATE UNIQUE INDEX ux_role_binding_installation ON role_bindings(user_id, role_id) WHERE scope_kind = ''installation''',
    'CREATE UNIQUE INDEX ux_role_binding_company ON role_bindings(user_id, role_id, company_id) WHERE scope_kind = ''company''',
    'CREATE UNIQUE INDEX ux_role_binding_establishment ON role_bindings(user_id, role_id, establishment_id) ' +
      'WHERE scope_kind = ''establishment''',
    'CREATE TABLE bootstrap_state (id INTEGER NOT NULL PRIMARY KEY CHECK (id = 1), ' +
      'initial_administrator_id VARCHAR(36) NOT NULL REFERENCES users(id), ' +
      'installation_role_id VARCHAR(36) NOT NULL REFERENCES roles(id), initialized_at BIGINT NOT NULL)',
    'CREATE TABLE login_attempts (identity_key VARCHAR(200) NOT NULL, origin VARCHAR(64) NOT NULL, ' +
      'window_start BIGINT NOT NULL, failures INTEGER NOT NULL CHECK (failures >= 0), blocked_until BIGINT NOT NULL, ' +
      'PRIMARY KEY (identity_key, origin))',
    'CREATE TABLE sessions (token_hash VARCHAR(64) NOT NULL PRIMARY KEY CHECK (token_hash SIMILAR TO ''[0-9a-f]{64}''), ' +
      'user_id VARCHAR(36) NOT NULL REFERENCES users(id), issued_at BIGINT NOT NULL, expires_at BIGINT NOT NULL, ' +
      'last_used_at BIGINT NOT NULL, revoked_at BIGINT, CHECK (expires_at > issued_at))',
    'CREATE INDEX ix_sessions_user ON sessions(user_id)',
    'CREATE TABLE audit_events (id BIGINT GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY, ' +
      'actor_id VARCHAR(36) REFERENCES users(id), company_id VARCHAR(36) REFERENCES companies(id), ' +
      'establishment_id VARCHAR(36), action VARCHAR(120) NOT NULL, ' +
      'outcome VARCHAR(10) NOT NULL CHECK (outcome IN (''success'',''denied'',''limited'')), ' +
      'request_id VARCHAR(64) NOT NULL, origin VARCHAR(64) NOT NULL, occurred_at BIGINT NOT NULL, ' +
      'resource_id VARCHAR(400), FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id))'
  ]), TMigration.New(3, '003_unique_establishment_cnpj', [
    // Firebird aceita vários NULL em índice único: equivale ao índice parcial do SQLite.
    'CREATE UNIQUE INDEX ux_establishments_cnpj ON establishments(cnpj)'
  ]), TMigration.New(4, '004_organization_permissions',
    Permissions(OrgCodes, OrgScopes) + [GrantToInstallationRole(OrgCodes)]
  ), TMigration.New(5, '005_access_and_module_permissions',
    Permissions(ModuleCodes, ModuleScopes) + [GrantToInstallationRole(ModuleCodes),
    'CREATE INDEX ix_role_bindings_user ON role_bindings(user_id)',
    'CREATE UNIQUE INDEX ux_roles_name ON roles COMPUTED BY (COALESCE(company_id, '''') || ''|'' || LOWER(name))']
  ), TMigration.New(6, '006_catalog_menus_prices_floor', [
    'CREATE TABLE categories (' + IdColumn + ', company_id VARCHAR(36) NOT NULL REFERENCES companies(id), ' +
      'name VARCHAR(80) NOT NULL CHECK (CHAR_LENGTH(TRIM(name)) BETWEEN 1 AND 80), ' +
      '"POSITION" INTEGER DEFAULT 0 NOT NULL CHECK ("POSITION" BETWEEN 0 AND 9999), ' + Common + ', ' +
      'CONSTRAINT uq_categories_company UNIQUE (id, company_id))',
    StampTrigger('categories'),
    'CREATE INDEX ix_categories_company ON categories(company_id, "POSITION", name)',
    'CREATE TABLE units (' + IdColumn + ', company_id VARCHAR(36) NOT NULL REFERENCES companies(id), ' +
      'code VARCHAR(10) NOT NULL CHECK (CHAR_LENGTH(TRIM(code)) BETWEEN 1 AND 10), ' +
      'description VARCHAR(60) NOT NULL CHECK (CHAR_LENGTH(TRIM(description)) BETWEEN 1 AND 60), ' + Common + ', ' +
      'CONSTRAINT uq_units_company UNIQUE (id, company_id))',
    StampTrigger('units'),
    'CREATE UNIQUE INDEX ux_units_code ON units COMPUTED BY (company_id || ''|'' || LOWER(code))',
    'CREATE TABLE products (' + IdColumn + ', company_id VARCHAR(36) NOT NULL REFERENCES companies(id), ' +
      'code VARCHAR(30) NOT NULL CHECK (CHAR_LENGTH(TRIM(code)) BETWEEN 1 AND 30), ' +
      'description VARCHAR(160) NOT NULL CHECK (CHAR_LENGTH(TRIM(description)) BETWEEN 1 AND 160), ' +
      'category_id VARCHAR(36) NOT NULL, unit_id VARCHAR(36) NOT NULL, ' + Common + ', ' +
      'FOREIGN KEY (category_id, company_id) REFERENCES categories(id, company_id), ' +
      'FOREIGN KEY (unit_id, company_id) REFERENCES units(id, company_id), ' +
      'CONSTRAINT uq_products_company UNIQUE (id, company_id))',
    StampTrigger('products'),
    'CREATE UNIQUE INDEX ux_products_code ON products COMPUTED BY (company_id || ''|'' || LOWER(code))',
    'CREATE INDEX ix_products_category ON products(category_id)',
    'CREATE TABLE product_images (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, product_id VARCHAR(36) NOT NULL, ' +
      'media_type VARCHAR(20) NOT NULL CHECK (media_type IN (''image/png'',''image/jpeg'')), ' +
      'byte_size INTEGER NOT NULL CHECK (byte_size BETWEEN 1 AND 524288), ' +
      'width INTEGER NOT NULL CHECK (width BETWEEN 1 AND 4096), height INTEGER NOT NULL CHECK (height BETWEEN 1 AND 4096), ' +
      'sha256 VARCHAR(64) NOT NULL CHECK (CHAR_LENGTH(sha256) = 64), "POSITION" INTEGER DEFAULT 0 NOT NULL, ' +
      'created_at VARCHAR(24) NOT NULL, ' +
      'FOREIGN KEY (product_id, company_id) REFERENCES products(id, company_id))',
    StampTrigger('product_images', False),
    'CREATE INDEX ix_product_images_product ON product_images(company_id, product_id, "POSITION")',
    'CREATE TABLE product_availability (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, ' +
      'establishment_id VARCHAR(36) NOT NULL, product_id VARCHAR(36) NOT NULL, ' +
      'available SMALLINT NOT NULL CHECK (available IN (0,1)), ' + Common + ', ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id), ' +
      'FOREIGN KEY (product_id, company_id) REFERENCES products(id, company_id), ' +
      'CONSTRAINT uq_availability UNIQUE (establishment_id, product_id))',
    StampTrigger('product_availability'),
    'CREATE TABLE menus (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, establishment_id VARCHAR(36) NOT NULL, ' +
      'name VARCHAR(80) NOT NULL CHECK (CHAR_LENGTH(TRIM(name)) BETWEEN 1 AND 80), ' +
      'channel VARCHAR(10) NOT NULL CHECK (channel IN (''salon'',''delivery'')), ' + Common + ', ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id), ' +
      'CONSTRAINT uq_menus_establishment UNIQUE (id, establishment_id))',
    StampTrigger('menus'),
    'CREATE INDEX ix_menus_establishment ON menus(establishment_id, channel)',
    'CREATE TABLE menu_items (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, establishment_id VARCHAR(36) NOT NULL, ' +
      'menu_id VARCHAR(36) NOT NULL, product_id VARCHAR(36) NOT NULL, ' +
      '"POSITION" INTEGER DEFAULT 0 NOT NULL CHECK ("POSITION" BETWEEN 0 AND 9999), ' +
      'available SMALLINT DEFAULT 1 NOT NULL CHECK (available IN (0,1)), ' + Common + ', ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id), ' +
      'FOREIGN KEY (menu_id, establishment_id) REFERENCES menus(id, establishment_id), ' +
      'FOREIGN KEY (product_id, company_id) REFERENCES products(id, company_id), ' +
      'CONSTRAINT uq_menu_items UNIQUE (menu_id, product_id))',
    StampTrigger('menu_items'),
    'CREATE TABLE prices (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, establishment_id VARCHAR(36) NOT NULL, ' +
      'product_id VARCHAR(36) NOT NULL, channel VARCHAR(10) NOT NULL CHECK (channel IN (''salon'',''delivery'')), ' +
      'valid_from VARCHAR(20) NOT NULL CHECK (valid_from SIMILAR TO ' + Instant + '), ' +
      'valid_until VARCHAR(20) CHECK (valid_until IS NULL OR (valid_until SIMILAR TO ' + Instant +
      ' AND valid_until > valid_from)), ' +
      'amount_cents BIGINT NOT NULL CHECK (amount_cents BETWEEN 0 AND 99999999999), ' +
      'currency VARCHAR(3) DEFAULT ''BRL'' NOT NULL CHECK (currency = ''BRL''), ' + Common + ', ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id), ' +
      'FOREIGN KEY (product_id, company_id) REFERENCES products(id, company_id))',
    StampTrigger('prices'),
    'CREATE INDEX ix_prices_lookup ON prices(establishment_id, product_id, channel, valid_from)',
    // Regra aprovada: vigências ativas não se sobrepõem para produto/filial/canal.
    'CREATE EXCEPTION price_overlap ''price_overlap''',
    'CREATE TRIGGER prices_no_overlap FOR prices ACTIVE BEFORE INSERT OR UPDATE AS BEGIN ' +
      'IF (NEW.active = 1 AND EXISTS(' + PriceOverlap + ')) THEN EXCEPTION price_overlap; END',
    'CREATE TABLE rooms (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, establishment_id VARCHAR(36) NOT NULL, ' +
      'name VARCHAR(80) NOT NULL CHECK (CHAR_LENGTH(TRIM(name)) BETWEEN 1 AND 80), ' +
      '"POSITION" INTEGER DEFAULT 0 NOT NULL CHECK ("POSITION" BETWEEN 0 AND 9999), ' + Common + ', ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id), ' +
      'CONSTRAINT uq_rooms_establishment UNIQUE (id, establishment_id))',
    StampTrigger('rooms'),
    'CREATE TABLE dining_tables (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, establishment_id VARCHAR(36) NOT NULL, ' +
      'room_id VARCHAR(36) NOT NULL, identification VARCHAR(20) NOT NULL ' +
      'CHECK (CHAR_LENGTH(TRIM(identification)) BETWEEN 1 AND 20), ' +
      'capacity INTEGER CHECK (capacity IS NULL OR capacity BETWEEN 1 AND 999), ' +
      '"POSITION" INTEGER DEFAULT 0 NOT NULL CHECK ("POSITION" BETWEEN 0 AND 9999), ' + Common + ', ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id), ' +
      'FOREIGN KEY (room_id, establishment_id) REFERENCES rooms(id, establishment_id))',
    StampTrigger('dining_tables'),
    'CREATE UNIQUE INDEX ux_tables_identification ON dining_tables COMPUTED BY (room_id || ''|'' || LOWER(identification))'
  ]), TMigration.New(7, '007_fiscal_settings_and_product_fiscal', [
    // Parâmetros fiscais da filial (emitente da NFC-e). Segredos (CSC, certificado A1 e senha)
    // ficam cifrados (DPAPI da máquina) em BLOB; a API nunca os devolve.
    'CREATE TABLE establishment_fiscal (establishment_id VARCHAR(36) NOT NULL PRIMARY KEY, ' +
      'company_id VARCHAR(36) NOT NULL, legal_name VARCHAR(160), trade_name VARCHAR(160), ' +
      'state_registration VARCHAR(14), municipal_registration VARCHAR(20), ' +
      'tax_regime SMALLINT CHECK (tax_regime IS NULL OR tax_regime BETWEEN 1 AND 4), ' +
      'zip_code VARCHAR(8), street VARCHAR(120), street_number VARCHAR(20), complement VARCHAR(60), ' +
      'district VARCHAR(60), city VARCHAR(60), city_code VARCHAR(7), state VARCHAR(2), phone VARCHAR(20), ' +
      'environment SMALLINT DEFAULT 2 NOT NULL CHECK (environment IN (1,2)), ' +
      'nfce_enabled SMALLINT DEFAULT 0 NOT NULL CHECK (nfce_enabled IN (0,1)), ' +
      'nfce_series INTEGER DEFAULT 1 NOT NULL CHECK (nfce_series BETWEEN 0 AND 999), ' +
      'nfce_next_number INTEGER DEFAULT 1 NOT NULL CHECK (nfce_next_number BETWEEN 1 AND 999999999), ' +
      'csc_id VARCHAR(6), csc_token BLOB SUB_TYPE BINARY, certificate BLOB SUB_TYPE BINARY, ' +
      'certificate_password BLOB SUB_TYPE BINARY, certificate_subject VARCHAR(255), ' +
      'certificate_document VARCHAR(14), certificate_expires_at VARCHAR(24), ' +
      'version INTEGER DEFAULT 1 NOT NULL CHECK (version BETWEEN 1 AND 2147483647), ' + Stamps + ', ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id))',
    StampTrigger('establishment_fiscal'),
    // Dados fiscais por produto (motor declarativo, rota product-fiscal).
    'CREATE TABLE product_fiscal (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, product_id VARCHAR(36) NOT NULL, ' +
      'ncm VARCHAR(8) NOT NULL, cest VARCHAR(7), cfop VARCHAR(4) NOT NULL, origin VARCHAR(1) NOT NULL, ' +
      'icms_cst VARCHAR(3) NOT NULL, pis_cst VARCHAR(2), cofins_cst VARCHAR(2), ibs_cbs_cst VARCHAR(3), ' +
      'ibs_cbs_class VARCHAR(6), service_fee_exempt SMALLINT DEFAULT 0 NOT NULL CHECK (service_fee_exempt IN (0,1)), ' +
      Common + ', FOREIGN KEY (product_id, company_id) REFERENCES products(id, company_id), ' +
      'CONSTRAINT uq_product_fiscal UNIQUE (company_id, product_id))',
    StampTrigger('product_fiscal'),
    'INSERT INTO permissions(code, scope_kind) VALUES (''fiscal.read'', ''establishment'')',
    'INSERT INTO permissions(code, scope_kind) VALUES (''fiscal.write'', ''company'')',
    GrantToInstallationRole(['fiscal.read', 'fiscal.write'])
  ])];
end;

end.
