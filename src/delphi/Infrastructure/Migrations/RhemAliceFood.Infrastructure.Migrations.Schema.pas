unit RhemAliceFood.Infrastructure.Migrations.Schema;

interface

uses
  RhemAliceFood.Infrastructure.Migrations.Runner;

type
  TProductionMigrations = class
  public
    class function All: TArray<TMigration>; static;
  end;

implementation

class function TProductionMigrations.All: TArray<TMigration>;
const
  IdConstraint = 'TEXT NOT NULL PRIMARY KEY CHECK(length(id) = 36 AND ' +
    'substr(id,9,1) = ''-'' AND substr(id,14,1) = ''-'' AND ' +
    'substr(id,19,1) = ''-'' AND substr(id,24,1) = ''-'' AND ' +
    'length(replace(id,''-'','''')) = 32 AND ' +
    'replace(id,''-'','''') NOT GLOB ''*[^0-9a-f]*'' AND ' +
    'replace(id,''-'','''') <> ''00000000000000000000000000000000'')';
  Fields = 'name TEXT NOT NULL CHECK(length(trim(name)) BETWEEN 1 AND 160), ' +
    'active INTEGER NOT NULL DEFAULT 1 CHECK(typeof(active) = ''integer'' AND active IN (0,1)), ' +
    'version INTEGER NOT NULL DEFAULT 1 CHECK(typeof(version) = ''integer'' AND version BETWEEN 1 AND 2147483647), ' +
    'created_at TEXT NOT NULL DEFAULT (strftime(''%Y-%m-%dT%H:%M:%fZ'',''now'')), ' +
    'updated_at TEXT NOT NULL DEFAULT (strftime(''%Y-%m-%dT%H:%M:%fZ'',''now''))';
  Common = 'active INTEGER NOT NULL DEFAULT 1 CHECK(typeof(active) = ''integer'' AND active IN (0,1)), ' +
    'version INTEGER NOT NULL DEFAULT 1 CHECK(typeof(version) = ''integer'' AND version BETWEEN 1 AND 2147483647), ' +
    'created_at TEXT NOT NULL DEFAULT (strftime(''%Y-%m-%dT%H:%M:%fZ'',''now'')), ' +
    'updated_at TEXT NOT NULL DEFAULT (strftime(''%Y-%m-%dT%H:%M:%fZ'',''now''))';
  Instant = '''[0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]T[0-2][0-9]:[0-5][0-9]:[0-5][0-9]Z''';
  PriceOverlap = 'SELECT 1 FROM prices p WHERE p.active=1 AND p.establishment_id=NEW.establishment_id ' +
    'AND p.product_id=NEW.product_id AND p.channel=NEW.channel ' +
    'AND p.valid_from < coalesce(NEW.valid_until,''9999-12-31T23:59:59Z'') ' +
    'AND NEW.valid_from < coalesce(p.valid_until,''9999-12-31T23:59:59Z'')';
begin
  Result := [TMigration.New(1, '001_organization', [
    'CREATE TABLE economic_groups (id ' + IdConstraint + ', ' + Fields + ')',
    'CREATE TABLE companies (id ' + IdConstraint + ', ' + Fields + ', ' +
      'economic_group_id TEXT NOT NULL REFERENCES economic_groups(id) ON DELETE RESTRICT, ' +
      'UNIQUE(id, economic_group_id))',
    'CREATE INDEX ix_companies_group ON companies(economic_group_id, id)',
    'CREATE TABLE establishments (id ' + IdConstraint + ', ' + Fields + ', ' +
      'company_id TEXT NOT NULL REFERENCES companies(id) ON DELETE RESTRICT, ' +
      'cnpj TEXT CHECK(cnpj IS NULL OR (length(cnpj) = 14 AND ' +
      'substr(cnpj,1,12) NOT GLOB ''*[^A-Z0-9]*'' AND ' +
      'substr(cnpj,13,2) NOT GLOB ''*[^0-9]*'')), UNIQUE(id, company_id))',
    'CREATE INDEX ix_establishments_company ON establishments(company_id, id)'
  ]), TMigration.New(2, '002_identity_sessions', [
    'CREATE TABLE identity_lock (id INTEGER PRIMARY KEY CHECK(id=1), value INTEGER NOT NULL)',
    'INSERT INTO identity_lock(id,value) VALUES (1,0)',
    'CREATE TABLE users (id ' + IdConstraint + ', login TEXT NOT NULL UNIQUE ' +
      'CHECK(length(login) BETWEEN 3 AND 80 AND login NOT GLOB ''*[^a-z0-9._-]*''), ' +
      'display_name TEXT NOT NULL CHECK(length(trim(display_name)) BETWEEN 1 AND 160), ' +
      'password_hash TEXT NOT NULL CHECK(password_hash LIKE ''$argon2id$v=19$%''), ' +
      'active INTEGER NOT NULL CHECK(active IN (0,1)), version INTEGER NOT NULL CHECK(version>=1), ' +
      'created_at INTEGER NOT NULL, updated_at INTEGER NOT NULL)',
    'CREATE TABLE roles (id ' + IdConstraint + ', name TEXT NOT NULL, ' +
      'scope_kind TEXT NOT NULL CHECK(scope_kind IN (''installation'',''company'',''establishment'')), ' +
      'company_id TEXT REFERENCES companies(id) ON DELETE RESTRICT, active INTEGER NOT NULL DEFAULT 1 CHECK(active IN (0,1)), ' +
      'version INTEGER NOT NULL DEFAULT 1 CHECK(version>=1), UNIQUE(id,scope_kind), UNIQUE(id,scope_kind,company_id), ' +
      'CHECK((scope_kind=''installation'' AND company_id IS NULL) OR (scope_kind<>''installation'' AND company_id IS NOT NULL)))',
    'CREATE TABLE permissions (code TEXT PRIMARY KEY NOT NULL, scope_kind TEXT NOT NULL ' +
      'CHECK(scope_kind IN (''installation'',''company'',''establishment'')))',
    'CREATE TABLE role_permissions (role_id TEXT NOT NULL REFERENCES roles(id) ON DELETE RESTRICT, ' +
      'permission_code TEXT NOT NULL REFERENCES permissions(code) ON DELETE RESTRICT, PRIMARY KEY(role_id,permission_code))',
    'CREATE TABLE role_bindings (id ' + IdConstraint + ', user_id TEXT NOT NULL REFERENCES users(id) ON DELETE RESTRICT, ' +
      'role_id TEXT NOT NULL, scope_kind TEXT NOT NULL, company_id TEXT REFERENCES companies(id) ON DELETE RESTRICT, ' +
      'establishment_id TEXT, FOREIGN KEY(role_id,scope_kind) REFERENCES roles(id,scope_kind) ON DELETE RESTRICT, ' +
      'FOREIGN KEY(role_id,scope_kind,company_id) REFERENCES roles(id,scope_kind,company_id) ON DELETE RESTRICT, ' +
      'FOREIGN KEY(establishment_id,company_id) REFERENCES establishments(id,company_id) ON DELETE RESTRICT, ' +
      'CHECK((scope_kind=''installation'' AND company_id IS NULL AND establishment_id IS NULL) OR ' +
      '(scope_kind=''company'' AND company_id IS NOT NULL AND establishment_id IS NULL) OR ' +
      '(scope_kind=''establishment'' AND company_id IS NOT NULL AND establishment_id IS NOT NULL)))',
    'CREATE UNIQUE INDEX ux_role_binding_installation ON role_bindings(user_id,role_id) WHERE scope_kind=''installation''',
    'CREATE UNIQUE INDEX ux_role_binding_company ON role_bindings(user_id,role_id,company_id) WHERE scope_kind=''company''',
    'CREATE UNIQUE INDEX ux_role_binding_establishment ON role_bindings(user_id,role_id,establishment_id) WHERE scope_kind=''establishment''',
    'CREATE TABLE bootstrap_state (id INTEGER PRIMARY KEY CHECK(id=1), ' +
      'initial_administrator_id TEXT NOT NULL REFERENCES users(id) ON DELETE RESTRICT, ' +
      'installation_role_id TEXT NOT NULL REFERENCES roles(id) ON DELETE RESTRICT, initialized_at INTEGER NOT NULL)',
    'CREATE TABLE login_attempts (identity_key TEXT NOT NULL, origin TEXT NOT NULL, window_start INTEGER NOT NULL, ' +
      'failures INTEGER NOT NULL CHECK(failures>=0), blocked_until INTEGER NOT NULL, PRIMARY KEY(identity_key,origin))',
    'CREATE TABLE sessions (token_hash TEXT PRIMARY KEY NOT NULL CHECK(length(token_hash)=64 AND token_hash NOT GLOB ''*[^0-9a-f]*''), ' +
      'user_id TEXT NOT NULL REFERENCES users(id) ON DELETE RESTRICT, issued_at INTEGER NOT NULL, expires_at INTEGER NOT NULL, ' +
      'last_used_at INTEGER NOT NULL, revoked_at INTEGER, CHECK(expires_at>issued_at))',
    'CREATE INDEX ix_sessions_user ON sessions(user_id)',
    'CREATE TABLE audit_events (id INTEGER PRIMARY KEY AUTOINCREMENT, actor_id TEXT REFERENCES users(id) ON DELETE RESTRICT, ' +
      'company_id TEXT REFERENCES companies(id) ON DELETE RESTRICT, establishment_id TEXT, ' +
      'action TEXT NOT NULL, outcome TEXT NOT NULL CHECK(outcome IN (''success'',''denied'',''limited'')), ' +
      'request_id TEXT NOT NULL, origin TEXT NOT NULL, occurred_at INTEGER NOT NULL, resource_id TEXT, ' +
      'FOREIGN KEY(establishment_id,company_id) REFERENCES establishments(id,company_id) ON DELETE RESTRICT)'
  ]), TMigration.New(3, '003_unique_establishment_cnpj', [
    'CREATE UNIQUE INDEX ux_establishments_cnpj ON establishments(cnpj) WHERE cnpj IS NOT NULL'
  ]), TMigration.New(4, '004_organization_permissions', [
    'INSERT INTO permissions(code,scope_kind) VALUES ' +
      '(''groups.read'',''installation''),(''groups.write'',''installation''),' +
      '(''companies.read'',''installation''),(''companies.write'',''installation''),' +
      '(''establishments.read'',''installation''),(''establishments.write'',''installation'')',
    'INSERT INTO role_permissions(role_id,permission_code) SELECT b.installation_role_id,p.code ' +
      'FROM bootstrap_state b CROSS JOIN permissions p WHERE p.code IN ' +
      '(''groups.read'',''groups.write'',''companies.read'',''companies.write'',''establishments.read'',''establishments.write'')'
  ]), TMigration.New(5, '005_access_and_module_permissions', [
    // Permissões atômicas dos módulos 3.1-3.4. O escopo indica o nível mais baixo
    // de vínculo em que a permissão pode ser concedida (installation > company > establishment).
    'INSERT INTO permissions(code,scope_kind) VALUES ' +
      '(''users.read'',''installation''),(''users.write'',''installation''),' +
      '(''roles.read'',''installation''),(''roles.write'',''installation''),' +
      '(''catalog.read'',''establishment''),(''catalog.write'',''company''),' +
      '(''availability.read'',''establishment''),(''availability.write'',''establishment''),' +
      '(''menus.read'',''establishment''),(''menus.write'',''establishment''),' +
      '(''prices.read'',''establishment''),(''prices.write'',''establishment''),' +
      '(''floor.read'',''establishment''),(''floor.write'',''establishment'')',
    // Instalações já inicializadas: o perfil do administrador inicial recebe as novas permissões.
    'INSERT INTO role_permissions(role_id,permission_code) SELECT b.installation_role_id,p.code ' +
      'FROM bootstrap_state b CROSS JOIN permissions p WHERE p.code IN ' +
      '(''users.read'',''users.write'',''roles.read'',''roles.write'',''catalog.read'',''catalog.write'',' +
      '''availability.read'',''availability.write'',''menus.read'',''menus.write'',' +
      '''prices.read'',''prices.write'',''floor.read'',''floor.write'')',
    'CREATE INDEX ix_role_bindings_user ON role_bindings(user_id)',
    'CREATE UNIQUE INDEX ux_roles_name ON roles(coalesce(company_id,''''), name COLLATE NOCASE)'
  ]), TMigration.New(6, '006_catalog_menus_prices_floor', [
    'CREATE TABLE categories (id ' + IdConstraint + ', company_id TEXT NOT NULL REFERENCES companies(id) ON DELETE RESTRICT, ' +
      'name TEXT NOT NULL CHECK(length(trim(name)) BETWEEN 1 AND 80), ' +
      'position INTEGER NOT NULL DEFAULT 0 CHECK(typeof(position)=''integer'' AND position BETWEEN 0 AND 9999), ' +
      Common + ', UNIQUE(id, company_id))',
    'CREATE INDEX ix_categories_company ON categories(company_id, position, name)',
    'CREATE TABLE units (id ' + IdConstraint + ', company_id TEXT NOT NULL REFERENCES companies(id) ON DELETE RESTRICT, ' +
      'code TEXT NOT NULL CHECK(length(trim(code)) BETWEEN 1 AND 10), ' +
      'description TEXT NOT NULL CHECK(length(trim(description)) BETWEEN 1 AND 60), ' +
      Common + ', UNIQUE(id, company_id))',
    'CREATE UNIQUE INDEX ux_units_code ON units(company_id, code COLLATE NOCASE)',
    'CREATE TABLE products (id ' + IdConstraint + ', company_id TEXT NOT NULL REFERENCES companies(id) ON DELETE RESTRICT, ' +
      'code TEXT NOT NULL CHECK(length(trim(code)) BETWEEN 1 AND 30), ' +
      'description TEXT NOT NULL CHECK(length(trim(description)) BETWEEN 1 AND 160), ' +
      'category_id TEXT NOT NULL, unit_id TEXT NOT NULL, ' + Common + ', ' +
      'FOREIGN KEY(category_id, company_id) REFERENCES categories(id, company_id) ON DELETE RESTRICT, ' +
      'FOREIGN KEY(unit_id, company_id) REFERENCES units(id, company_id) ON DELETE RESTRICT, ' +
      'UNIQUE(id, company_id))',
    'CREATE UNIQUE INDEX ux_products_code ON products(company_id, code COLLATE NOCASE)',
    'CREATE INDEX ix_products_category ON products(category_id)',
    'CREATE TABLE product_images (id ' + IdConstraint + ', company_id TEXT NOT NULL, product_id TEXT NOT NULL, ' +
      'media_type TEXT NOT NULL CHECK(media_type IN (''image/png'',''image/jpeg'')), ' +
      'byte_size INTEGER NOT NULL CHECK(byte_size BETWEEN 1 AND 524288), ' +
      'width INTEGER NOT NULL CHECK(width BETWEEN 1 AND 4096), height INTEGER NOT NULL CHECK(height BETWEEN 1 AND 4096), ' +
      'sha256 TEXT NOT NULL CHECK(length(sha256)=64), position INTEGER NOT NULL DEFAULT 0, ' +
      'created_at TEXT NOT NULL DEFAULT (strftime(''%Y-%m-%dT%H:%M:%fZ'',''now'')), ' +
      'FOREIGN KEY(product_id, company_id) REFERENCES products(id, company_id) ON DELETE RESTRICT)',
    'CREATE INDEX ix_product_images_product ON product_images(company_id, product_id, position)',
    'CREATE TABLE product_availability (id ' + IdConstraint + ', company_id TEXT NOT NULL, establishment_id TEXT NOT NULL, ' +
      'product_id TEXT NOT NULL, available INTEGER NOT NULL CHECK(available IN (0,1)), ' + Common + ', ' +
      'FOREIGN KEY(establishment_id, company_id) REFERENCES establishments(id, company_id) ON DELETE RESTRICT, ' +
      'FOREIGN KEY(product_id, company_id) REFERENCES products(id, company_id) ON DELETE RESTRICT, ' +
      'UNIQUE(establishment_id, product_id))',
    'CREATE TABLE menus (id ' + IdConstraint + ', company_id TEXT NOT NULL, establishment_id TEXT NOT NULL, ' +
      'name TEXT NOT NULL CHECK(length(trim(name)) BETWEEN 1 AND 80), ' +
      'channel TEXT NOT NULL CHECK(channel IN (''salon'',''delivery'')), ' + Common + ', ' +
      'FOREIGN KEY(establishment_id, company_id) REFERENCES establishments(id, company_id) ON DELETE RESTRICT, ' +
      'UNIQUE(id, establishment_id))',
    'CREATE INDEX ix_menus_establishment ON menus(establishment_id, channel)',
    'CREATE TABLE menu_items (id ' + IdConstraint + ', company_id TEXT NOT NULL, establishment_id TEXT NOT NULL, ' +
      'menu_id TEXT NOT NULL, product_id TEXT NOT NULL, ' +
      'position INTEGER NOT NULL DEFAULT 0 CHECK(position BETWEEN 0 AND 9999), ' +
      'available INTEGER NOT NULL DEFAULT 1 CHECK(available IN (0,1)), ' + Common + ', ' +
      'FOREIGN KEY(establishment_id, company_id) REFERENCES establishments(id, company_id) ON DELETE RESTRICT, ' +
      'FOREIGN KEY(menu_id, establishment_id) REFERENCES menus(id, establishment_id) ON DELETE RESTRICT, ' +
      'FOREIGN KEY(product_id, company_id) REFERENCES products(id, company_id) ON DELETE RESTRICT, ' +
      'UNIQUE(menu_id, product_id))',
    'CREATE TABLE prices (id ' + IdConstraint + ', company_id TEXT NOT NULL, establishment_id TEXT NOT NULL, ' +
      'product_id TEXT NOT NULL, channel TEXT NOT NULL CHECK(channel IN (''salon'',''delivery'')), ' +
      'valid_from TEXT NOT NULL CHECK(valid_from GLOB ' + Instant + '), ' +
      'valid_until TEXT CHECK(valid_until IS NULL OR (valid_until GLOB ' + Instant + ' AND valid_until > valid_from)), ' +
      'amount_cents INTEGER NOT NULL CHECK(typeof(amount_cents)=''integer'' AND amount_cents BETWEEN 0 AND 99999999999), ' +
      'currency TEXT NOT NULL DEFAULT ''BRL'' CHECK(currency=''BRL''), ' + Common + ', ' +
      'FOREIGN KEY(establishment_id, company_id) REFERENCES establishments(id, company_id) ON DELETE RESTRICT, ' +
      'FOREIGN KEY(product_id, company_id) REFERENCES products(id, company_id) ON DELETE RESTRICT)',
    'CREATE INDEX ix_prices_lookup ON prices(establishment_id, product_id, channel, valid_from)',
    // Regra aprovada: vigências ativas não se sobrepõem para produto/filial/canal.
    'CREATE TRIGGER prices_no_overlap_insert BEFORE INSERT ON prices WHEN NEW.active=1 AND EXISTS(' +
      PriceOverlap + ') BEGIN SELECT RAISE(ABORT,''price_overlap''); END',
    'CREATE TRIGGER prices_no_overlap_update BEFORE UPDATE ON prices WHEN NEW.active=1 AND EXISTS(' +
      PriceOverlap + ' AND p.id<>NEW.id) BEGIN SELECT RAISE(ABORT,''price_overlap''); END',
    'CREATE TABLE rooms (id ' + IdConstraint + ', company_id TEXT NOT NULL, establishment_id TEXT NOT NULL, ' +
      'name TEXT NOT NULL CHECK(length(trim(name)) BETWEEN 1 AND 80), ' +
      'position INTEGER NOT NULL DEFAULT 0 CHECK(position BETWEEN 0 AND 9999), ' + Common + ', ' +
      'FOREIGN KEY(establishment_id, company_id) REFERENCES establishments(id, company_id) ON DELETE RESTRICT, ' +
      'UNIQUE(id, establishment_id))',
    'CREATE TABLE dining_tables (id ' + IdConstraint + ', company_id TEXT NOT NULL, establishment_id TEXT NOT NULL, ' +
      'room_id TEXT NOT NULL, identification TEXT NOT NULL CHECK(length(trim(identification)) BETWEEN 1 AND 20), ' +
      'capacity INTEGER CHECK(capacity IS NULL OR (typeof(capacity)=''integer'' AND capacity BETWEEN 1 AND 999)), ' +
      'position INTEGER NOT NULL DEFAULT 0 CHECK(position BETWEEN 0 AND 9999), ' + Common + ', ' +
      'FOREIGN KEY(establishment_id, company_id) REFERENCES establishments(id, company_id) ON DELETE RESTRICT, ' +
      'FOREIGN KEY(room_id, establishment_id) REFERENCES rooms(id, establishment_id) ON DELETE RESTRICT)',
    'CREATE UNIQUE INDEX ux_tables_identification ON dining_tables(room_id, identification COLLATE NOCASE)'
  ])];
end;

end.
