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
  ])];
end;

end.
