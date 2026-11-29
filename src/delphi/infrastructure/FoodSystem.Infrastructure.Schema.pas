unit FoodSystem.Infrastructure.Schema;

interface

uses
  FoodSystem.Infrastructure.Migrations;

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
  ])];
end;

end.
