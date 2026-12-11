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

type
  TPaymentMethodSeed = record
    Code, Description, FiscalCode: string;
    RequiresReference, AllowsChange, OnAccount, Active: Integer;
  end;

const
  // Formas do Consumer pré-cadastradas em toda empresa (migração 010 e gatilho de empresas).
  // Códigos tPag da NFC-e: 01 dinheiro, 02 cheque, 03 crédito, 04 débito, 05 crédito loja,
  // 10 VA, 11 VR, 12 vale-presente, 17 Pix, 18 transferência, 90 sem pagamento, 99 outros.
  PaymentMethodSeeds: array[0..11] of TPaymentMethodSeed = (
    (Code: 'DIN'; Description: 'Dinheiro'; FiscalCode: '01'; RequiresReference: 0; AllowsChange: 1; OnAccount: 0; Active: 1),
    (Code: 'PIX'; Description: 'Pix'; FiscalCode: '17'; RequiresReference: 0; AllowsChange: 0; OnAccount: 0; Active: 1),
    (Code: 'DEB'; Description: 'Cartão de débito'; FiscalCode: '04'; RequiresReference: 0; AllowsChange: 0; OnAccount: 0; Active: 1),
    (Code: 'CRE'; Description: 'Cartão de crédito'; FiscalCode: '03'; RequiresReference: 0; AllowsChange: 0; OnAccount: 0; Active: 1),
    (Code: 'VR'; Description: 'Vale-refeição'; FiscalCode: '11'; RequiresReference: 0; AllowsChange: 0; OnAccount: 0; Active: 1),
    (Code: 'VA'; Description: 'Vale-alimentação'; FiscalCode: '10'; RequiresReference: 0; AllowsChange: 0; OnAccount: 0; Active: 1),
    (Code: 'FIADO'; Description: 'Fiado'; FiscalCode: '05'; RequiresReference: 0; AllowsChange: 0; OnAccount: 1; Active: 1),
    (Code: 'OUTROS'; Description: 'Outros'; FiscalCode: '99'; RequiresReference: 0; AllowsChange: 0; OnAccount: 0; Active: 1),
    (Code: 'CHQ'; Description: 'Cheque'; FiscalCode: '02'; RequiresReference: 1; AllowsChange: 0; OnAccount: 0; Active: 0),
    (Code: 'TRF'; Description: 'Transferência'; FiscalCode: '18'; RequiresReference: 0; AllowsChange: 0; OnAccount: 0; Active: 0),
    (Code: 'PRES'; Description: 'Vale-presente'; FiscalCode: '12'; RequiresReference: 0; AllowsChange: 0; OnAccount: 0; Active: 0),
    (Code: 'SEMPAG'; Description: 'Sem pagamento'; FiscalCode: '90'; RequiresReference: 0; AllowsChange: 0; OnAccount: 0; Active: 0));
  PaymentMethodColumns = 'id, company_id, code, description, fiscal_code, requires_reference, allows_change, ' +
    'on_account, "POSITION", active, version';
  // Enum antigo (008/009) → código da forma pré-cadastrada.
  LegacyMethodCode = 'CASE %s WHEN ''cash'' THEN ''DIN'' WHEN ''pix'' THEN ''PIX'' WHEN ''debit'' THEN ''DEB'' ' +
    'WHEN ''credit'' THEN ''CRE'' WHEN ''voucher'' THEN ''VR'' END';

function PaymentMethodValues(const ASeed: TPaymentMethodSeed; const APosition: Integer; const ACompany: string): string;
begin
  Result := Format('LOWER(UUID_TO_CHAR(GEN_UUID())), %s, %s, %s, %s, %d, %d, %d, %d, %d, 1',
    [ACompany, QuotedStr(ASeed.Code), QuotedStr(ASeed.Description), QuotedStr(ASeed.FiscalCode),
     ASeed.RequiresReference, ASeed.AllowsChange, ASeed.OnAccount, APosition, ASeed.Active]);
end;

function Migration010: TArray<string>;
var
  I: Integer;
  Trigger: string;
begin
  Result := [
    // Formas de pagamento cadastráveis por empresa. fiscal_code = tPag da NFC-e. A forma com
    // código 01 (única por empresa) é a gaveta de dinheiro do caixa: recebe o saldo inicial,
    // suprimentos, sangrias e o troco. on_account = fiado (conta-corrente do cliente).
    'CREATE TABLE payment_methods (' + IdColumn + ', company_id VARCHAR(36) NOT NULL REFERENCES companies(id), ' +
      'code VARCHAR(10) NOT NULL CHECK (CHAR_LENGTH(TRIM(code)) BETWEEN 1 AND 10), ' +
      'description VARCHAR(60) NOT NULL CHECK (CHAR_LENGTH(TRIM(description)) BETWEEN 1 AND 60), ' +
      'fiscal_code VARCHAR(2) NOT NULL CHECK (fiscal_code IN (''01'',''02'',''03'',''04'',''05'',''10'',''11'',' +
      '''12'',''13'',''15'',''16'',''17'',''18'',''19'',''20'',''21'',''22'',''90'',''99'')), ' +
      'requires_reference SMALLINT DEFAULT 0 NOT NULL CHECK (requires_reference IN (0,1)), ' +
      'allows_change SMALLINT DEFAULT 0 NOT NULL CHECK (allows_change IN (0,1)), ' +
      'on_account SMALLINT DEFAULT 0 NOT NULL CHECK (on_account IN (0,1)), ' +
      '"POSITION" INTEGER DEFAULT 0 NOT NULL CHECK ("POSITION" BETWEEN 0 AND 9999), ' + Common + ', ' +
      'CHECK (on_account = 0 OR allows_change = 0), ' +
      'CONSTRAINT uq_payment_methods_company UNIQUE (id, company_id))',
    StampTrigger('payment_methods'),
    'CREATE UNIQUE INDEX ux_payment_methods_code ON payment_methods COMPUTED BY (company_id || ''|'' || LOWER(code))',
    'CREATE UNIQUE INDEX ux_payment_methods_cash ON payment_methods COMPUTED BY ' +
      '(IIF(fiscal_code = ''01'', company_id, NULL))'];
  Trigger := 'CREATE TRIGGER companies_payment_methods FOR companies ACTIVE AFTER INSERT AS BEGIN ';
  for I := 0 to High(PaymentMethodSeeds) do
  begin
    Result := Result + ['INSERT INTO payment_methods (' + PaymentMethodColumns + ') SELECT ' +
      PaymentMethodValues(PaymentMethodSeeds[I], I + 1, 'c.id') + ' FROM companies c'];
    Trigger := Trigger + 'INSERT INTO payment_methods (' + PaymentMethodColumns + ') VALUES (' +
      PaymentMethodValues(PaymentMethodSeeds[I], I + 1, 'NEW.id') + '); ';
  end;
  Result := Result + [Trigger + 'END',
    // Pagamento aponta a forma cadastrada e guarda o tPag do momento (a forma pode mudar depois).
    // A coluna method (enum da 008) fica só para os dados antigos.
    'ALTER TABLE order_payments ADD payment_method_id VARCHAR(36)',
    'ALTER TABLE order_payments ADD fiscal_code VARCHAR(2)',
    'ALTER TABLE order_payments ADD note VARCHAR(140)',
    'UPDATE order_payments p SET payment_method_id = (SELECT m.id FROM payment_methods m JOIN orders o ' +
      'ON o.company_id = m.company_id WHERE o.id = p.order_id AND m.code = ' +
      Format(LegacyMethodCode, ['p.method']) + ')',
    'UPDATE order_payments p SET fiscal_code = (SELECT m.fiscal_code FROM payment_methods m ' +
      'WHERE m.id = p.payment_method_id)',
    'ALTER TABLE order_payments ALTER COLUMN method DROP NOT NULL',
    'ALTER TABLE order_payments ALTER COLUMN payment_method_id SET NOT NULL',
    'ALTER TABLE order_payments ALTER COLUMN fiscal_code SET NOT NULL',
    'ALTER TABLE order_payments ADD CONSTRAINT fk_order_payments_method FOREIGN KEY (payment_method_id) ' +
      'REFERENCES payment_methods(id)',
    // Caixa: movimentos e totais por forma passam a guardar o id da forma cadastrada.
    'ALTER TABLE cash_movements ALTER COLUMN method TYPE VARCHAR(36)',
    'UPDATE cash_movements c SET method = (SELECT m.id FROM payment_methods m JOIN cash_sessions s ' +
      'ON s.company_id = m.company_id WHERE s.id = c.session_id AND m.code = ' +
      Format(LegacyMethodCode, ['c.method']) + ')',
    'ALTER TABLE cash_movements ADD CONSTRAINT fk_cash_movements_method FOREIGN KEY (method) ' +
      'REFERENCES payment_methods(id)',
    // Coluna da chave primária: o Firebird só muda o tipo sem a constraint.
    'ALTER TABLE cash_session_totals DROP CONSTRAINT pk_cash_session_totals',
    'ALTER TABLE cash_session_totals ALTER COLUMN method TYPE VARCHAR(36)',
    'UPDATE cash_session_totals t SET method = (SELECT m.id FROM payment_methods m JOIN cash_sessions s ' +
      'ON s.company_id = m.company_id WHERE s.id = t.session_id AND m.code = ' +
      Format(LegacyMethodCode, ['t.method']) + ')',
    'ALTER TABLE cash_session_totals ADD CONSTRAINT pk_cash_session_totals PRIMARY KEY (session_id, method)',
    'ALTER TABLE cash_session_totals ADD CONSTRAINT fk_cash_totals_method FOREIGN KEY (method) ' +
      'REFERENCES payment_methods(id)',
    'INSERT INTO permissions(code, scope_kind) VALUES (''payment_methods.read'', ''establishment'')',
    'INSERT INTO permissions(code, scope_kind) VALUES (''payment_methods.write'', ''company'')',
    GrantToInstallationRole(['payment_methods.read', 'payment_methods.write'])];
end;

const
  UfList = '''AC'',''AL'',''AM'',''AP'',''BA'',''CE'',''DF'',''ES'',''GO'',''MA'',''MG'',''MS'',''MT'',''PA'',''PB'',' +
    '''PE'',''PI'',''PR'',''RJ'',''RN'',''RO'',''RR'',''RS'',''SC'',''SE'',''SP'',''TO''';

function Migration011: TArray<string>;
begin
  Result := [
    // Clientes da empresa (Fase 3). Telefones e documento só com dígitos; CPF/CNPJ único na
    // empresa. credit_limit_cents = limite do fiado (0 bloqueia).
    'CREATE TABLE customers (' + IdColumn + ', company_id VARCHAR(36) NOT NULL REFERENCES companies(id), ' +
      'name VARCHAR(160) NOT NULL CHECK (CHAR_LENGTH(TRIM(name)) BETWEEN 1 AND 160), ' +
      'phone VARCHAR(13) CHECK (phone IS NULL OR phone SIMILAR TO ''[0-9]{8,13}''), ' +
      'phone2 VARCHAR(13) CHECK (phone2 IS NULL OR phone2 SIMILAR TO ''[0-9]{8,13}''), ' +
      'document VARCHAR(14) CHECK (document IS NULL OR document SIMILAR TO ''[0-9]{11}|[0-9]{14}''), ' +
      'email VARCHAR(120), note VARCHAR(250), ' +
      'credit_limit_cents BIGINT DEFAULT 0 NOT NULL CHECK (credit_limit_cents >= 0), ' + Common + ', ' +
      'CONSTRAINT uq_customers_company UNIQUE (id, company_id))',
    StampTrigger('customers'),
    'CREATE INDEX ix_customers_name ON customers (company_id, name)',
    'CREATE UNIQUE INDEX ux_customers_document ON customers COMPUTED BY ' +
      '(IIF(document IS NULL, NULL, company_id || ''|'' || document))',
    // Endereços (vários por cliente, um principal ativo).
    'CREATE TABLE customer_addresses (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, ' +
      'customer_id VARCHAR(36) NOT NULL, zip_code VARCHAR(8) CHECK (zip_code IS NULL OR zip_code SIMILAR TO ''[0-9]{8}''), ' +
      'street VARCHAR(120) NOT NULL CHECK (CHAR_LENGTH(TRIM(street)) >= 1), number VARCHAR(10), ' +
      'complement VARCHAR(60), district VARCHAR(60), ' +
      'city VARCHAR(60) NOT NULL CHECK (CHAR_LENGTH(TRIM(city)) >= 1), ' +
      'state VARCHAR(2) NOT NULL CHECK (state IN (' + UfList + ')), reference VARCHAR(120), ' +
      'is_primary SMALLINT DEFAULT 0 NOT NULL CHECK (is_primary IN (0,1)), ' + Common + ', ' +
      'FOREIGN KEY (customer_id, company_id) REFERENCES customers(id, company_id))',
    StampTrigger('customer_addresses'),
    'CREATE INDEX ix_customer_addresses_customer ON customer_addresses (customer_id)',
    'CREATE UNIQUE INDEX ux_customer_addresses_primary ON customer_addresses COMPUTED BY ' +
      '(IIF(is_primary = 1 AND active = 1, customer_id, NULL))',
    // Conta-corrente (fiado): débito = venda no fiado (aponta o pagamento da comanda); crédito =
    // recebimento (aponta o movimento do caixa). balance_cents = saldo depois do lançamento; o
    // rowid (gerador) dá a ordem, e o último lançamento traz o saldo atual.
    'CREATE SEQUENCE seq_customer_ledger',
    'CREATE TABLE customer_ledger (' + IdColumn + ', rowid INTEGER NOT NULL UNIQUE, ' +
      'company_id VARCHAR(36) NOT NULL, customer_id VARCHAR(36) NOT NULL, ' +
      'kind VARCHAR(10) NOT NULL CHECK (kind IN (''debit'',''credit'')), ' +
      'amount_cents BIGINT NOT NULL CHECK (amount_cents > 0), balance_cents BIGINT NOT NULL CHECK (balance_cents >= 0), ' +
      'establishment_id VARCHAR(36) NOT NULL REFERENCES establishments(id), ' +
      'order_id VARCHAR(36) REFERENCES orders(id), payment_id VARCHAR(36) REFERENCES order_payments(id), ' +
      'payment_method_id VARCHAR(36) REFERENCES payment_methods(id), ' +
      'cash_session_id VARCHAR(36) REFERENCES cash_sessions(id), ' +
      'cash_movement_id VARCHAR(36) REFERENCES cash_movements(id), idempotency_key VARCHAR(64), ' +
      'note VARCHAR(140), created_by VARCHAR(36) NOT NULL, created_at VARCHAR(24) NOT NULL, ' +
      'FOREIGN KEY (customer_id, company_id) REFERENCES customers(id, company_id))',
    StampTrigger('customer_ledger', False, True),
    'CREATE INDEX ix_customer_ledger_customer ON customer_ledger (customer_id, rowid)',
    'CREATE UNIQUE INDEX ux_customer_ledger_key ON customer_ledger COMPUTED BY ' +
      '(IIF(idempotency_key IS NULL, NULL, customer_id || ''|'' || idempotency_key))',
    // Pagamento no fiado aponta o cliente; recebimento de fiado no caixa também.
    'ALTER TABLE order_payments ADD customer_id VARCHAR(36)',
    'ALTER TABLE order_payments ADD CONSTRAINT fk_order_payments_customer FOREIGN KEY (customer_id) ' +
      'REFERENCES customers(id)',
    'ALTER TABLE cash_movements ADD customer_id VARCHAR(36)',
    'ALTER TABLE cash_movements ADD CONSTRAINT fk_cash_movements_customer FOREIGN KEY (customer_id) ' +
      'REFERENCES customers(id)',
    'INSERT INTO permissions(code, scope_kind) VALUES (''customers.read'', ''establishment'')',
    'INSERT INTO permissions(code, scope_kind) VALUES (''customers.write'', ''establishment'')',
    GrantToInstallationRole(['customers.read', 'customers.write'])];
end;

function Migration012: TArray<string>;
begin
  Result := [
    // Regiões de entrega da filial (Fase 4): taxa e tempo estimado. A taxa é copiada no pedido.
    'CREATE TABLE delivery_zones (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, ' +
      'establishment_id VARCHAR(36) NOT NULL, ' +
      'description VARCHAR(80) NOT NULL CHECK (CHAR_LENGTH(TRIM(description)) BETWEEN 1 AND 80), ' +
      'fee_cents BIGINT NOT NULL CHECK (fee_cents BETWEEN 0 AND 999999), ' +
      'estimated_minutes INTEGER DEFAULT 0 NOT NULL CHECK (estimated_minutes BETWEEN 0 AND 1440), ' + Common + ', ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id))',
    StampTrigger('delivery_zones'),
    'CREATE UNIQUE INDEX ux_delivery_zones_description ON delivery_zones COMPUTED BY ' +
      '(establishment_id || ''|'' || LOWER(description))',
    // Canais novos: retirada e entrega. O CHECK da 008 não tem nome: localiza pelo texto e troca.
    'EXECUTE BLOCK AS DECLARE n VARCHAR(63); BEGIN n = (SELECT FIRST 1 TRIM(rc.RDB$CONSTRAINT_NAME) ' +
      'FROM RDB$RELATION_CONSTRAINTS rc JOIN RDB$CHECK_CONSTRAINTS cc ON cc.RDB$CONSTRAINT_NAME = ' +
      'rc.RDB$CONSTRAINT_NAME JOIN RDB$TRIGGERS t ON t.RDB$TRIGGER_NAME = cc.RDB$TRIGGER_NAME ' +
      'WHERE rc.RDB$RELATION_NAME = ''ORDERS'' AND rc.RDB$CONSTRAINT_TYPE = ''CHECK'' ' +
      'AND t.RDB$TRIGGER_SOURCE CONTAINING ''channel IN''); ' +
      'IF (n IS NOT NULL) THEN EXECUTE STATEMENT ''ALTER TABLE orders DROP CONSTRAINT '' || n; END',
    'ALTER TABLE orders ADD CONSTRAINT ck_orders_channel CHECK (channel IN ' +
      '(''salon'',''counter'',''pickup'',''delivery''))',
    // Dados do pedido de retirada e entrega. Nome, telefone e endereço são copiados do cadastro
    // (o cadastro pode mudar depois); address_id e delivery_zone_id ficam só como origem.
    'ALTER TABLE orders ADD customer_id VARCHAR(36)',
    'ALTER TABLE orders ADD customer_name VARCHAR(160)',
    'ALTER TABLE orders ADD customer_phone VARCHAR(13)',
    'ALTER TABLE orders ADD address_id VARCHAR(36)',
    'ALTER TABLE orders ADD delivery_zip_code VARCHAR(8)',
    'ALTER TABLE orders ADD delivery_street VARCHAR(120)',
    'ALTER TABLE orders ADD delivery_number VARCHAR(10)',
    'ALTER TABLE orders ADD delivery_complement VARCHAR(60)',
    'ALTER TABLE orders ADD delivery_district VARCHAR(60)',
    'ALTER TABLE orders ADD delivery_city VARCHAR(60)',
    'ALTER TABLE orders ADD delivery_state VARCHAR(2)',
    'ALTER TABLE orders ADD delivery_reference VARCHAR(120)',
    'ALTER TABLE orders ADD delivery_zone_id VARCHAR(36)',
    'ALTER TABLE orders ADD delivery_fee_cents BIGINT DEFAULT 0 NOT NULL CHECK (delivery_fee_cents >= 0)',
    'ALTER TABLE orders ADD estimated_minutes INTEGER CHECK (estimated_minutes IS NULL OR ' +
      'estimated_minutes BETWEEN 0 AND 1440)',
    'ALTER TABLE orders ADD scheduled_for VARCHAR(24)',
    'ALTER TABLE orders ADD courier_id VARCHAR(36)',
    'ALTER TABLE orders ADD attendant_id VARCHAR(36)',
    'ALTER TABLE orders ADD note VARCHAR(250)',
    'ALTER TABLE orders ADD stage VARCHAR(12) CHECK (stage IS NULL OR stage IN (''started'',''preparing'',' +
      '''ready'',''dispatched'',''delivered'',''picked_up''))',
    'ALTER TABLE orders ADD finish_on_payment SMALLINT DEFAULT 0 NOT NULL CHECK (finish_on_payment IN (0,1))',
    'ALTER TABLE orders ADD CONSTRAINT fk_orders_customer FOREIGN KEY (customer_id) REFERENCES customers(id)',
    'ALTER TABLE orders ADD CONSTRAINT fk_orders_address FOREIGN KEY (address_id) ' +
      'REFERENCES customer_addresses(id)',
    'ALTER TABLE orders ADD CONSTRAINT fk_orders_zone FOREIGN KEY (delivery_zone_id) ' +
      'REFERENCES delivery_zones(id)',
    'ALTER TABLE orders ADD CONSTRAINT fk_orders_courier FOREIGN KEY (courier_id) REFERENCES users(id)',
    'ALTER TABLE orders ADD CONSTRAINT fk_orders_attendant FOREIGN KEY (attendant_id) REFERENCES users(id)',
    'CREATE INDEX ix_orders_channel ON orders (establishment_id, channel, status)',
    // Histórico das etapas (horário, quem mudou e o entregador do momento); o rowid dá a ordem.
    'CREATE SEQUENCE seq_order_stages',
    'CREATE TABLE order_stages (' + IdColumn + ', rowid INTEGER NOT NULL UNIQUE, ' +
      'order_id VARCHAR(36) NOT NULL REFERENCES orders(id), ' +
      'stage VARCHAR(12) NOT NULL CHECK (stage IN (''started'',''preparing'',''ready'',''dispatched'',' +
      '''delivered'',''picked_up'')), courier_id VARCHAR(36) REFERENCES users(id), ' +
      'created_by VARCHAR(36) NOT NULL REFERENCES users(id), created_at VARCHAR(24) NOT NULL)',
    StampTrigger('order_stages', False, True),
    'CREATE INDEX ix_order_stages_order ON order_stages (order_id, rowid)',
    'INSERT INTO permissions(code, scope_kind) VALUES (''delivery_zones.read'', ''establishment'')',
    'INSERT INTO permissions(code, scope_kind) VALUES (''delivery_zones.write'', ''establishment'')',
    GrantToInstallationRole(['delivery_zones.read', 'delivery_zones.write'])];
end;

function Migration013: TArray<string>;
begin
  Result := [
    'CREATE TABLE option_groups (' + IdColumn + ', company_id VARCHAR(36) NOT NULL REFERENCES companies(id), ' +
      'question VARCHAR(160) NOT NULL, min_answers INTEGER DEFAULT 0 NOT NULL, max_answers INTEGER NOT NULL, ' +
      'min_quantity INTEGER DEFAULT 0 NOT NULL, max_quantity INTEGER NOT NULL, ' +
      'pricing VARCHAR(10) DEFAULT ''additional'' NOT NULL CHECK (pricing IN (''additional'',''average'')), ' +
      Common + ', UNIQUE(id, company_id), CHECK (min_answers >= 0 AND max_answers BETWEEN 1 AND 100 ' +
      'AND min_answers <= max_answers AND min_quantity >= 0 AND max_quantity BETWEEN 1 AND 9999 ' +
      'AND min_quantity <= max_quantity))',
    StampTrigger('option_groups'),
    'CREATE TABLE option_group_items (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, ' +
      'option_group_id VARCHAR(36) NOT NULL, product_id VARCHAR(36), description VARCHAR(160) NOT NULL, ' +
      'additional_cents BIGINT DEFAULT 0 NOT NULL CHECK (additional_cents BETWEEN 0 AND 99999999999), ' +
      'included SMALLINT DEFAULT 0 NOT NULL CHECK (included IN (0,1)), ' +
      '"POSITION" INTEGER DEFAULT 0 NOT NULL CHECK ("POSITION" BETWEEN 0 AND 9999), ' + Common + ', ' +
      'UNIQUE(id, company_id), FOREIGN KEY (option_group_id, company_id) REFERENCES option_groups(id, company_id), ' +
      'FOREIGN KEY (product_id, company_id) REFERENCES products(id, company_id), ' +
      'CHECK (included = 0 OR additional_cents = 0))',
    StampTrigger('option_group_items'),
    'CREATE TABLE product_option_groups (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, ' +
      'product_id VARCHAR(36) NOT NULL, option_group_id VARCHAR(36) NOT NULL, ' +
      '"POSITION" INTEGER DEFAULT 0 NOT NULL CHECK ("POSITION" BETWEEN 0 AND 9999), ' + Common + ', ' +
      'FOREIGN KEY (product_id, company_id) REFERENCES products(id, company_id), ' +
      'FOREIGN KEY (option_group_id, company_id) REFERENCES option_groups(id, company_id), ' +
      'UNIQUE(product_id, option_group_id))',
    StampTrigger('product_option_groups'),
    'ALTER TABLE order_items ALTER product_id DROP NOT NULL',
    'ALTER TABLE order_items ADD parent_item_id VARCHAR(36)',
    'ALTER TABLE order_items ADD kind VARCHAR(10) DEFAULT ''product'' NOT NULL ' +
      'CHECK (kind IN (''product'',''addon'',''included''))',
    'ALTER TABLE order_items ADD option_id VARCHAR(36)',
    'ALTER TABLE order_items ADD CONSTRAINT uq_order_items_parent UNIQUE(id, order_id)',
    'ALTER TABLE order_items ADD CONSTRAINT fk_order_items_parent FOREIGN KEY(parent_item_id, order_id) ' +
      'REFERENCES order_items(id, order_id)',
    'ALTER TABLE order_items ADD CONSTRAINT fk_order_items_option FOREIGN KEY(option_id, company_id) ' +
      'REFERENCES option_group_items(id, company_id)',
    'ALTER TABLE order_items ADD CONSTRAINT ck_order_items_kind CHECK ' +
      '((kind = ''product'' AND parent_item_id IS NULL AND product_id IS NOT NULL AND option_id IS NULL) OR ' +
      '(kind IN (''addon'',''included'') AND parent_item_id IS NOT NULL AND option_id IS NOT NULL))'
  ];
end;

function Migration014: TArray<string>;
begin
  Result := [
    // Fase 6: setores de produção da filial (cozinha, bar...). Impressora opcional (PR-03):
    // nome da impressora do Windows ou IP e porta (ESC/POS em rede). Sem nenhuma, o Desktop
    // mostra a prévia. paper_columns: caracteres por linha da bobina (32 = 58 mm, 48 = 80 mm).
    'CREATE TABLE production_sectors (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, ' +
      'establishment_id VARCHAR(36) NOT NULL, ' +
      'name VARCHAR(60) NOT NULL CHECK (CHAR_LENGTH(TRIM(name)) BETWEEN 1 AND 60), ' +
      'printer_name VARCHAR(120), printer_host VARCHAR(120), ' +
      'printer_port INTEGER DEFAULT 0 NOT NULL CHECK (printer_port BETWEEN 0 AND 65535), ' +
      'paper_columns INTEGER DEFAULT 48 NOT NULL CHECK (paper_columns BETWEEN 32 AND 64), ' + Common + ', ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id))',
    StampTrigger('production_sectors'),
    'CREATE UNIQUE INDEX ux_production_sectors_name ON production_sectors COMPUTED BY ' +
      '(establishment_id || ''|'' || LOWER(name))',
    // PR-02: destino da produção por categoria, em cada filial (a categoria é da empresa).
    'CREATE TABLE sector_categories (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, ' +
      'establishment_id VARCHAR(36) NOT NULL, category_id VARCHAR(36) NOT NULL, ' +
      'production_sector_id VARCHAR(36) NOT NULL REFERENCES production_sectors(id), ' + Common + ', ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id), ' +
      'FOREIGN KEY (category_id, company_id) REFERENCES categories(id, company_id))',
    StampTrigger('sector_categories'),
    'CREATE UNIQUE INDEX ux_sector_categories_category ON sector_categories COMPUTED BY ' +
      '(IIF(active = 1, establishment_id || ''|'' || category_id, NULL))',
    // Fila de impressão: o servidor monta o texto; o Desktop imprime e informa o resultado.
    'CREATE SEQUENCE seq_print_jobs',
    'CREATE TABLE print_jobs (' + IdColumn + ', rowid INTEGER NOT NULL UNIQUE, ' +
      'company_id VARCHAR(36) NOT NULL, establishment_id VARCHAR(36) NOT NULL, ' +
      'order_id VARCHAR(36) NOT NULL REFERENCES orders(id), ' +
      'kind VARCHAR(12) NOT NULL CHECK (kind IN (''production'',''bill'',''receipt'')), ' +
      'origin VARCHAR(6) NOT NULL CHECK (origin IN (''auto'',''manual'')), ' +
      'status VARCHAR(8) DEFAULT ''pending'' NOT NULL CHECK (status IN (''pending'',''printed'',''failed'')), ' +
      'reprint SMALLINT DEFAULT 0 NOT NULL CHECK (reprint IN (0,1)), ' +
      'reprint_of VARCHAR(36) REFERENCES print_jobs(id), ' +
      'production_sector_id VARCHAR(36) REFERENCES production_sectors(id), ' +
      'sector_name VARCHAR(60), paper_columns INTEGER DEFAULT 48 NOT NULL, ' +
      'content BLOB SUB_TYPE TEXT CHARACTER SET UTF8 NOT NULL, ' +
      'attempts INTEGER DEFAULT 0 NOT NULL, last_error VARCHAR(250), ' +
      'created_by VARCHAR(36) NOT NULL REFERENCES users(id), created_at VARCHAR(24) NOT NULL, ' +
      'printed_by VARCHAR(36) REFERENCES users(id), printed_at VARCHAR(24), ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id))',
    StampTrigger('print_jobs', False, True),
    'CREATE INDEX ix_print_jobs_queue ON print_jobs (establishment_id, status, rowid)',
    'CREATE INDEX ix_print_jobs_order ON print_jobs (order_id, rowid)',
    'INSERT INTO permissions(code, scope_kind) VALUES (''production_sectors.read'', ''establishment'')',
    'INSERT INTO permissions(code, scope_kind) VALUES (''production_sectors.write'', ''establishment'')',
    'INSERT INTO permissions(code, scope_kind) VALUES (''print_jobs.read'', ''establishment'')',
    'INSERT INTO permissions(code, scope_kind) VALUES (''print_jobs.write'', ''establishment'')',
    GrantToInstallationRole(['production_sectors.read', 'production_sectors.write', 'print_jobs.read',
      'print_jobs.write'])];
end;

function Migration015: TArray<string>;
begin
  Result := [
    // Correção: a 001 convertia o instante UTC para TIMESTAMP sem fuso, o que o Firebird devolve
    // na hora local da sessão; o created_at dos gatilhos saía com a hora local e o sufixo Z.
    // O texto do TIMESTAMP WITH TIME ZONE já em UTC ('AAAA-MM-DD hh:mm:ss.ssss UTC') não converte.
    'ALTER FUNCTION utc_now RETURNS VARCHAR(24) AS BEGIN RETURN REPLACE(SUBSTRING(CAST(' +
      'CURRENT_TIMESTAMP AT TIME ZONE ''UTC'' AS VARCHAR(50)) FROM 1 FOR 23), '' '', ''T'') || ''Z''; END'];
end;

function Migration016: TArray<string>;
begin
  Result := [
    // Fase 7: senha do pedido (chamada no balcão e na retirada), sequência diária por filial no
    // mesmo contador do número do pedido; o atendente pode trocar por outra (ex.: número do pager).
    'ALTER TABLE order_counters ADD last_call INTEGER DEFAULT 0 NOT NULL',
    'ALTER TABLE orders ADD call_number VARCHAR(10)',
    // "Conferir e rachar": itens quitados por cada pagamento (quantidade e parte do valor).
    'CREATE TABLE payment_items (' + IdColumn + ', payment_id VARCHAR(36) NOT NULL REFERENCES order_payments(id), ' +
      'order_item_id VARCHAR(36) NOT NULL REFERENCES order_items(id), ' +
      'quantity INTEGER NOT NULL CHECK (quantity BETWEEN 1 AND 9999), ' +
      'amount_cents BIGINT NOT NULL CHECK (amount_cents >= 0))',
    'CREATE INDEX ix_payment_items_item ON payment_items (order_item_id)',
    'CREATE INDEX ix_payment_items_payment ON payment_items (payment_id)'];
end;

function Migration018: TArray<string>;
begin
  Result := [
    // Fase 9.2: terminal de autoatendimento (tablet fixo) vinculado a uma mesa cadastrada.
    'CREATE TABLE table_terminals (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, ' +
      'establishment_id VARCHAR(36) NOT NULL, table_id VARCHAR(36) NOT NULL REFERENCES dining_tables(id), ' +
      'name VARCHAR(60) NOT NULL CHECK (CHAR_LENGTH(TRIM(name)) BETWEEN 1 AND 60), ' +
      'last_seen_at VARCHAR(24), ' + Common + ', ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id))',
    StampTrigger('table_terminals'),
    // Regra inicial aprovada: um terminal ativo por mesa.
    'CREATE UNIQUE INDEX ux_table_terminals_table ON table_terminals COMPUTED BY (IIF(active = 1, table_id, NULL))',
    'CREATE UNIQUE INDEX ux_table_terminals_name ON table_terminals COMPUTED BY ' +
      '(establishment_id || ''|'' || LOWER(name))',
    // Credencial do aparelho: só o SHA-256 do segredo do cookie; revogável individualmente.
    'CREATE TABLE table_terminal_credentials (' + IdColumn + ', ' +
      'terminal_id VARCHAR(36) NOT NULL REFERENCES table_terminals(id), ' +
      'secret_hash VARCHAR(64) NOT NULL UNIQUE CHECK (secret_hash SIMILAR TO ''[0-9a-f]{64}''), ' +
      'created_at VARCHAR(24) NOT NULL, revoked_at VARCHAR(24), revoked_by VARCHAR(36) REFERENCES users(id), ' +
      'revoke_reason VARCHAR(20))',
    'CREATE UNIQUE INDEX ux_terminal_credentials_active ON table_terminal_credentials COMPUTED BY ' +
      '(IIF(revoked_at IS NULL, terminal_id, NULL))',
    // Código de pareamento: uso único, com validade; só o hash é guardado.
    'CREATE TABLE table_terminal_pairing_codes (' + IdColumn + ', ' +
      'terminal_id VARCHAR(36) NOT NULL REFERENCES table_terminals(id), ' +
      'code_hash VARCHAR(64) NOT NULL CHECK (code_hash SIMILAR TO ''[0-9a-f]{64}''), ' +
      'expires_at VARCHAR(24) NOT NULL, consumed_at VARCHAR(24), cancelled_at VARCHAR(24), ' +
      'created_by VARCHAR(36) NOT NULL REFERENCES users(id), created_at VARCHAR(24) NOT NULL)',
    'CREATE INDEX ix_pairing_codes_hash ON table_terminal_pairing_codes (code_hash)',
    'CREATE INDEX ix_pairing_codes_terminal ON table_terminal_pairing_codes (terminal_id)',
    'INSERT INTO permissions(code, scope_kind) VALUES (''terminals.read'', ''establishment'')',
    'INSERT INTO permissions(code, scope_kind) VALUES (''terminals.write'', ''establishment'')',
    GrantToInstallationRole(['terminals.read', 'terminals.write'])];
end;

function Migration021: TArray<string>;
begin
  Result := [
    // Autoatendimento: com 1, o primeiro envio do tablet abre a comanda da mesa (sem funcionário).
    // Com 0, vale a regra anterior: só o funcionário abre a mesa (CM-01/02).
    'ALTER TABLE establishments ADD tablet_self_open SMALLINT DEFAULT 1 NOT NULL ' +
      'CHECK (tablet_self_open IN (0,1))'];
end;

function Migration022: TArray<string>;
begin
  Result := [
    // Fase 9.7: o terminal é um aparelho da filial, sem mesa fixa obrigatória. Terminais antigos
    // mantêm a mesa (modo legado) até o administrador limpar o campo; a credencial não é revogada
    // pela migração.
    'ALTER TABLE table_terminals ALTER COLUMN table_id DROP NOT NULL',
    // Código curto impresso da mesa, digitado pelo garçom no tablet. Só o SHA-256; gerar outro
    // substitui o anterior e o valor só aparece na resposta da geração.
    'ALTER TABLE dining_tables ADD access_code_hash VARCHAR(64)',
    'ALTER TABLE dining_tables ADD access_code_created_at VARCHAR(24)',
    'CREATE UNIQUE INDEX ux_tables_access_code ON dining_tables(access_code_hash)',
    // PIN individual do funcionário: lookup por SHA-256 (busca) e verificação por Argon2id (hash).
    'ALTER TABLE users ADD pin_lookup VARCHAR(64)',
    'ALTER TABLE users ADD pin_hash VARCHAR(255)',
    'ALTER TABLE users ADD pin_created_at VARCHAR(24)',
    'CREATE UNIQUE INDEX ux_users_pin_lookup ON users(pin_lookup)',
    'ALTER TABLE users ADD CONSTRAINT ck_users_pin_hash CHECK ' +
      '(pin_hash IS NULL OR pin_hash LIKE ''$argon2id$v=19$%'')',
    // Sessão temporária de atendimento: quem (funcionário), onde (terminal e mesa) e qual comanda.
    // O término é liberado ao pagar/encerrar (a consulta confirma a comanda) ou por troca autorizada.
    'CREATE TABLE table_attendance_sessions (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, ' +
      'establishment_id VARCHAR(36) NOT NULL, terminal_id VARCHAR(36) NOT NULL REFERENCES table_terminals(id), ' +
      'order_id VARCHAR(36) NOT NULL REFERENCES orders(id), table_id VARCHAR(36) NOT NULL REFERENCES dining_tables(id), ' +
      'employee_id VARCHAR(36) NOT NULL REFERENCES users(id), opened_at VARCHAR(24) NOT NULL, ' +
      'ended_at VARCHAR(24), end_reason VARCHAR(20), ' +
      'version INTEGER DEFAULT 1 NOT NULL CHECK (version >= 1), ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id))',
    // Um atendimento ativo por terminal: o aparelho está em uma mesa de cada vez.
    'CREATE UNIQUE INDEX ux_attendance_sessions_terminal ON table_attendance_sessions COMPUTED BY ' +
      '(IIF(ended_at IS NULL, terminal_id, NULL))',
    'CREATE INDEX ix_attendance_sessions_order ON table_attendance_sessions (order_id)'];
end;

function Migration024: TArray<string>;
begin
  Result := [
    // Fase D: produção por item/estação, separada do estado comercial. O produto declara se
    // exige preparo; o setor continua vindo do mapeamento categoria -> setor já existente.
    'ALTER TABLE products ADD requires_preparation SMALLINT DEFAULT 0 NOT NULL ' +
      'CHECK (requires_preparation IN (0,1))',
    'UPDATE products p SET requires_preparation = 1 WHERE EXISTS ' +
      '(SELECT 1 FROM sector_categories sc WHERE sc.category_id = p.category_id)',
    // Limites configuráveis por setor; os valores abaixo são apenas a carga inicial.
    'ALTER TABLE production_sectors ADD attention_minutes INTEGER DEFAULT 15 NOT NULL ' +
      'CHECK (attention_minutes BETWEEN 1 AND 1440)',
    'ALTER TABLE production_sectors ADD critical_minutes INTEGER DEFAULT 25 NOT NULL ' +
      'CHECK (critical_minutes BETWEEN 1 AND 1440)',
    'ALTER TABLE production_sectors ADD CONSTRAINT ck_production_sector_limits ' +
      'CHECK (critical_minutes > attention_minutes)',
    'UPDATE production_sectors SET attention_minutes = 3, critical_minutes = 7 ' +
      'WHERE LOWER(name) LIKE ''%bar%''',
    'UPDATE production_sectors SET attention_minutes = 3, critical_minutes = 5 ' +
      'WHERE LOWER(name) LIKE ''%bebida%''',
    'UPDATE production_sectors SET attention_minutes = 5, critical_minutes = 10 ' +
      'WHERE LOWER(name) LIKE ''%sobremesa%''',
    'CREATE TABLE production_items (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, ' +
      'establishment_id VARCHAR(36) NOT NULL, order_id VARCHAR(36) NOT NULL REFERENCES orders(id), ' +
      'order_item_id VARCHAR(36) NOT NULL REFERENCES order_items(id), ' +
      'production_sector_id VARCHAR(36) REFERENCES production_sectors(id), ' +
      'status VARCHAR(12) DEFAULT ''waiting'' NOT NULL ' +
      'CHECK (status IN (''waiting'',''preparing'',''ready'',''delivered'',''cancelled'')), ' +
      'quantity INTEGER NOT NULL CHECK (quantity BETWEEN 1 AND 9999), ' +
      'delivered_quantity INTEGER DEFAULT 0 NOT NULL CHECK (delivered_quantity >= 0), ' +
      'sector_missing SMALLINT DEFAULT 0 NOT NULL CHECK (sector_missing IN (0,1)), ' +
      'direct_delivery SMALLINT DEFAULT 0 NOT NULL CHECK (direct_delivery IN (0,1)), ' +
      'cancel_request_status VARCHAR(10) DEFAULT ''none'' NOT NULL ' +
      'CHECK (cancel_request_status IN (''none'',''pending'',''authorized'',''denied'')), ' +
      'cancel_requested_by VARCHAR(36) REFERENCES users(id), cancel_requested_at VARCHAR(24), ' +
      'cancel_reason VARCHAR(255), cancel_authorized_by VARCHAR(36) REFERENCES users(id), ' +
      'cancel_authorized_at VARCHAR(24), cancel_denied_by VARCHAR(36) REFERENCES users(id), ' +
      'cancel_denied_at VARCHAR(24), cancel_denied_reason VARCHAR(255), ' +
      'started_at VARCHAR(24), ready_at VARCHAR(24), delivered_at VARCHAR(24), cancelled_at VARCHAR(24), ' +
      'version INTEGER DEFAULT 1 NOT NULL CHECK (version BETWEEN 1 AND 2147483647), ' + Stamps + ', ' +
      'CHECK (delivered_quantity <= quantity), ' +
      'CONSTRAINT uq_production_order_item UNIQUE (order_item_id), ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id))',
    StampTrigger('production_items'),
    'CREATE INDEX ix_production_board ON production_items (establishment_id, status, production_sector_id, order_id)',
    'CREATE INDEX ix_production_order ON production_items (order_id)',
    'CREATE TABLE production_events (' + IdColumn + ', seq BIGINT GENERATED BY DEFAULT AS IDENTITY NOT NULL, company_id VARCHAR(36) NOT NULL, ' +
      'establishment_id VARCHAR(36) NOT NULL, order_id VARCHAR(36) NOT NULL REFERENCES orders(id), ' +
      'order_item_id VARCHAR(36) NOT NULL REFERENCES order_items(id), ' +
      'production_item_id VARCHAR(36) NOT NULL REFERENCES production_items(id), ' +
      'production_sector_id VARCHAR(36) REFERENCES production_sectors(id), ' +
      'event_type VARCHAR(24) NOT NULL, from_status VARCHAR(12), to_status VARCHAR(12), ' +
      'quantity INTEGER NOT NULL CHECK (quantity BETWEEN 1 AND 9999), waste_quantity INTEGER DEFAULT 0 NOT NULL ' +
      'CHECK (waste_quantity >= 0), ' +
      'actor_id VARCHAR(36) REFERENCES users(id), terminal VARCHAR(80), reason VARCHAR(255), ' +
      'occurred_at VARCHAR(24) NOT NULL, request_id VARCHAR(64), ' + Stamps + ', ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id))',
    StampTrigger('production_events'),
    'CREATE INDEX ix_production_events_item ON production_events (production_item_id, occurred_at)',
    'CREATE INDEX ix_production_events_order ON production_events (order_id, occurred_at)',
    'INSERT INTO permissions(code, scope_kind) VALUES (''production.read'', ''establishment'')',
    'INSERT INTO permissions(code, scope_kind) VALUES (''production.start'', ''establishment'')',
    'INSERT INTO permissions(code, scope_kind) VALUES (''production.complete'', ''establishment'')',
    'INSERT INTO permissions(code, scope_kind) VALUES (''production.cancel.request'', ''establishment'')',
    'INSERT INTO permissions(code, scope_kind) VALUES (''production.cancel.authorize'', ''establishment'')',
    'INSERT INTO permissions(code, scope_kind) VALUES (''production.delivery.confirm'', ''establishment'')',
    'INSERT INTO permissions(code, scope_kind) VALUES (''production.configure'', ''establishment'')',
    GrantToInstallationRole(['production.read', 'production.start', 'production.complete',
      'production.cancel.request', 'production.cancel.authorize', 'production.delivery.confirm',
      'production.configure'])];
end;

function Migration025: TArray<string>;
begin
  Result := [
    // Fase E: o cancelamento autorizado no KDS é de produção, mas precisa de regularização
    // comercial explícita. A comanda não pode ser fechada enquanto houver pendência.
    'ALTER TABLE production_items ADD commercial_resolution VARCHAR(12) DEFAULT ''none'' NOT NULL ' +
      'CHECK (commercial_resolution IN (''none'',''pending'',''cancelled'',''kept''))',
    'ALTER TABLE production_items ADD commercial_resolved_by VARCHAR(36) REFERENCES users(id)',
    'ALTER TABLE production_items ADD commercial_resolved_at VARCHAR(24)',
    'ALTER TABLE production_items ADD commercial_resolution_reason VARCHAR(255)',
    // Cancelados antes desta migração e ainda cobrados entram como pendência; itens já
    // cancelados comercialmente não precisam de nova regularização.
    'UPDATE production_items pi SET commercial_resolution = ''pending'' WHERE pi.status = ''cancelled'' ' +
      'AND EXISTS (SELECT 1 FROM order_items oi WHERE oi.id = pi.order_item_id AND oi.status <> ''cancelled'')',
    'CREATE INDEX ix_production_commercial_pending ON production_items (order_id, commercial_resolution)'];
end;

function Migration026: TArray<string>;
begin
  Result := [
    // Fase F: o painel usa o mesmo cadastro/pareamento dos terminais, com tipo próprio.
    'ALTER TABLE table_terminals ADD kind VARCHAR(8) DEFAULT ''tablet'' NOT NULL ' +
      'CHECK (kind IN (''tablet'',''display''))',
    'CREATE INDEX ix_table_terminals_kind ON table_terminals (establishment_id, kind, active)',
    // Configuração pública por filial. A ausência de linha usa os padrões da projeção.
    'CREATE TABLE public_panel_settings (' +
      'establishment_id VARCHAR(36) NOT NULL PRIMARY KEY REFERENCES establishments(id), ' +
      'company_id VARCHAR(36) NOT NULL, display_name VARCHAR(80), ' +
      'mode VARCHAR(10) DEFAULT ''pickup'' NOT NULL CHECK (mode IN (''pickup'',''tracking'')), ' +
      'show_counter SMALLINT DEFAULT 1 NOT NULL CHECK (show_counter IN (0,1)), ' +
      'show_pickup SMALLINT DEFAULT 1 NOT NULL CHECK (show_pickup IN (0,1)), ' +
      'show_delivery SMALLINT DEFAULT 1 NOT NULL CHECK (show_delivery IN (0,1)), ' +
      'refresh_seconds INTEGER DEFAULT 4 NOT NULL CHECK (refresh_seconds BETWEEN 2 AND 60), ' +
      'highlight_seconds INTEGER DEFAULT 15 NOT NULL CHECK (highlight_seconds BETWEEN 0 AND 300), ' +
      'remain_seconds INTEGER DEFAULT 30 NOT NULL CHECK (remain_seconds BETWEEN 0 AND 600), ' +
      'credential_days INTEGER DEFAULT 90 NOT NULL CHECK (credential_days BETWEEN 1 AND 365), ' +
      'tracking_after_hours INTEGER DEFAULT 24 NOT NULL CHECK (tracking_after_hours BETWEEN 1 AND 168), ' +
      'tracking_absolute_hours INTEGER DEFAULT 168 NOT NULL ' +
      'CHECK (tracking_absolute_hours BETWEEN 1 AND 720), ' +
      'audio_enabled SMALLINT DEFAULT 0 NOT NULL CHECK (audio_enabled IN (0,1)), ' +
      'theme VARCHAR(5) DEFAULT ''dark'' NOT NULL CHECK (theme IN (''light'',''dark'')), ' +
      'institutional_message VARCHAR(160), updated_at VARCHAR(24) NOT NULL, ' +
      'version INTEGER DEFAULT 1 NOT NULL CHECK (version BETWEEN 1 AND 2147483647), ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id))',
    // Rastreamento individual: token opaco de 256 bits; só o SHA-256 é guardado.
    'CREATE TABLE order_tracking_tokens (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, ' +
      'establishment_id VARCHAR(36) NOT NULL, order_id VARCHAR(36) NOT NULL REFERENCES orders(id), ' +
      'token_hash VARCHAR(64) NOT NULL UNIQUE CHECK (token_hash SIMILAR TO ''[0-9a-f]{64}''), ' +
      'created_by VARCHAR(36) REFERENCES users(id), created_at VARCHAR(24) NOT NULL, ' +
      'expires_at VARCHAR(24) NOT NULL, revoked_at VARCHAR(24), ' +
      'revoked_by VARCHAR(36) REFERENCES users(id), revoke_reason VARCHAR(20), last_used_at VARCHAR(24), ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id))',
    'CREATE INDEX ix_tracking_tokens_order ON order_tracking_tokens (order_id, revoked_at)'];
end;

function Migration027: TArray<string>;
begin
  Result := [
    // Fase G: comprovante não fiscal de acompanhamento na mesma fila (sem tocar no XML/NFC-e).
    'ALTER TABLE print_jobs DROP CONSTRAINT ck_print_jobs_kind',
    'ALTER TABLE print_jobs ADD CONSTRAINT ck_print_jobs_kind CHECK (kind IN ' +
      '(''production'',''bill'',''receipt'',''fiscal'',''tracking''))'];
end;

function Migration029: TArray<string>;
begin
  Result := [
    // Recuperação de senha/convite: e-mail do usuário (o login continua sendo o identificador).
    'ALTER TABLE users ADD email VARCHAR(160)',
    'CREATE INDEX ix_users_email ON users(email)'];
end;

function Migration028: TArray<string>;
begin
  Result := [
    // Fase H: validade absoluta da credencial do painel. Tablets legados permanecem sem prazo;
    // displays existentes recebem 90 dias a partir da atualização para não quebrar na hora.
    'ALTER TABLE table_terminal_credentials ADD expires_at VARCHAR(24)',
    // O token do comprovante não fica em texto puro no conteúdo do trabalho.
    'ALTER TABLE print_jobs ADD tracking_token_protected BLOB SUB_TYPE BINARY',
    'CREATE INDEX ix_terminal_credentials_expiry ON table_terminal_credentials (expires_at)',
    'UPDATE table_terminal_credentials c SET expires_at = ' +
      'SUBSTRING(REPLACE(CAST(DATEADD(DAY, 90, CURRENT_TIMESTAMP AT TIME ZONE ''UTC'') ' +
      'AS VARCHAR(64)), '' '', ''T'') FROM 1 FOR 19) || ''Z'' ' +
      'WHERE c.revoked_at IS NULL AND EXISTS (SELECT 1 FROM table_terminals t ' +
      'WHERE t.id = c.terminal_id AND t.kind = ''display'')',
    // Permissões separadas do rastreio; não são herdadas de orders.read.
    'INSERT INTO permissions(code, scope_kind) VALUES (''tracking.issue'', ''establishment'')',
    'INSERT INTO permissions(code, scope_kind) VALUES (''tracking.revoke'', ''establishment'')',
    GrantToInstallationRole(['tracking.issue', 'tracking.revoke'])];
end;

function Migration023: TArray<string>;
begin
  Result := [
    // Fase 9.9: PIN do garçom com busca por HMAC (segredo local protegido) e Argon2id para a
    // verificação. pin_lookup (SHA-256) permanece apenas para os PINs legados: na primeira
    // apresentação válida o servidor grava o HMAC e limpa o lookup antigo (migração autenticada).
    'ALTER TABLE users ADD pin_hmac VARCHAR(64)',
    'ALTER TABLE users ADD pin_hmac_created_at VARCHAR(24)',
    'CREATE UNIQUE INDEX ux_users_pin_hmac ON users(pin_hmac)',
    // Terminal móvel (Fase 9.9): nome sugerido pelo aparelho, apelido administrativo opcional e
    // metadados mínimos informados no pareamento. A mesa deixa de fazer parte do cadastro: a mesa
    // efetiva vem sempre da sessão de atendimento iniciada pelo garçom.
    'ALTER TABLE table_terminals ADD nickname VARCHAR(60)',
    'ALTER TABLE table_terminals ADD auto_name SMALLINT DEFAULT 1 NOT NULL ' +
      'CHECK (auto_name IN (0,1))',
    'ALTER TABLE table_terminals ADD device_platform VARCHAR(40)',
    'ALTER TABLE table_terminals ADD device_model VARCHAR(80)',
    // CPF opcional na abertura do atendimento: registra que o consumidor optou por não se
    // identificar, para não repetir a pergunta no recarregamento. O cliente associado fica em
    // orders.customer_id (Fase 3), nunca em URL, log ou armazenamento do tablet.
    'ALTER TABLE table_attendance_sessions ADD customer_skipped_at VARCHAR(24)'];
end;

function Migration020: TArray<string>;
begin
  Result := [
    // Fase 9.5: chamados da mesa feitos pelo tablet (garçom, conta, ajuda). Um chamado aberto
    // (pendente ou visto) por tipo e por mesa; o funcionário confirma e resolve no Desktop.
    // seq: ordem de chegada (created_at tem resolução de segundos).
    'CREATE TABLE service_requests (' + IdColumn + ', seq BIGINT GENERATED BY DEFAULT AS IDENTITY NOT NULL, ' +
      'company_id VARCHAR(36) NOT NULL, ' +
      'establishment_id VARCHAR(36) NOT NULL, table_id VARCHAR(36) NOT NULL REFERENCES dining_tables(id), ' +
      'terminal_id VARCHAR(36) NOT NULL REFERENCES table_terminals(id), order_id VARCHAR(36) REFERENCES orders(id), ' +
      'kind VARCHAR(8) NOT NULL CHECK (kind IN (''waiter'',''bill'',''help'')), ' +
      'status VARCHAR(12) DEFAULT ''pending'' NOT NULL ' +
      'CHECK (status IN (''pending'',''acknowledged'',''resolved'',''cancelled'')), ' +
      'created_at VARCHAR(24) NOT NULL, acknowledged_at VARCHAR(24), acknowledged_by VARCHAR(36) REFERENCES users(id), ' +
      'resolved_at VARCHAR(24), resolved_by VARCHAR(36) REFERENCES users(id), cancelled_at VARCHAR(24), ' +
      'version INTEGER DEFAULT 1 NOT NULL CHECK (version >= 1), ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id))',
    'CREATE UNIQUE INDEX ux_service_requests_open ON service_requests COMPUTED BY ' +
      '(IIF(status IN (''pending'',''acknowledged''), table_id || ''|'' || kind, NULL))',
    'CREATE INDEX ix_service_requests_status ON service_requests (establishment_id, status)',
    'INSERT INTO permissions(code, scope_kind) VALUES (''service_requests.read'', ''establishment'')',
    'INSERT INTO permissions(code, scope_kind) VALUES (''service_requests.write'', ''establishment'')',
    GrantToInstallationRole(['service_requests.read', 'service_requests.write'])];
end;

function Migration019: TArray<string>;
begin
  Result := [
    // Fase 9.4: envio de pedidos pelo tablet. Cada envio é uma submissão idempotente (chave do
    // terminal) sobre a comanda aberta da mesa; os itens entram na mesma comanda do Desktop.
    'CREATE TABLE tablet_order_submissions (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, ' +
      'establishment_id VARCHAR(36) NOT NULL, terminal_id VARCHAR(36) NOT NULL REFERENCES table_terminals(id), ' +
      'order_id VARCHAR(36) NOT NULL REFERENCES orders(id), idempotency_key VARCHAR(64) NOT NULL, ' +
      'content_hash VARCHAR(64) NOT NULL CHECK (content_hash SIMILAR TO ''[0-9a-f]{64}''), ' +
      'item_count INTEGER NOT NULL CHECK (item_count >= 1), total_cents BIGINT NOT NULL CHECK (total_cents >= 0), ' +
      'created_at VARCHAR(24) NOT NULL, ' +
      'CONSTRAINT uq_tablet_submissions_key UNIQUE (terminal_id, idempotency_key), ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id))',
    'CREATE INDEX ix_tablet_submissions_order ON tablet_order_submissions (order_id)',
    // Origem do item (auditoria e exibição no Desktop): funcionário ou tablet (com a submissão).
    'ALTER TABLE order_items ADD origin VARCHAR(8) DEFAULT ''staff'' NOT NULL ' +
      'CHECK (origin IN (''staff'',''tablet''))',
    'ALTER TABLE order_items ADD submission_id VARCHAR(36) REFERENCES tablet_order_submissions(id)',
    'CREATE INDEX ix_order_items_submission ON order_items (submission_id)',
    // A comanda de produção do tablet não tem usuário: registra o terminal.
    'ALTER TABLE print_jobs ALTER created_by DROP NOT NULL',
    'ALTER TABLE print_jobs ADD terminal_id VARCHAR(36) REFERENCES table_terminals(id)',
    'ALTER TABLE print_jobs ADD CONSTRAINT ck_print_jobs_author CHECK (created_by IS NOT NULL OR terminal_id IS NOT NULL)'];
end;

function Migration017: TArray<string>;
begin
  Result := [
    // Fase 8: dados da NFC-e para o DANFE e o controle de retransmissão e contingência.
    'ALTER TABLE fiscal_documents ADD qr_code VARCHAR(1000)',
    'ALTER TABLE fiscal_documents ADD consult_url VARCHAR(255)',
    'ALTER TABLE fiscal_documents ADD contingency_at VARCHAR(24)',
    'ALTER TABLE fiscal_documents ADD contingency_reason VARCHAR(255)',
    'ALTER TABLE fiscal_documents ADD last_attempt_at VARCHAR(24)',
    // Uma nota válida por pedido (a denegada consumiu o número e libera o pedido).
    'CREATE UNIQUE INDEX ux_fiscal_documents_order ON fiscal_documents COMPUTED BY ' +
      '(IIF(status <> ''denied'' AND order_id IS NOT NULL, order_id, NULL))',
    // DANFE NFC-e na fila de impressão: o CHECK sem nome da 014 é localizado pelo texto e trocado.
    'EXECUTE BLOCK AS DECLARE n VARCHAR(63); BEGIN n = (SELECT FIRST 1 TRIM(rc.RDB$CONSTRAINT_NAME) ' +
      'FROM RDB$RELATION_CONSTRAINTS rc JOIN RDB$CHECK_CONSTRAINTS cc ON cc.RDB$CONSTRAINT_NAME = ' +
      'rc.RDB$CONSTRAINT_NAME JOIN RDB$TRIGGERS t ON t.RDB$TRIGGER_NAME = cc.RDB$TRIGGER_NAME ' +
      'WHERE rc.RDB$RELATION_NAME = ''PRINT_JOBS'' AND rc.RDB$CONSTRAINT_TYPE = ''CHECK'' ' +
      'AND t.RDB$TRIGGER_SOURCE CONTAINING ''production''); ' +
      'IF (n IS NOT NULL) THEN EXECUTE STATEMENT ''ALTER TABLE print_jobs DROP CONSTRAINT '' || n; END',
    'ALTER TABLE print_jobs ADD CONSTRAINT ck_print_jobs_kind CHECK (kind IN ' +
      '(''production'',''bill'',''receipt'',''fiscal''))',
    // O DANFE (kind fiscal) é impresso pelo Desktop a partir do XML da nota (ACBr + Fortes).
    'ALTER TABLE print_jobs ADD fiscal_document_id VARCHAR(36) REFERENCES fiscal_documents(id)',
    // Logotipo da empresa no DANFE (PNG, JPEG ou BMP, até 512 KB).
    'CREATE TABLE company_logos (company_id VARCHAR(36) NOT NULL PRIMARY KEY REFERENCES companies(id), ' +
      'media_type VARCHAR(20) NOT NULL CHECK (media_type IN (''image/png'',''image/jpeg'',''image/bmp'')), ' +
      'content BLOB SUB_TYPE BINARY NOT NULL, updated_by VARCHAR(36) NOT NULL REFERENCES users(id), ' +
      'updated_at VARCHAR(24) NOT NULL)'];
end;

function Migration030: TArray<string>;
begin
  Result := [
    // Domínio de estoque (docs/architecture/inventory-domain.md). Quantidades em milésimos
    // da unidade base (*_milli, BIGINT) e custos em centavos por unidade base (BIGINT):
    // nenhum ponto flutuante. Escopo sempre por filial.
    'CREATE TABLE stock_warehouses (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, ' +
      'establishment_id VARCHAR(36) NOT NULL, ' +
      'code VARCHAR(20) NOT NULL CHECK (CHAR_LENGTH(TRIM(code)) BETWEEN 1 AND 20), ' +
      'name VARCHAR(80) NOT NULL CHECK (CHAR_LENGTH(TRIM(name)) BETWEEN 1 AND 80), ' +
      'is_default SMALLINT DEFAULT 0 NOT NULL CHECK (is_default IN (0,1)), ' + Common + ', ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id), ' +
      'CONSTRAINT uq_stock_warehouses_establishment UNIQUE (id, establishment_id))',
    StampTrigger('stock_warehouses'),
    'CREATE UNIQUE INDEX ux_stock_warehouses_code ON stock_warehouses COMPUTED BY ' +
      '(establishment_id || ''|'' || LOWER(code))',
    'CREATE UNIQUE INDEX ux_stock_warehouses_default ON stock_warehouses COMPUTED BY ' +
      '(IIF(is_default = 1 AND active = 1, establishment_id, NULL))',
    // Política por produto/filial: NONE (padrão do legado), DIRECT, RECIPE ou BATCH.
    'CREATE TABLE stock_policies (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, ' +
      'establishment_id VARCHAR(36) NOT NULL, product_id VARCHAR(36) NOT NULL, ' +
      'mode VARCHAR(8) DEFAULT ''none'' NOT NULL ' +
      'CHECK (mode IN (''none'',''direct'',''recipe'',''batch'')), ' +
      'base_unit_id VARCHAR(36) NOT NULL, ' +
      'minimum_milli BIGINT DEFAULT 0 NOT NULL CHECK (minimum_milli >= 0), ' +
      'allow_negative SMALLINT DEFAULT 0 NOT NULL CHECK (allow_negative IN (0,1)), ' + Common + ', ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id), ' +
      'FOREIGN KEY (product_id, company_id) REFERENCES products(id, company_id), ' +
      'FOREIGN KEY (base_unit_id, company_id) REFERENCES units(id, company_id), ' +
      'CONSTRAINT uq_stock_policies_product UNIQUE (establishment_id, product_id))',
    StampTrigger('stock_policies'),
    // Conversão da unidade comercial para a unidade base, com fator positivo e snapshot na entrada.
    'CREATE TABLE stock_conversions (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, ' +
      'establishment_id VARCHAR(36) NOT NULL, product_id VARCHAR(36) NOT NULL, ' +
      'unit_id VARCHAR(36) NOT NULL, ' +
      'factor_milli BIGINT NOT NULL CHECK (factor_milli > 0 AND factor_milli <= 1000000000), ' +
      Common + ', ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id), ' +
      'FOREIGN KEY (product_id, company_id) REFERENCES products(id, company_id), ' +
      'FOREIGN KEY (unit_id, company_id) REFERENCES units(id, company_id), ' +
      'CONSTRAINT uq_stock_conversions UNIQUE (establishment_id, product_id, unit_id))',
    StampTrigger('stock_conversions'),
    // Saldo: projeção transacional do razão por depósito/produto.
    'CREATE TABLE stock_balances (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, ' +
      'establishment_id VARCHAR(36) NOT NULL, warehouse_id VARCHAR(36) NOT NULL, ' +
      'product_id VARCHAR(36) NOT NULL, ' +
      'quantity_milli BIGINT DEFAULT 0 NOT NULL, ' +
      'reserved_milli BIGINT DEFAULT 0 NOT NULL CHECK (reserved_milli >= 0), ' +
      'cost_cents BIGINT DEFAULT 0 NOT NULL CHECK (cost_cents >= 0), ' +
      'version INTEGER DEFAULT 1 NOT NULL CHECK (version BETWEEN 1 AND 2147483647), ' + Stamps + ', ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id), ' +
      'FOREIGN KEY (warehouse_id, establishment_id) REFERENCES stock_warehouses(id, establishment_id), ' +
      'FOREIGN KEY (product_id, company_id) REFERENCES products(id, company_id), ' +
      'CONSTRAINT uq_stock_balances UNIQUE (warehouse_id, product_id))',
    StampTrigger('stock_balances'),
    // Razão imutável. Estorno é um novo movimento compensatório, nunca edição.
    'CREATE TABLE stock_movements (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, ' +
      'establishment_id VARCHAR(36) NOT NULL, warehouse_id VARCHAR(36) NOT NULL, ' +
      'product_id VARCHAR(36) NOT NULL, ' +
      'kind VARCHAR(20) NOT NULL CHECK (kind IN (''receipt'',''issue'',''transfer_out'',''transfer_in'',' +
      '''count_adjust'',''production_in'',''production_out'',''sale'',''reversal'')), ' +
      'quantity_milli BIGINT NOT NULL CHECK (quantity_milli <> 0), ' +
      'unit_cost_cents BIGINT DEFAULT 0 NOT NULL CHECK (unit_cost_cents >= 0), ' +
      'balance_after_milli BIGINT NOT NULL, ' +
      'effective_at VARCHAR(24) NOT NULL, occurred_at VARCHAR(24) NOT NULL, ' +
      'actor_id VARCHAR(36) REFERENCES users(id), reason VARCHAR(255), ' +
      'origin_type VARCHAR(20), origin_id VARCHAR(36), origin_line_id VARCHAR(36), ' +
      'idempotency_key VARCHAR(80), ' +
      'reverses_movement_id VARCHAR(36) REFERENCES stock_movements(id), ' +
      'created_at VARCHAR(24) NOT NULL, ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id), ' +
      'FOREIGN KEY (warehouse_id, establishment_id) REFERENCES stock_warehouses(id, establishment_id), ' +
      'FOREIGN KEY (product_id, company_id) REFERENCES products(id, company_id))',
    StampTrigger('stock_movements', False),
    'CREATE INDEX ix_stock_movements_product ON stock_movements (establishment_id, product_id, occurred_at)',
    'CREATE INDEX ix_stock_movements_warehouse ON stock_movements (establishment_id, warehouse_id, occurred_at)',
    'CREATE UNIQUE INDEX ux_stock_movements_idempotency ON stock_movements COMPUTED BY ' +
      '(IIF(idempotency_key IS NULL, NULL, establishment_id || ''|'' || idempotency_key))',
    'CREATE UNIQUE INDEX ux_stock_movements_reversal ON stock_movements COMPUTED BY ' +
      '(IIF(reverses_movement_id IS NULL, NULL, reverses_movement_id))',
    'CREATE EXCEPTION stock_movement_immutable ''stock_movement_immutable''',
    'CREATE TRIGGER stock_movements_immutable FOR stock_movements ACTIVE BEFORE UPDATE OR DELETE AS BEGIN ' +
      'EXCEPTION stock_movement_immutable; END',
    // Documentos de entrada (manual agora; XML NF-e em versão seguinte).
    'CREATE TABLE stock_receipts (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, ' +
      'establishment_id VARCHAR(36) NOT NULL, warehouse_id VARCHAR(36) NOT NULL, ' +
      'supplier_name VARCHAR(160), document VARCHAR(60), nfe_key VARCHAR(44), ' +
      'status VARCHAR(12) DEFAULT ''confirmed'' NOT NULL CHECK (status IN (''draft'',''confirmed'')), ' +
      'total_cents BIGINT DEFAULT 0 NOT NULL CHECK (total_cents >= 0), ' +
      'idempotency_key VARCHAR(80), confirmed_at VARCHAR(24), ' +
      'actor_id VARCHAR(36) REFERENCES users(id), ' + Common + ', ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id), ' +
      'FOREIGN KEY (warehouse_id, establishment_id) REFERENCES stock_warehouses(id, establishment_id))',
    StampTrigger('stock_receipts'),
    'CREATE UNIQUE INDEX ux_stock_receipts_idempotency ON stock_receipts COMPUTED BY ' +
      '(IIF(idempotency_key IS NULL, NULL, establishment_id || ''|'' || idempotency_key))',
    'CREATE UNIQUE INDEX ux_stock_receipts_nfe ON stock_receipts COMPUTED BY ' +
      '(IIF(nfe_key IS NULL, NULL, establishment_id || ''|'' || nfe_key))',
    'CREATE TABLE stock_receipt_lines (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, ' +
      'establishment_id VARCHAR(36) NOT NULL, receipt_id VARCHAR(36) NOT NULL, ' +
      'product_id VARCHAR(36) NOT NULL, unit_id VARCHAR(36) NOT NULL, ' +
      'quantity_milli BIGINT NOT NULL CHECK (quantity_milli > 0), ' +
      'factor_milli BIGINT NOT NULL CHECK (factor_milli > 0), ' +
      'base_quantity_milli BIGINT NOT NULL CHECK (base_quantity_milli > 0), ' +
      'unit_cost_cents BIGINT DEFAULT 0 NOT NULL CHECK (unit_cost_cents >= 0), ' +
      'base_cost_cents BIGINT DEFAULT 0 NOT NULL CHECK (base_cost_cents >= 0), ' +
      'movement_id VARCHAR(36) REFERENCES stock_movements(id), ' +
      'created_at VARCHAR(24) NOT NULL, ' +
      'FOREIGN KEY (receipt_id) REFERENCES stock_receipts(id), ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id), ' +
      'FOREIGN KEY (product_id, company_id) REFERENCES products(id, company_id))',
    StampTrigger('stock_receipt_lines', False),
    'CREATE INDEX ix_stock_receipt_lines_receipt ON stock_receipt_lines (receipt_id)',
    // Transferência local: duas pernas na mesma transação.
    'CREATE TABLE stock_transfers (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, ' +
      'establishment_id VARCHAR(36) NOT NULL, ' +
      'from_warehouse_id VARCHAR(36) NOT NULL, to_warehouse_id VARCHAR(36) NOT NULL, ' +
      'status VARCHAR(12) DEFAULT ''confirmed'' NOT NULL CHECK (status IN (''draft'',''confirmed'')), ' +
      'reason VARCHAR(255), idempotency_key VARCHAR(80), occurred_at VARCHAR(24) NOT NULL, ' +
      'actor_id VARCHAR(36) REFERENCES users(id), ' + Common + ', ' +
      'CHECK (from_warehouse_id <> to_warehouse_id), ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id), ' +
      'FOREIGN KEY (from_warehouse_id, establishment_id) REFERENCES stock_warehouses(id, establishment_id), ' +
      'FOREIGN KEY (to_warehouse_id, establishment_id) REFERENCES stock_warehouses(id, establishment_id))',
    StampTrigger('stock_transfers'),
    'CREATE UNIQUE INDEX ux_stock_transfers_idempotency ON stock_transfers COMPUTED BY ' +
      '(IIF(idempotency_key IS NULL, NULL, establishment_id || ''|'' || idempotency_key))',
    'CREATE TABLE stock_transfer_lines (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, ' +
      'establishment_id VARCHAR(36) NOT NULL, transfer_id VARCHAR(36) NOT NULL, ' +
      'product_id VARCHAR(36) NOT NULL, ' +
      'quantity_milli BIGINT NOT NULL CHECK (quantity_milli > 0), ' +
      'movement_out_id VARCHAR(36) REFERENCES stock_movements(id), ' +
      'movement_in_id VARCHAR(36) REFERENCES stock_movements(id), ' +
      'created_at VARCHAR(24) NOT NULL, ' +
      'FOREIGN KEY (transfer_id) REFERENCES stock_transfers(id), ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id), ' +
      'FOREIGN KEY (product_id, company_id) REFERENCES products(id, company_id))',
    StampTrigger('stock_transfer_lines', False),
    'CREATE INDEX ix_stock_transfer_lines_transfer ON stock_transfer_lines (transfer_id)',
    // Ficha técnica versionada (ST07). O rendimento é em unidades base do produto acabado.
    'CREATE TABLE stock_recipes (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, ' +
      'establishment_id VARCHAR(36) NOT NULL, product_id VARCHAR(36) NOT NULL, ' +
      'name VARCHAR(80) NOT NULL CHECK (CHAR_LENGTH(TRIM(name)) BETWEEN 1 AND 80), ' +
      'yield_milli BIGINT DEFAULT 1000 NOT NULL CHECK (yield_milli > 0), ' +
      'notes VARCHAR(255), ' + Common + ', ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id), ' +
      'FOREIGN KEY (product_id, company_id) REFERENCES products(id, company_id), ' +
      'CONSTRAINT uq_stock_recipes_product UNIQUE (establishment_id, product_id))',
    StampTrigger('stock_recipes'),
    'CREATE TABLE stock_recipe_lines (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, ' +
      'establishment_id VARCHAR(36) NOT NULL, recipe_id VARCHAR(36) NOT NULL, ' +
      'component_product_id VARCHAR(36) NOT NULL, ' +
      'quantity_milli BIGINT NOT NULL CHECK (quantity_milli > 0), ' +
      'loss_milli BIGINT DEFAULT 0 NOT NULL CHECK (loss_milli >= 0), ' + Common + ', ' +
      'FOREIGN KEY (recipe_id) REFERENCES stock_recipes(id), ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id), ' +
      'FOREIGN KEY (component_product_id, company_id) REFERENCES products(id, company_id), ' +
      'CONSTRAINT uq_stock_recipe_lines UNIQUE (recipe_id, component_product_id))',
    StampTrigger('stock_recipe_lines'),
    'CREATE INDEX ix_stock_recipe_lines_recipe ON stock_recipe_lines (recipe_id)',
    'INSERT INTO permissions(code, scope_kind) VALUES (''stock.read'', ''establishment'')',
    'INSERT INTO permissions(code, scope_kind) VALUES (''stock.write'', ''establishment'')',
    'INSERT INTO permissions(code, scope_kind) VALUES (''stock.receive'', ''establishment'')',
    'INSERT INTO permissions(code, scope_kind) VALUES (''stock.adjust'', ''establishment'')',
    'INSERT INTO permissions(code, scope_kind) VALUES (''stock.transfer'', ''establishment'')',
    'INSERT INTO permissions(code, scope_kind) VALUES (''stock.cost'', ''establishment'')',
    'INSERT INTO permissions(code, scope_kind) VALUES (''stock.reverse'', ''establishment'')',
    'INSERT INTO permissions(code, scope_kind) VALUES (''stock.configure'', ''establishment'')',
    GrantToInstallationRole(['stock.read', 'stock.write', 'stock.receive', 'stock.adjust',
      'stock.transfer', 'stock.cost', 'stock.reverse', 'stock.configure'])];
end;

function Migration031: TArray<string>;
begin
  Result := [
    // Inventário/contagem (ST05): documento com as linhas conferidas contra o saldo. O ajuste
    // de cada diferença é um movimento 'count_adjust' do razão, gravado na mesma transação.
    'CREATE TABLE stock_counts (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, ' +
      'establishment_id VARCHAR(36) NOT NULL, warehouse_id VARCHAR(36) NOT NULL, ' +
      'notes VARCHAR(255), status VARCHAR(12) DEFAULT ''confirmed'' NOT NULL ' +
      'CHECK (status IN (''draft'',''confirmed'')), idempotency_key VARCHAR(80), ' +
      'confirmed_at VARCHAR(24) NOT NULL, actor_id VARCHAR(36) REFERENCES users(id), ' +
      Common + ', ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id), ' +
      'FOREIGN KEY (warehouse_id, establishment_id) REFERENCES stock_warehouses(id, establishment_id))',
    StampTrigger('stock_counts'),
    'CREATE UNIQUE INDEX ux_stock_counts_idempotency ON stock_counts COMPUTED BY ' +
      '(IIF(idempotency_key IS NULL, NULL, establishment_id || ''|'' || idempotency_key))',
    'CREATE TABLE stock_count_lines (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, ' +
      'establishment_id VARCHAR(36) NOT NULL, count_id VARCHAR(36) NOT NULL, ' +
      'product_id VARCHAR(36) NOT NULL, ' +
      'balance_milli BIGINT NOT NULL, ' +
      'counted_milli BIGINT NOT NULL CHECK (counted_milli >= 0), ' +
      'difference_milli BIGINT NOT NULL, ' +
      'movement_id VARCHAR(36) REFERENCES stock_movements(id), ' +
      'created_at VARCHAR(24) NOT NULL, ' +
      'FOREIGN KEY (count_id) REFERENCES stock_counts(id), ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id), ' +
      'FOREIGN KEY (product_id, company_id) REFERENCES products(id, company_id))',
    StampTrigger('stock_count_lines', False),
    'CREATE INDEX ix_stock_count_lines_count ON stock_count_lines (count_id)',
    // Produção (ST07): lote produzido e insumos consumidos, com custo apurado dos insumos.
    'CREATE TABLE stock_productions (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, ' +
      'establishment_id VARCHAR(36) NOT NULL, warehouse_id VARCHAR(36) NOT NULL, ' +
      'product_id VARCHAR(36) NOT NULL, ' +
      'quantity_milli BIGINT NOT NULL CHECK (quantity_milli > 0), ' +
      'unit_cost_cents BIGINT DEFAULT 0 NOT NULL CHECK (unit_cost_cents >= 0), ' +
      'notes VARCHAR(255), status VARCHAR(12) DEFAULT ''confirmed'' NOT NULL ' +
      'CHECK (status IN (''draft'',''confirmed'')), idempotency_key VARCHAR(80), ' +
      'produced_at VARCHAR(24) NOT NULL, actor_id VARCHAR(36) REFERENCES users(id), ' +
      Common + ', ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id), ' +
      'FOREIGN KEY (warehouse_id, establishment_id) REFERENCES stock_warehouses(id, establishment_id), ' +
      'FOREIGN KEY (product_id, company_id) REFERENCES products(id, company_id))',
    StampTrigger('stock_productions'),
    'CREATE UNIQUE INDEX ux_stock_productions_idempotency ON stock_productions COMPUTED BY ' +
      '(IIF(idempotency_key IS NULL, NULL, establishment_id || ''|'' || idempotency_key))',
    'CREATE TABLE stock_production_lines (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, ' +
      'establishment_id VARCHAR(36) NOT NULL, production_id VARCHAR(36) NOT NULL, ' +
      'component_product_id VARCHAR(36) NOT NULL, ' +
      'quantity_milli BIGINT NOT NULL CHECK (quantity_milli > 0), ' +
      'unit_cost_cents BIGINT DEFAULT 0 NOT NULL CHECK (unit_cost_cents >= 0), ' +
      'movement_out_id VARCHAR(36) REFERENCES stock_movements(id), ' +
      'created_at VARCHAR(24) NOT NULL, ' +
      'FOREIGN KEY (production_id) REFERENCES stock_productions(id), ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id), ' +
      'FOREIGN KEY (component_product_id, company_id) REFERENCES products(id, company_id))',
    StampTrigger('stock_production_lines', False),
    'CREATE INDEX ix_stock_production_lines_production ON stock_production_lines (production_id)'];
end;

function Migration032: TArray<string>;
begin
  Result := [
    // Fornecedores da empresa: cadastro administrativo das compras. Telefone e CPF/CNPJ só com
    // dígitos; o documento (quando informado) é único na empresa.
    'CREATE TABLE suppliers (' + IdColumn + ', company_id VARCHAR(36) NOT NULL REFERENCES companies(id), ' +
      'name VARCHAR(160) NOT NULL CHECK (CHAR_LENGTH(TRIM(name)) BETWEEN 1 AND 160), ' +
      'document VARCHAR(14) CHECK (document IS NULL OR document SIMILAR TO ''[0-9]{11}|[0-9]{14}''), ' +
      'email VARCHAR(120), ' +
      'phone VARCHAR(13) CHECK (phone IS NULL OR phone SIMILAR TO ''[0-9]{8,13}''), ' +
      'contact_name VARCHAR(160), notes VARCHAR(250), ' + Common + ', ' +
      'CONSTRAINT uq_suppliers_company UNIQUE (id, company_id))',
    StampTrigger('suppliers'),
    'CREATE INDEX ix_suppliers_name ON suppliers (company_id, name)',
    'CREATE UNIQUE INDEX ux_suppliers_document ON suppliers COMPUTED BY ' +
      '(IIF(document IS NULL, NULL, company_id || ''|'' || document))',
    // Filial consulta (leitura) o cadastro da empresa; só a empresa mantém.
    'INSERT INTO permissions(code, scope_kind) VALUES (''suppliers.read'', ''establishment'')',
    'INSERT INTO permissions(code, scope_kind) VALUES (''suppliers.write'', ''company'')',
    GrantToInstallationRole(['suppliers.read', 'suppliers.write'])];
end;

// Contexto Pessoas no Trysil (ADR-0028): chave técnica rowid (gerador seq_<tabela>) em clientes,
// endereços e fornecedores. Linhas existentes recebem o rowid na ordem de criação; o gatilho de
// carimbo passa a preencher o rowid de INSERTs que o omitem (importações e dados de exemplo).
function Migration033: TArray<string>;
const
  Tables: array[0..2] of string = ('customers', 'customer_addresses', 'suppliers');
var
  Table: string;
begin
  Result := [];
  for Table in Tables do
    Result := Result + [
      'CREATE SEQUENCE seq_' + Table,
      'ALTER TABLE ' + Table + ' ADD rowid INTEGER',
      'UPDATE ' + Table + ' SET rowid = NEXT VALUE FOR seq_' + Table + ' ORDER BY created_at, id',
      'ALTER TABLE ' + Table + ' ALTER rowid SET NOT NULL',
      'ALTER TABLE ' + Table + ' ADD CONSTRAINT uq_' + Table + '_rowid UNIQUE (rowid)',
      StringReplace(StampTrigger(Table, True, True), 'CREATE TRIGGER', 'CREATE OR ALTER TRIGGER', [])];
end;

// Chave técnica do Trysil (ADR-0028) para os cadastros de um contexto migrado: rowid preenchido
// na ordem de criação, gerador seq_<tabela> e gatilho de carimbo que preenche o rowid omitido.
function TrysilKeys(const ATables: array of string): TArray<string>;
var
  Table: string;
begin
  Result := [];
  for Table in ATables do
    Result := Result + [
      'CREATE SEQUENCE seq_' + Table,
      'ALTER TABLE ' + Table + ' ADD rowid INTEGER',
      'UPDATE ' + Table + ' SET rowid = NEXT VALUE FOR seq_' + Table + ' ORDER BY created_at, id',
      'ALTER TABLE ' + Table + ' ALTER rowid SET NOT NULL',
      'ALTER TABLE ' + Table + ' ADD CONSTRAINT uq_' + Table + '_rowid UNIQUE (rowid)',
      StringReplace(StampTrigger(Table, True, True), 'CREATE TRIGGER', 'CREATE OR ALTER TRIGGER', [])];
end;

// Contexto Financeiro no Trysil: formas de pagamento.
function Migration034: TArray<string>;
begin
  Result := TrysilKeys(['payment_methods']);
end;

// Contexto Salão no Trysil: ambientes e mesas.
function Migration035: TArray<string>;
begin
  Result := TrysilKeys(['rooms', 'dining_tables']);
end;

// Contexto Catálogo no Trysil: cadastros da empresa e da filial.
function Migration036: TArray<string>;
begin
  Result := TrysilKeys(['categories', 'units', 'products', 'menus', 'menu_items', 'option_groups',
    'option_group_items', 'prices', 'product_availability', 'product_fiscal', 'product_option_groups', 'tax_profiles']);
end;

// Contexto Estoque no Trysil: cadastros por filial.
function Migration037: TArray<string>;
begin
  Result := TrysilKeys(['stock_warehouses', 'stock_policies', 'stock_conversions', 'stock_recipes',
    'stock_recipe_lines']);
end;

// Contexto Produção no Trysil: setores e destino das categorias por filial.
function Migration038: TArray<string>;
begin
  Result := TrysilKeys(['production_sectors', 'sector_categories']);
end;

// Contexto Vendas no Trysil: zonas de entrega.
function Migration039: TArray<string>;
begin
  Result := TrysilKeys(['delivery_zones']);
end;

// Pagamento em maquininha (simulador e Smart TEF): configuração por filial, terminais de pagamento
// (não são os tablets), formas integradas, intenções de cobrança e o estado do simulador.
function Migration040: TArray<string>;
begin
  Result := [
    'CREATE TABLE payment_integration (establishment_id VARCHAR(36) NOT NULL PRIMARY KEY, ' +
      'company_id VARCHAR(36) NOT NULL, enabled SMALLINT DEFAULT 0 NOT NULL CHECK (enabled IN (0,1)), ' +
      'environment VARCHAR(12) DEFAULT ''simulation'' NOT NULL CHECK (environment IN ' +
      '(''simulation'',''homologation'',''production'')), store_token BLOB, gateway_key BLOB, ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id))',
    'CREATE TABLE payment_terminals (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, ' +
      'establishment_id VARCHAR(36) NOT NULL, name VARCHAR(60) NOT NULL, serial_pos VARCHAR(40), ' +
      'simulator_key VARCHAR(64) NOT NULL UNIQUE, active SMALLINT DEFAULT 1 NOT NULL CHECK (active IN (0,1)), ' +
      Stamps + ', FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id))',
    StampTrigger('payment_terminals'),
    'CREATE TABLE payment_integration_methods (establishment_id VARCHAR(36) NOT NULL REFERENCES establishments(id), ' +
      'payment_method_id VARCHAR(36) NOT NULL REFERENCES payment_methods(id), kind VARCHAR(10) NOT NULL ' +
      'CHECK (kind IN (''CREDIT'',''DEBIT'',''PIX'',''VOUCHER'')), ' +
      'CONSTRAINT pk_payment_integration_methods PRIMARY KEY (establishment_id, payment_method_id))',
    'CREATE TABLE payment_intents (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, ' +
      'establishment_id VARCHAR(36) NOT NULL, order_id VARCHAR(36) NOT NULL REFERENCES orders(id), ' +
      'payment_method_id VARCHAR(36) NOT NULL REFERENCES payment_methods(id), ' +
      'terminal_id VARCHAR(36) NOT NULL REFERENCES payment_terminals(id), cash_session_id VARCHAR(36) NOT NULL ' +
      'REFERENCES cash_sessions(id), environment VARCHAR(12) NOT NULL, kind VARCHAR(10) NOT NULL, ' +
      'amount_cents BIGINT NOT NULL CHECK (amount_cents > 0), installments INTEGER NOT NULL, ' +
      'status VARCHAR(16) NOT NULL, reason VARCHAR(140), note VARCHAR(140), items VARCHAR(8000), ' +
      'idempotency_key VARCHAR(64) NOT NULL, external_id VARCHAR(64), nsu VARCHAR(40), ' +
      'authorization_code VARCHAR(40), brand VARCHAR(30), acquirer VARCHAR(40), acquirer_document VARCHAR(20), ' +
      'payment_id VARCHAR(36) REFERENCES order_payments(id), created_by VARCHAR(36) NOT NULL, ' +
      'changed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP NOT NULL, ' + Stamps + ', ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id), ' +
      'CONSTRAINT uq_payment_intents_key UNIQUE (order_id, idempotency_key))',
    StampTrigger('payment_intents'),
    'CREATE INDEX ix_payment_intents_status ON payment_intents (status)',
    'CREATE TABLE payment_simulator_charges (intent_id VARCHAR(36) NOT NULL PRIMARY KEY ' +
      'REFERENCES payment_intents(id), terminal_id VARCHAR(36) NOT NULL, state VARCHAR(16) NOT NULL, ' +
      'reason VARCHAR(140), ready_at TIMESTAMP)',
    'INSERT INTO permissions(code, scope_kind) VALUES (''payment_integration.write'', ''establishment'')',
    GrantToInstallationRole(['payment_integration.write'])];
end;

// Maquininha: permitir ou nao o lancamento manual das formas integradas (padrao: permite).
function Migration041: TArray<string>;
begin
  Result := ['ALTER TABLE payment_integration ADD block_manual SMALLINT DEFAULT 0 NOT NULL'];
end;

// A nota cancelada deixa de ocupar o pedido: estornado e cobrado de novo, ele emite outra.
function Migration042: TArray<string>;
begin
  Result := [
    'DROP INDEX ux_fiscal_documents_order',
    'CREATE UNIQUE INDEX ux_fiscal_documents_order ON fiscal_documents COMPUTED BY ' +
      '(IIF(status NOT IN (''denied'', ''cancelled'') AND order_id IS NOT NULL, order_id, NULL))'];
end;

// Categorias de contas (dois níveis, mesma empresa). Filial consulta; só a empresa mantém.
function Migration043: TArray<string>;
begin
  Result := [
    'CREATE SEQUENCE seq_financial_categories',
    'CREATE TABLE financial_categories (' + IdColumn + ', rowid INTEGER NOT NULL UNIQUE, ' +
      'company_id VARCHAR(36) NOT NULL REFERENCES companies(id), ' +
      'name VARCHAR(80) NOT NULL CHECK (CHAR_LENGTH(TRIM(name)) BETWEEN 1 AND 80), parent_id VARCHAR(36), ' +
      'kind VARCHAR(7) NOT NULL CHECK (kind IN (''income'',''expense'')), ' +
      'dre_group VARCHAR(10) CHECK (dre_group IN (''operating'',''other'',''financial'',''tax'',''income_tax'')), ' +
      '"POSITION" INTEGER DEFAULT 0 NOT NULL CHECK ("POSITION" BETWEEN 0 AND 9999), ' + Common + ', ' +
      'CONSTRAINT uq_financial_categories_company UNIQUE (id, company_id), ' +
      'CONSTRAINT fk_financial_categories_parent FOREIGN KEY (parent_id, company_id) ' +
      'REFERENCES financial_categories(id, company_id))',
    StampTrigger('financial_categories', True, True),
    'CREATE UNIQUE INDEX ux_financial_categories_name ON financial_categories COMPUTED BY ' +
      '(company_id || ''|'' || COALESCE(parent_id, '''') || ''|'' || LOWER(name))',
    'INSERT INTO permissions(code, scope_kind) VALUES (''financial_categories.read'', ''establishment'')',
    'INSERT INTO permissions(code, scope_kind) VALUES (''financial_categories.write'', ''company'')',
    GrantToInstallationRole(['financial_categories.read', 'financial_categories.write'])];
end;

// Contas a pagar da filial e suas baixas. O saldo é calculado das baixas; nada é apagado.
function Migration044: TArray<string>;
begin
  Result := [
    'CREATE TABLE payables (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, ' +
      'establishment_id VARCHAR(36) NOT NULL, group_id VARCHAR(36) NOT NULL, ' +
      'category_id VARCHAR(36) NOT NULL, supplier_id VARCHAR(36), ' +
      'description VARCHAR(120) NOT NULL, document VARCHAR(30), due_date VARCHAR(10) NOT NULL, ' +
      'competence_date VARCHAR(10) NOT NULL, amount_cents BIGINT NOT NULL CHECK (amount_cents > 0), ' +
      'installment INTEGER NOT NULL, installments INTEGER NOT NULL, idempotency_key VARCHAR(64) NOT NULL, ' +
      'created_by VARCHAR(36) NOT NULL, cancelled_at VARCHAR(24), cancelled_by VARCHAR(36), ' +
      'cancel_reason VARCHAR(140), ' +
      'version INTEGER DEFAULT 1 NOT NULL CHECK (version BETWEEN 1 AND 2147483647), ' + Stamps + ', ' +
      'CHECK (installment BETWEEN 1 AND installments), ' +
      'CONSTRAINT uq_payables_key UNIQUE (establishment_id, idempotency_key, installment), ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id), ' +
      'FOREIGN KEY (category_id, company_id) REFERENCES financial_categories(id, company_id), ' +
      'FOREIGN KEY (supplier_id, company_id) REFERENCES suppliers(id, company_id))',
    StampTrigger('payables'),
    'CREATE INDEX ix_payables_due ON payables (establishment_id, due_date)',
    'CREATE SEQUENCE seq_payable_payments',
    'CREATE TABLE payable_payments (' + IdColumn + ', rowid INTEGER NOT NULL UNIQUE, ' +
      'payable_id VARCHAR(36) NOT NULL REFERENCES payables(id), paid_on VARCHAR(10) NOT NULL, ' +
      'payment_method_id VARCHAR(36) REFERENCES payment_methods(id), ' +
      'amount_cents BIGINT NOT NULL CHECK (amount_cents >= 0), ' +
      'discount_cents BIGINT NOT NULL CHECK (discount_cents >= 0), ' +
      'interest_cents BIGINT NOT NULL CHECK (interest_cents >= 0), ' +
      'fine_cents BIGINT NOT NULL CHECK (fine_cents >= 0), note VARCHAR(140), ' +
      'reversal_of VARCHAR(36) REFERENCES payable_payments(id), ' +
      'cash_movement_id VARCHAR(36) REFERENCES cash_movements(id), idempotency_key VARCHAR(64) NOT NULL, ' +
      'created_by VARCHAR(36) NOT NULL, created_at VARCHAR(24) NOT NULL, ' +
      'CONSTRAINT uq_payable_payments_key UNIQUE (payable_id, idempotency_key))',
    StampTrigger('payable_payments', False, True),
    'CREATE UNIQUE INDEX ux_payable_payments_reversal ON payable_payments COMPUTED BY (reversal_of)',
    'INSERT INTO permissions(code, scope_kind) VALUES (''payables.read'', ''establishment'')',
    'INSERT INTO permissions(code, scope_kind) VALUES (''payables.write'', ''establishment'')',
    GrantToInstallationRole(['payables.read', 'payables.write'])];
end;

// Contas a receber: taxas por forma, recebíveis (um por parcela) e o histórico de recebimentos.
// receivable_start marca desde quando as vendas geram recebível (as antigas ficam de fora).
function Migration045: TArray<string>;
begin
  Result := [
    'CREATE SEQUENCE seq_card_fee_rules',
    'CREATE TABLE card_fee_rules (' + IdColumn + ', rowid INTEGER NOT NULL UNIQUE, ' +
      'company_id VARCHAR(36) NOT NULL REFERENCES companies(id), ' +
      'payment_method_id VARCHAR(36) NOT NULL REFERENCES payment_methods(id), brand VARCHAR(30), ' +
      'acquirer VARCHAR(40), min_installments INTEGER NOT NULL, max_installments INTEGER NOT NULL, ' +
      'fee_bps INTEGER NOT NULL CHECK (fee_bps BETWEEN 0 AND 10000), days INTEGER NOT NULL, ' +
      'valid_from VARCHAR(24), valid_until VARCHAR(24), ' + Common + ', ' +
      'CHECK (min_installments BETWEEN 1 AND max_installments))',
    StampTrigger('card_fee_rules', True, True),
    'CREATE TABLE receivables (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, ' +
      'establishment_id VARCHAR(36) NOT NULL, payment_id VARCHAR(36) REFERENCES order_payments(id), ' +
      'payment_method_id VARCHAR(36) REFERENCES payment_methods(id), category_id VARCHAR(36), ' +
      'description VARCHAR(120) NOT NULL, brand VARCHAR(30), acquirer VARCHAR(40), ' +
      'sale_date VARCHAR(10) NOT NULL, expected_date VARCHAR(10) NOT NULL, ' +
      'gross_cents BIGINT NOT NULL CHECK (gross_cents > 0), fee_cents BIGINT NOT NULL CHECK (fee_cents >= 0), ' +
      'installment INTEGER NOT NULL, installments INTEGER NOT NULL, has_rule SMALLINT NOT NULL, ' +
      'received_on VARCHAR(10), received_cents BIGINT, cancelled_at VARCHAR(24), cancel_reason VARCHAR(140), ' +
      'idempotency_key VARCHAR(64), created_by VARCHAR(36), ' +
      'version INTEGER DEFAULT 1 NOT NULL CHECK (version BETWEEN 1 AND 2147483647), ' + Stamps + ', ' +
      'CHECK (installment BETWEEN 1 AND installments), ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id), ' +
      'FOREIGN KEY (category_id, company_id) REFERENCES financial_categories(id, company_id))',
    StampTrigger('receivables'),
    'CREATE INDEX ix_receivables_expected ON receivables (establishment_id, expected_date)',
    'CREATE UNIQUE INDEX ux_receivables_payment ON receivables COMPUTED BY ' +
      '(IIF(payment_id IS NULL, NULL, payment_id || ''|'' || installment))',
    'CREATE UNIQUE INDEX ux_receivables_key ON receivables COMPUTED BY ' +
      '(IIF(idempotency_key IS NULL, NULL, establishment_id || ''|'' || idempotency_key))',
    'CREATE SEQUENCE seq_receivable_events',
    'CREATE TABLE receivable_events (' + IdColumn + ', rowid INTEGER NOT NULL UNIQUE, ' +
      'receivable_id VARCHAR(36) NOT NULL REFERENCES receivables(id), ' +
      'kind VARCHAR(10) NOT NULL CHECK (kind IN (''received'',''reopened'')), event_date VARCHAR(10) NOT NULL, ' +
      'amount_cents BIGINT NOT NULL, reason VARCHAR(140), created_by VARCHAR(36) NOT NULL, ' +
      'created_at VARCHAR(24) NOT NULL)',
    StampTrigger('receivable_events', False, True),
    'CREATE TABLE receivable_start (since VARCHAR(24) NOT NULL)',
    'INSERT INTO receivable_start (since) SELECT utc_now() FROM RDB$DATABASE',
    'INSERT INTO permissions(code, scope_kind) VALUES (''card_fee_rules.read'', ''establishment'')',
    'INSERT INTO permissions(code, scope_kind) VALUES (''card_fee_rules.write'', ''company'')',
    'INSERT INTO permissions(code, scope_kind) VALUES (''receivables.read'', ''establishment'')',
    'INSERT INTO permissions(code, scope_kind) VALUES (''receivables.write'', ''establishment'')',
    GrantToInstallationRole(['card_fee_rules.read', 'card_fee_rules.write', 'receivables.read',
      'receivables.write'])];
end;

function Migration046: TArray<string>;
begin
  Result := [
    'INSERT INTO permissions(code, scope_kind) VALUES (''financial_reports.read'', ''establishment'')',
    GrantToInstallationRole(['financial_reports.read'])];
end;

// Composição do produto e tamanhos: cada tamanho tem nome, código e ordem; o preço por tamanho é uma
// linha de prices com size_id (vigência por filial/canal continua valendo). O pedido guarda o tamanho.
// Cartão-comanda: cartão físico com código impresso (REST-001), cadastrado por filial. code_key é a
// forma comparável (sem separadores nem zeros à esquerda): um código vale uma vez na filial. A comanda
// aponta para o cartão; enquanto aberta, ele não serve a outra comanda. Fechada, o cartão fica livre.
function Migration051: TArray<string>;
begin
  Result := [
    'CREATE TABLE tab_cards (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, establishment_id VARCHAR(36) NOT NULL, ' +
      'code VARCHAR(20) NOT NULL CHECK (CHAR_LENGTH(TRIM(code)) BETWEEN 1 AND 20), ' +
      'code_key VARCHAR(20) NOT NULL CHECK (CHAR_LENGTH(TRIM(code_key)) BETWEEN 1 AND 20), ' + Common + ', ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id), ' +
      'CONSTRAINT uq_tab_cards_establishment UNIQUE (id, establishment_id))',
    'CREATE UNIQUE INDEX ux_tab_cards_key ON tab_cards (establishment_id, code_key)',
    'ALTER TABLE orders ADD tab_card_id VARCHAR(36)',
    'ALTER TABLE orders ADD CONSTRAINT fk_orders_tab_card FOREIGN KEY (tab_card_id, establishment_id) ' +
      'REFERENCES tab_cards(id, establishment_id)',
    'CREATE UNIQUE INDEX ux_orders_open_card ON orders COMPUTED BY ' +
      '(IIF(status IN (''open'',''closing''), tab_card_id, NULL))'] + TrysilKeys(['tab_cards']);
end;

// Processo de cozinha opcional por filial: ligado (padrao, como sempre foi) os itens enviados entram na fila de
// producao/KDS; desligado, o pedido segue so com comanda e impressao, sem fila nem acompanhamento de preparo.
function Migration053: TArray<string>;
begin
  Result := ['ALTER TABLE establishments ADD kitchen_flow SMALLINT DEFAULT 1 NOT NULL CHECK (kitchen_flow IN (0,1))'];
end;

// Dados genericos de partida (modelo do Consumer: plano de contas, grupos do DRE e unidades). Entram nas empresas
// que ja existem (so o que ainda nao houver, sem alterar o que o cliente cadastrou) e, no caso das categorias
// financeiras, nas empresas novas por gatilho, como as formas de pagamento. A categoria principal traz o grupo do
// DRE; as filhas herdam. Entrada de vendas nao e categoria: vem dos pedidos.
type
  TFinancialSeed = record
    Kind, Parent, Name, DreGroup: string;
    Position: Integer;
  end;

const
  FinancialSeeds: array[0..73] of TFinancialSeed = (
    // Despesas (principais).
    (Kind: 'expense'; Parent: ''; Name: 'Fornecedores'; DreGroup: 'operating'; Position: 10),
    (Kind: 'expense'; Parent: ''; Name: 'Despesas e Utilidades Prediais'; DreGroup: 'operating'; Position: 20),
    (Kind: 'expense'; Parent: ''; Name: 'Salários, Encargos e Benefícios'; DreGroup: 'operating'; Position: 30),
    (Kind: 'expense'; Parent: ''; Name: 'Administrativo - Geral'; DreGroup: 'operating'; Position: 40),
    (Kind: 'expense'; Parent: ''; Name: 'Impostos e Contribuições'; DreGroup: 'tax'; Position: 50),
    (Kind: 'expense'; Parent: ''; Name: 'Despesas Financeiras'; DreGroup: 'financial'; Position: 60),
    (Kind: 'expense'; Parent: ''; Name: 'Empréstimos'; DreGroup: 'financial'; Position: 70),
    (Kind: 'expense'; Parent: ''; Name: 'IR e CSLL'; DreGroup: 'income_tax'; Position: 80),
    (Kind: 'expense'; Parent: ''; Name: 'Aquisição de Bens e Equipamentos'; DreGroup: 'other'; Position: 90),
    (Kind: 'expense'; Parent: ''; Name: 'Outras Despesas'; DreGroup: 'other'; Position: 100),
    // Receitas (principais). As vendas entram sozinhas pelos pedidos.
    (Kind: 'income'; Parent: ''; Name: 'Outras Receitas'; DreGroup: 'operating'; Position: 10),
    (Kind: 'income'; Parent: ''; Name: 'Receitas Financeiras'; DreGroup: 'financial'; Position: 20),
    // Fornecedores.
    (Kind: 'expense'; Parent: 'Fornecedores'; Name: 'Aquisição de Insumos'; DreGroup: ''; Position: 10),
    (Kind: 'expense'; Parent: 'Fornecedores'; Name: 'Aquisição de Produtos Acabados'; DreGroup: ''; Position: 20),
    (Kind: 'expense'; Parent: 'Fornecedores'; Name: 'Aquisição de Material'; DreGroup: ''; Position: 30),
    (Kind: 'expense'; Parent: 'Fornecedores'; Name: 'Bebidas'; DreGroup: ''; Position: 40),
    (Kind: 'expense'; Parent: 'Fornecedores'; Name: 'Embalagens e Descartáveis'; DreGroup: ''; Position: 50),
    // Utilidades prediais.
    (Kind: 'expense'; Parent: 'Despesas e Utilidades Prediais'; Name: 'Aluguel'; DreGroup: ''; Position: 10),
    (Kind: 'expense'; Parent: 'Despesas e Utilidades Prediais'; Name: 'Condomínio'; DreGroup: ''; Position: 15),
    (Kind: 'expense'; Parent: 'Despesas e Utilidades Prediais'; Name: 'Água'; DreGroup: ''; Position: 20),
    (Kind: 'expense'; Parent: 'Despesas e Utilidades Prediais'; Name: 'Energia Elétrica'; DreGroup: ''; Position: 30),
    (Kind: 'expense'; Parent: 'Despesas e Utilidades Prediais'; Name: 'Gás'; DreGroup: ''; Position: 35),
    (Kind: 'expense'; Parent: 'Despesas e Utilidades Prediais'; Name: 'IPTU'; DreGroup: ''; Position: 40),
    (Kind: 'expense'; Parent: 'Despesas e Utilidades Prediais'; Name: 'Telefone Fixo'; DreGroup: ''; Position: 50),
    (Kind: 'expense'; Parent: 'Despesas e Utilidades Prediais'; Name: 'Telefone Celular Empresarial'; DreGroup: ''; Position: 60),
    (Kind: 'expense'; Parent: 'Despesas e Utilidades Prediais'; Name: 'Internet'; DreGroup: ''; Position: 70),
    (Kind: 'expense'; Parent: 'Despesas e Utilidades Prediais'; Name: 'Manutenção Predial'; DreGroup: ''; Position: 80),
    (Kind: 'expense'; Parent: 'Despesas e Utilidades Prediais'; Name: 'Seguro Predial'; DreGroup: ''; Position: 90),
    (Kind: 'expense'; Parent: 'Despesas e Utilidades Prediais'; Name: 'Serviço de Limpeza'; DreGroup: ''; Position: 100),
    // Pessoal.
    (Kind: 'expense'; Parent: 'Salários, Encargos e Benefícios'; Name: 'Salários'; DreGroup: ''; Position: 10),
    (Kind: 'expense'; Parent: 'Salários, Encargos e Benefícios'; Name: 'Previdência Social (INSS)'; DreGroup: ''; Position: 20),
    (Kind: 'expense'; Parent: 'Salários, Encargos e Benefícios'; Name: 'FGTS'; DreGroup: ''; Position: 30),
    (Kind: 'expense'; Parent: 'Salários, Encargos e Benefícios'; Name: '13º Salário'; DreGroup: ''; Position: 40),
    (Kind: 'expense'; Parent: 'Salários, Encargos e Benefícios'; Name: 'Férias'; DreGroup: ''; Position: 50),
    (Kind: 'expense'; Parent: 'Salários, Encargos e Benefícios'; Name: 'Horas Extras'; DreGroup: ''; Position: 60),
    (Kind: 'expense'; Parent: 'Salários, Encargos e Benefícios'; Name: 'Rescisão Contratual'; DreGroup: ''; Position: 70),
    (Kind: 'expense'; Parent: 'Salários, Encargos e Benefícios'; Name: 'Comissão'; DreGroup: ''; Position: 80),
    (Kind: 'expense'; Parent: 'Salários, Encargos e Benefícios'; Name: 'Vale Transporte'; DreGroup: ''; Position: 90),
    (Kind: 'expense'; Parent: 'Salários, Encargos e Benefícios'; Name: 'Plano de Saúde'; DreGroup: ''; Position: 100),
    (Kind: 'expense'; Parent: 'Salários, Encargos e Benefícios'; Name: 'Vale Refeição'; DreGroup: ''; Position: 110),
    (Kind: 'expense'; Parent: 'Salários, Encargos e Benefícios'; Name: 'Adiantamento'; DreGroup: ''; Position: 120),
    // Administrativo.
    (Kind: 'expense'; Parent: 'Administrativo - Geral'; Name: 'Pró-labore'; DreGroup: ''; Position: 10),
    (Kind: 'expense'; Parent: 'Administrativo - Geral'; Name: 'Contador'; DreGroup: ''; Position: 20),
    (Kind: 'expense'; Parent: 'Administrativo - Geral'; Name: 'Combustível'; DreGroup: ''; Position: 30),
    (Kind: 'expense'; Parent: 'Administrativo - Geral'; Name: 'Correios'; DreGroup: ''; Position: 40),
    (Kind: 'expense'; Parent: 'Administrativo - Geral'; Name: 'Marketing e Publicidade'; DreGroup: ''; Position: 50),
    (Kind: 'expense'; Parent: 'Administrativo - Geral'; Name: 'Alvará'; DreGroup: ''; Position: 60),
    (Kind: 'expense'; Parent: 'Administrativo - Geral'; Name: 'Contribuição Sindical'; DreGroup: ''; Position: 70),
    (Kind: 'expense'; Parent: 'Administrativo - Geral'; Name: 'Sistemas e Assinaturas'; DreGroup: ''; Position: 80),
    // Impostos.
    (Kind: 'expense'; Parent: 'Impostos e Contribuições'; Name: 'Simples Nacional'; DreGroup: ''; Position: 10),
    (Kind: 'expense'; Parent: 'Impostos e Contribuições'; Name: 'ICMS'; DreGroup: ''; Position: 20),
    (Kind: 'expense'; Parent: 'Impostos e Contribuições'; Name: 'ISS'; DreGroup: ''; Position: 30),
    (Kind: 'expense'; Parent: 'Impostos e Contribuições'; Name: 'PIS'; DreGroup: ''; Position: 40),
    (Kind: 'expense'; Parent: 'Impostos e Contribuições'; Name: 'COFINS'; DreGroup: ''; Position: 50),
    (Kind: 'expense'; Parent: 'Impostos e Contribuições'; Name: 'IPI'; DreGroup: ''; Position: 60),
    // Financeiras.
    (Kind: 'expense'; Parent: 'Despesas Financeiras'; Name: 'Tarifas Bancárias'; DreGroup: ''; Position: 10),
    (Kind: 'expense'; Parent: 'Despesas Financeiras'; Name: 'Juros e Multas Pagos'; DreGroup: ''; Position: 20),
    (Kind: 'expense'; Parent: 'Empréstimos'; Name: 'Financiamento'; DreGroup: ''; Position: 10),
    (Kind: 'expense'; Parent: 'Empréstimos'; Name: 'Empréstimo de Capital de Giro'; DreGroup: ''; Position: 20),
    (Kind: 'expense'; Parent: 'Empréstimos'; Name: 'Outros Empréstimos'; DreGroup: ''; Position: 30),
    (Kind: 'expense'; Parent: 'IR e CSLL'; Name: 'IRPJ'; DreGroup: ''; Position: 10),
    (Kind: 'expense'; Parent: 'IR e CSLL'; Name: 'CSLL'; DreGroup: ''; Position: 20),
    // Bens e outras.
    (Kind: 'expense'; Parent: 'Aquisição de Bens e Equipamentos'; Name: 'Mobiliário'; DreGroup: ''; Position: 10),
    (Kind: 'expense'; Parent: 'Aquisição de Bens e Equipamentos'; Name: 'Itens para Cozinha'; DreGroup: ''; Position: 20),
    (Kind: 'expense'; Parent: 'Aquisição de Bens e Equipamentos'; Name: 'Mão de Obra'; DreGroup: ''; Position: 30),
    (Kind: 'expense'; Parent: 'Aquisição de Bens e Equipamentos'; Name: 'Instalações Gerais'; DreGroup: ''; Position: 40),
    (Kind: 'expense'; Parent: 'Aquisição de Bens e Equipamentos'; Name: 'Outros Equipamentos'; DreGroup: ''; Position: 50),
    (Kind: 'expense'; Parent: 'Outras Despesas'; Name: 'Distribuição de Lucros'; DreGroup: ''; Position: 10),
    (Kind: 'expense'; Parent: 'Outras Despesas'; Name: 'Despesas Diversas'; DreGroup: ''; Position: 20),
    // Receitas.
    (Kind: 'income'; Parent: 'Outras Receitas'; Name: 'Eventos e Reservas'; DreGroup: ''; Position: 10),
    (Kind: 'income'; Parent: 'Outras Receitas'; Name: 'Aluguel de Espaço'; DreGroup: ''; Position: 20),
    (Kind: 'income'; Parent: 'Outras Receitas'; Name: 'Recuperação de Despesas'; DreGroup: ''; Position: 30),
    (Kind: 'income'; Parent: 'Receitas Financeiras'; Name: 'Rendimentos de Aplicações'; DreGroup: ''; Position: 10),
    (Kind: 'income'; Parent: 'Receitas Financeiras'; Name: 'Juros Recebidos'; DreGroup: ''; Position: 20));

  // Unidades de comercializacao (Consumer: g, kg, m, m2, m3, un, l, mil, t, pc, dz) e as de uso comum no salao.
  UnitSeeds: array[0..13] of array[0..1] of string = (
    ('UN', 'Unidade'), ('KG', 'Quilograma'), ('G', 'Grama'), ('L', 'Litro'), ('ML', 'Mililitro'),
    ('POR', 'Porção'), ('PC', 'Peça'), ('DZ', 'Dúzia'), ('CX', 'Caixa'), ('PCT', 'Pacote'),
    ('M', 'Metro'), ('M2', 'Metro quadrado'), ('MIL', 'Milheiro'), ('T', 'Tonelada'));

  // Categorias de cardapio comuns, para o primeiro cadastro de produtos.
  MenuCategorySeeds: array[0..5] of string = ('Entradas', 'Pratos Principais', 'Lanches', 'Porções', 'Bebidas',
    'Sobremesas');

function FinancialSeedColumns: string;
begin
  Result := 'id, company_id, name, parent_id, kind, dre_group, "POSITION"';
end;

function FinancialSeedRoot(const ASeed: TFinancialSeed; const ACompany, AFrom: string): string;
begin
  Result := Format('INSERT INTO financial_categories (%s) SELECT LOWER(UUID_TO_CHAR(GEN_UUID())), %s, %s, NULL, %s, %s, %d %s',
    [FinancialSeedColumns, ACompany, QuotedStr(ASeed.Name), QuotedStr(ASeed.Kind), QuotedStr(ASeed.DreGroup),
     ASeed.Position, AFrom]);
end;

function FinancialSeedChild(const ASeed: TFinancialSeed; const ACompany: string): string;
begin
  Result := Format('INSERT INTO financial_categories (%s) SELECT LOWER(UUID_TO_CHAR(GEN_UUID())), p.company_id, %s, p.id, %s, NULL, %d ' +
    'FROM financial_categories p WHERE p.company_id = %s AND p.parent_id IS NULL AND p.kind = %s AND LOWER(p.name) = LOWER(%s)',
    [FinancialSeedColumns, QuotedStr(ASeed.Name), QuotedStr(ASeed.Kind), ASeed.Position, ACompany,
     QuotedStr(ASeed.Kind), QuotedStr(ASeed.Parent)]);
end;

function Migration054: TArray<string>;
const
  PerTrigger = 18; // varios gatilhos pequenos: um so, com ~90 comandos, estouraria o limite de BLR
var
  I, Count: Integer;
  Seed: TFinancialSeed;
  Body: string;
  Triggers: TArray<string>;

  procedure Flush;
  begin
    if Body = '' then
      Exit;
    Triggers := Triggers + [Format('CREATE TRIGGER companies_fin_categories_%d FOR companies ACTIVE AFTER INSERT ' +
      'POSITION %d AS BEGIN %sEND', [Length(Triggers) + 1, 10 + Length(Triggers), Body])];
    Body := '';
    Count := 0;
  end;

begin
  Result := nil;
  Triggers := nil;
  Body := '';
  Count := 0;
  // Principais primeiro, depois as filhas (a lista ja vem nessa ordem).
  for I := 0 to High(FinancialSeeds) do
  begin
    Seed := FinancialSeeds[I];
    if Seed.Parent = '' then
    begin
      // Empresas existentes: so o que ainda nao houver (o cliente pode ja ter cadastrado alguma).
      Result := Result + [FinancialSeedRoot(Seed, 'c.id', 'FROM companies c WHERE NOT EXISTS (SELECT 1 FROM ' +
        'financial_categories x WHERE x.company_id = c.id AND x.parent_id IS NULL AND LOWER(x.name) = LOWER(' +
        QuotedStr(Seed.Name) + '))')];
      Body := Body + FinancialSeedRoot(Seed, 'NEW.id', 'FROM RDB$DATABASE') + '; ';
    end
    else
    begin
      Result := Result + [FinancialSeedChild(Seed, 'p.company_id') + ' AND NOT EXISTS (SELECT 1 FROM financial_categories x ' +
        'WHERE x.company_id = p.company_id AND x.parent_id = p.id AND LOWER(x.name) = LOWER(' + QuotedStr(Seed.Name) + '))'];
      Body := Body + FinancialSeedChild(Seed, 'NEW.id') + '; ';
    end;
    Inc(Count);
    if Count >= PerTrigger then
      Flush;
  end;
  Flush;
  Result := Result + Triggers;
  for I := 0 to High(UnitSeeds) do
    Result := Result + [Format('INSERT INTO units (id, company_id, code, description) SELECT LOWER(UUID_TO_CHAR(GEN_UUID())), ' +
      'c.id, %s, %s FROM companies c WHERE NOT EXISTS (SELECT 1 FROM units u WHERE u.company_id = c.id AND ' +
      'LOWER(u.code) = LOWER(%s))', [QuotedStr(UnitSeeds[I][0]), QuotedStr(UnitSeeds[I][1]), QuotedStr(UnitSeeds[I][0])])];
  for I := 0 to High(MenuCategorySeeds) do
    Result := Result + [Format('INSERT INTO categories (id, company_id, name, "POSITION") SELECT LOWER(UUID_TO_CHAR(GEN_UUID())), ' +
      'c.id, %s, %d FROM companies c WHERE NOT EXISTS (SELECT 1 FROM categories k WHERE k.company_id = c.id AND ' +
      'LOWER(k.name) = LOWER(%s))', [QuotedStr(MenuCategorySeeds[I]), (I + 1) * 10, QuotedStr(MenuCategorySeeds[I])])];
end;

// Unir comandas e mover itens entre comandas. O item muda de comanda (order_id) sem trocar de id, então a
// cozinha e os pagamentos continuam apontando para ele; o vínculo item-adicional passa a acompanhar o pai
// (ON UPDATE CASCADE). order_item_moves guarda quem moveu, de onde, para onde e por quê: nada se apaga.
function Migration052: TArray<string>;
begin
  Result := [
    'ALTER TABLE order_items DROP CONSTRAINT fk_order_items_parent',
    'ALTER TABLE order_items ADD CONSTRAINT fk_order_items_parent FOREIGN KEY(parent_item_id, order_id) ' +
      'REFERENCES order_items(id, order_id) ON UPDATE CASCADE',
    'CREATE TABLE order_item_moves (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, ' +
      'establishment_id VARCHAR(36) NOT NULL, kind VARCHAR(5) NOT NULL CHECK (kind IN (''merge'',''move'')), ' +
      'from_order_id VARCHAR(36) NOT NULL REFERENCES orders(id), to_order_id VARCHAR(36) NOT NULL REFERENCES orders(id), ' +
      'order_item_id VARCHAR(36) NOT NULL REFERENCES order_items(id), reason VARCHAR(140) NOT NULL, ' +
      'moved_by VARCHAR(36) NOT NULL REFERENCES users(id), moved_at VARCHAR(24) NOT NULL, ' + Stamps + ', ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id))',
    StampTrigger('order_item_moves'),
    'CREATE INDEX ix_order_item_moves_to ON order_item_moves (to_order_id)',
    'CREATE INDEX ix_order_item_moves_from ON order_item_moves (from_order_id)'];
end;

function Migration050: TArray<string>;
begin
  Result := [
    'ALTER TABLE products ADD composition VARCHAR(500)',
    'CREATE TABLE product_sizes (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, product_id VARCHAR(36) NOT NULL, ' +
      'name VARCHAR(40) NOT NULL CHECK (CHAR_LENGTH(TRIM(name)) BETWEEN 1 AND 40), code VARCHAR(30), ' +
      '"POSITION" INTEGER DEFAULT 0 NOT NULL CHECK ("POSITION" BETWEEN 0 AND 9999), ' + Common + ', ' +
      'FOREIGN KEY (product_id, company_id) REFERENCES products(id, company_id), ' +
      'CONSTRAINT uq_product_sizes_company UNIQUE (id, company_id))',
    'CREATE UNIQUE INDEX ux_product_sizes_name ON product_sizes COMPUTED BY ' +
      '(IIF(active = 1, product_id || ''|'' || LOWER(name), NULL))',
    'CREATE INDEX ix_product_sizes_product ON product_sizes (product_id, "POSITION")',
    'ALTER TABLE prices ADD size_id VARCHAR(36)',
    'ALTER TABLE prices ADD CONSTRAINT fk_prices_size FOREIGN KEY (size_id, company_id) ' +
      'REFERENCES product_sizes(id, company_id)',
    'CREATE EXCEPTION price_size_mismatch ''price_size_mismatch''',
    'CREATE OR ALTER TRIGGER prices_no_overlap FOR prices ACTIVE BEFORE INSERT OR UPDATE AS BEGIN ' +
      'IF (NEW.size_id IS NOT NULL AND NOT EXISTS(SELECT 1 FROM product_sizes s WHERE s.id = NEW.size_id ' +
      'AND s.product_id = NEW.product_id)) THEN EXCEPTION price_size_mismatch; ' +
      'IF (NEW.active = 1 AND EXISTS(' + PriceOverlap + ' AND COALESCE(p.size_id, '''') = COALESCE(NEW.size_id, ''''))) ' +
      'THEN EXCEPTION price_overlap; END',
    'ALTER TABLE order_items ADD size_id VARCHAR(36) REFERENCES product_sizes(id)'] + TrysilKeys(['product_sizes']);
end;

// Tablet livre: o cliente abre a mesa sem garçom, então a comanda e a sessão podem não ter funcionário.
function Migration049: TArray<string>;
begin
  Result := [
    'ALTER TABLE orders ALTER COLUMN opened_by DROP NOT NULL',
    'ALTER TABLE table_attendance_sessions ALTER COLUMN employee_id DROP NOT NULL'];
end;

// Várias comandas abertas por mesa: a principal não tem nome (continua única) e as demais se
// distinguem pelo nome. O chamado de conta passa a ser um por comanda.
function Migration048: TArray<string>;
begin
  Result := [
    'ALTER TABLE orders ADD tab_name VARCHAR(40)',
    'DROP INDEX ux_orders_open_table',
    'CREATE UNIQUE INDEX ux_orders_open_tab ON orders COMPUTED BY ' +
      '(IIF(status IN (''open'',''closing''), table_id || ''|'' || LOWER(COALESCE(tab_name, '''')), NULL))',
    'DROP INDEX ux_service_requests_open',
    'CREATE UNIQUE INDEX ux_service_requests_open ON service_requests COMPUTED BY ' +
      '(IIF(status IN (''pending'',''acknowledged''), table_id || ''|'' || kind || ''|'' || ' +
      'IIF(kind = ''bill'', COALESCE(order_id, ''''), ''''), NULL))'];
end;

function Migration047: TArray<string>;
begin
  Result := [
    'ALTER TABLE suppliers ADD zip_code VARCHAR(8) CHECK (zip_code IS NULL OR zip_code SIMILAR TO ''[0-9]{8}''), ' +
      'ADD street VARCHAR(120), ADD number VARCHAR(10), ADD complement VARCHAR(60), ADD district VARCHAR(60), ' +
      'ADD city VARCHAR(60), ADD state VARCHAR(2) CHECK (state IS NULL OR state IN (' + UfList + '))'];
end;

// Funcoes da equipe (garcom, cozinheiro, caixa...) por empresa, com comissao opcional, e a permissao de abrir mesa.
// A funcao diz o que a pessoa e no restaurante; o perfil continua dizendo o que ela pode fazer. As funcoes de partida
// entram nas empresas existentes e, por gatilho, nas novas. Abrir mesa passa a exigir orders.open_table: quem ja podia
// lancar pedidos (orders.write) a recebe, para nada parar de funcionar; depois o proprietario restringe por perfil.
type
  TStaffRoleSeed = record
    Code, Name: string;
    Commissioned, CommissionBps: Integer;
  end;

const
  StaffRoleSeeds: array[0..6] of TStaffRoleSeed = (
    (Code: 'waiter'; Name: 'Garçom'; Commissioned: 1; CommissionBps: 1000),
    (Code: 'attendant'; Name: 'Atendente'; Commissioned: 0; CommissionBps: 0),
    (Code: 'cashier'; Name: 'Operador de caixa'; Commissioned: 0; CommissionBps: 0),
    (Code: 'cook'; Name: 'Cozinheiro(a)'; Commissioned: 0; CommissionBps: 0),
    (Code: 'bartender'; Name: 'Barman'; Commissioned: 0; CommissionBps: 0),
    (Code: 'delivery'; Name: 'Entregador'; Commissioned: 0; CommissionBps: 0),
    (Code: 'manager'; Name: 'Gerente'; Commissioned: 0; CommissionBps: 0));

function StaffRoleInsert(const ASeed: TStaffRoleSeed; const ACompany, AFrom: string): string;
begin
  Result := Format('INSERT INTO staff_roles (id, company_id, code, name, commissioned, commission_bps) ' +
    'SELECT LOWER(UUID_TO_CHAR(GEN_UUID())), %s, %s, %s, %d, %d %s',
    [ACompany, QuotedStr(ASeed.Code), QuotedStr(ASeed.Name), ASeed.Commissioned, ASeed.CommissionBps, AFrom]);
end;

function Migration055: TArray<string>;
var
  Seed: TStaffRoleSeed;
  Trigger: string;
begin
  Result := [
    'CREATE TABLE staff_roles (' + IdColumn + ', company_id VARCHAR(36) NOT NULL REFERENCES companies(id), ' +
      'code VARCHAR(20) NOT NULL CHECK (CHAR_LENGTH(TRIM(code)) BETWEEN 1 AND 20), ' +
      'name VARCHAR(80) NOT NULL CHECK (CHAR_LENGTH(TRIM(name)) BETWEEN 1 AND 80), ' +
      'commissioned SMALLINT DEFAULT 0 NOT NULL CHECK (commissioned IN (0,1)), ' +
      'commission_bps INTEGER DEFAULT 0 NOT NULL CHECK (commission_bps BETWEEN 0 AND 10000), ' + Common + ', ' +
      'CONSTRAINT uq_staff_roles_company UNIQUE (id, company_id))',
    'CREATE UNIQUE INDEX ux_staff_roles_code ON staff_roles COMPUTED BY (company_id || ''|'' || LOWER(code))'] +
    TrysilKeys(['staff_roles']);
  Result := Result + [
    'INSERT INTO permissions(code, scope_kind) VALUES (''staff_roles.read'', ''establishment'')',
    'INSERT INTO permissions(code, scope_kind) VALUES (''staff_roles.write'', ''establishment'')',
    'INSERT INTO permissions(code, scope_kind) VALUES (''orders.open_table'', ''establishment'')',
    GrantToInstallationRole(['staff_roles.read', 'staff_roles.write', 'orders.open_table']),
    'INSERT INTO role_permissions(role_id, permission_code) SELECT rp.role_id, ''orders.open_table'' ' +
      'FROM role_permissions rp WHERE rp.permission_code = ''orders.write'' AND NOT EXISTS (SELECT 1 FROM ' +
      'role_permissions x WHERE x.role_id = rp.role_id AND x.permission_code = ''orders.open_table'')'];
  Trigger := 'CREATE TRIGGER companies_staff_roles FOR companies ACTIVE AFTER INSERT POSITION 40 AS BEGIN ';
  for Seed in StaffRoleSeeds do
  begin
    Result := Result + [StaffRoleInsert(Seed, 'c.id', 'FROM companies c')];
    Trigger := Trigger + StaffRoleInsert(Seed, 'NEW.id', 'FROM RDB$DATABASE') + '; ';
  end;
  Result := Result + [Trigger + 'END'];
end;

// Funcao de cada usuario: uma por pessoa (indice unico em user_id). A funcao pertence a empresa; o usuario e da instalacao.
function Migration056: TArray<string>;
begin
  Result := [
    'CREATE TABLE staff_assignments (' + IdColumn + ', company_id VARCHAR(36) NOT NULL REFERENCES companies(id), ' +
      'user_id VARCHAR(36) NOT NULL REFERENCES users(id), staff_role_id VARCHAR(36) NOT NULL, ' + Common + ', ' +
      'FOREIGN KEY (staff_role_id, company_id) REFERENCES staff_roles(id, company_id))',
    'CREATE UNIQUE INDEX ux_staff_assignments_user ON staff_assignments (user_id)'] + TrysilKeys(['staff_assignments']);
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
  ]), TMigration.New(8, '008_tax_profiles_orders_and_fiscal_documents', [
    // Perfis tributários por empresa: o produto só precisa apontar um perfil (ou usar o padrão)
    // e, se quiser, sobrescrever campos. Alíquotas em pontos-base (1800 = 18,00%).
    'CREATE TABLE tax_profiles (' + IdColumn + ', company_id VARCHAR(36) NOT NULL REFERENCES companies(id), ' +
      'name VARCHAR(80) NOT NULL CHECK (CHAR_LENGTH(TRIM(name)) BETWEEN 1 AND 80), ncm VARCHAR(8), cest VARCHAR(7), ' +
      'cfop VARCHAR(4) NOT NULL, origin VARCHAR(1), icms_cst VARCHAR(3) NOT NULL, ' +
      'icms_rate_bps INTEGER DEFAULT 0 NOT NULL CHECK (icms_rate_bps BETWEEN 0 AND 10000), ' +
      'pis_cst VARCHAR(2), pis_rate_bps INTEGER DEFAULT 0 NOT NULL ' +
      'CHECK (pis_rate_bps BETWEEN 0 AND 10000), cofins_cst VARCHAR(2), ' +
      'cofins_rate_bps INTEGER DEFAULT 0 NOT NULL CHECK (cofins_rate_bps BETWEEN 0 AND 10000), ' +
      'ibs_cbs_cst VARCHAR(3), ibs_cbs_class VARCHAR(6), ' +
      'is_default SMALLINT DEFAULT 0 NOT NULL CHECK (is_default IN (0,1)), ' + Common + ', ' +
      'CONSTRAINT uq_tax_profiles_company UNIQUE (id, company_id))',
    StampTrigger('tax_profiles'),
    'CREATE UNIQUE INDEX ux_tax_profiles_name ON tax_profiles COMPUTED BY (company_id || ''|'' || LOWER(name))',
    // Um único perfil padrão ativo por empresa (NULL não conflita no índice único).
    'CREATE UNIQUE INDEX ux_tax_profiles_default ON tax_profiles COMPUTED BY ' +
      '(IIF(is_default = 1 AND active = 1, company_id, NULL))',
    'ALTER TABLE product_fiscal ALTER COLUMN ncm DROP NOT NULL',
    'ALTER TABLE product_fiscal ALTER COLUMN cfop DROP NOT NULL',
    'ALTER TABLE product_fiscal ALTER COLUMN origin DROP NOT NULL',
    'ALTER TABLE product_fiscal ALTER COLUMN icms_cst DROP NOT NULL',
    'ALTER TABLE product_fiscal ADD tax_profile_id VARCHAR(36)',
    'ALTER TABLE product_fiscal ADD CONSTRAINT fk_product_fiscal_profile FOREIGN KEY (tax_profile_id, company_id) ' +
      'REFERENCES tax_profiles(id, company_id)',
    // Taxa de serviço da filial (FC-02), em pontos-base; padrão 10%.
    'ALTER TABLE establishments ADD service_fee_bps INTEGER DEFAULT 1000 NOT NULL ' +
      'CHECK (service_fee_bps BETWEEN 0 AND 3000)',
    // Comandas (D9): número sequencial por filial e dia; valores em centavos.
    'CREATE TABLE order_counters (establishment_id VARCHAR(36) NOT NULL, business_date VARCHAR(10) NOT NULL, ' +
      'last_number INTEGER NOT NULL, CONSTRAINT pk_order_counters PRIMARY KEY (establishment_id, business_date))',
    'CREATE TABLE orders (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, establishment_id VARCHAR(36) NOT NULL, ' +
      'business_date VARCHAR(10) NOT NULL, order_number INTEGER NOT NULL CHECK (order_number >= 1), ' +
      'channel VARCHAR(10) NOT NULL CHECK (channel IN (''salon'',''counter'')), table_id VARCHAR(36), ' +
      'status VARCHAR(10) NOT NULL CHECK (status IN (''open'',''closing'',''paid'',''cancelled'')), ' +
      'people INTEGER CHECK (people IS NULL OR people BETWEEN 1 AND 999), customer_document VARCHAR(14), ' +
      'opened_by VARCHAR(36) NOT NULL, closed_by VARCHAR(36), opened_at VARCHAR(24) NOT NULL, ' +
      'closed_at VARCHAR(24), paid_at VARCHAR(24), subtotal_cents BIGINT DEFAULT 0 NOT NULL, ' +
      'service_fee_bps INTEGER DEFAULT 0 NOT NULL, service_fee_cents BIGINT DEFAULT 0 NOT NULL, ' +
      'discount_cents BIGINT DEFAULT 0 NOT NULL, discount_reason VARCHAR(140), total_cents BIGINT DEFAULT 0 NOT NULL, ' +
      'paid_cents BIGINT DEFAULT 0 NOT NULL, change_cents BIGINT DEFAULT 0 NOT NULL, cancel_reason VARCHAR(140), ' +
      'version INTEGER DEFAULT 1 NOT NULL CHECK (version BETWEEN 1 AND 2147483647), ' + Stamps + ', ' +
      'CHECK (subtotal_cents >= 0 AND service_fee_cents >= 0 AND discount_cents >= 0 AND total_cents >= 0 ' +
      'AND paid_cents >= 0 AND change_cents >= 0), ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id), ' +
      'FOREIGN KEY (table_id) REFERENCES dining_tables(id), ' +
      'CONSTRAINT uq_orders_number UNIQUE (establishment_id, business_date, order_number))',
    StampTrigger('orders'),
    // CM-01: uma comanda aberta (ou em fechamento) por mesa.
    'CREATE UNIQUE INDEX ux_orders_open_table ON orders COMPUTED BY ' +
      '(IIF(status IN (''open'',''closing''), table_id, NULL))',
    'CREATE INDEX ix_orders_status ON orders (establishment_id, status)',
    'CREATE TABLE order_items (' + IdColumn + ', order_id VARCHAR(36) NOT NULL REFERENCES orders(id), ' +
      'line_number INTEGER NOT NULL CHECK (line_number >= 1), company_id VARCHAR(36) NOT NULL, ' +
      'product_id VARCHAR(36) NOT NULL, code VARCHAR(30) NOT NULL, description VARCHAR(160) NOT NULL, ' +
      'unit_code VARCHAR(10) NOT NULL, quantity INTEGER NOT NULL CHECK (quantity BETWEEN 1 AND 9999), ' +
      'unit_price_cents BIGINT NOT NULL CHECK (unit_price_cents >= 0), total_cents BIGINT NOT NULL ' +
      'CHECK (total_cents >= 0), note VARCHAR(140), ' +
      'status VARCHAR(10) NOT NULL CHECK (status IN (''pending'',''sent'',''cancelled'')), ' +
      'service_fee_exempt SMALLINT DEFAULT 0 NOT NULL CHECK (service_fee_exempt IN (0,1)), ' +
      'created_by VARCHAR(36) NOT NULL, sent_at VARCHAR(24), cancelled_by VARCHAR(36), cancelled_at VARCHAR(24), ' +
      'cancel_reason VARCHAR(140), ' + Stamps + ', ' +
      'FOREIGN KEY (product_id, company_id) REFERENCES products(id, company_id), ' +
      'CONSTRAINT uq_order_items_line UNIQUE (order_id, line_number))',
    StampTrigger('order_items'),
    'CREATE TABLE order_payments (' + IdColumn + ', order_id VARCHAR(36) NOT NULL REFERENCES orders(id), ' +
      'method VARCHAR(10) NOT NULL CHECK (method IN (''cash'',''pix'',''debit'',''credit'',''voucher'')), ' +
      'amount_cents BIGINT NOT NULL CHECK (amount_cents > 0), ' +
      'change_cents BIGINT DEFAULT 0 NOT NULL CHECK (change_cents >= 0 AND change_cents < amount_cents), ' +
      'reference VARCHAR(60), idempotency_key VARCHAR(64) NOT NULL, ' +
      'status VARCHAR(10) DEFAULT ''confirmed'' NOT NULL CHECK (status IN (''confirmed'',''refunded'')), ' +
      'created_by VARCHAR(36) NOT NULL, refunded_by VARCHAR(36), refund_reason VARCHAR(140), ' + Stamps + ', ' +
      'CONSTRAINT uq_order_payments_key UNIQUE (order_id, idempotency_key))',
    StampTrigger('order_payments'),
    // Documentos fiscais (NFC-e modelo 65) e eventos. O XML autorizado/assinado fica no banco.
    'CREATE TABLE fiscal_documents (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, ' +
      'establishment_id VARCHAR(36) NOT NULL, order_id VARCHAR(36) REFERENCES orders(id), ' +
      'model SMALLINT DEFAULT 65 NOT NULL CHECK (model IN (55,65)), series INTEGER NOT NULL, ' +
      'doc_number INTEGER NOT NULL CHECK (doc_number >= 1), environment SMALLINT NOT NULL CHECK (environment IN (1,2)), ' +
      'emission_type SMALLINT DEFAULT 1 NOT NULL CHECK (emission_type IN (1,9)), ' +
      'status VARCHAR(12) NOT NULL CHECK (status IN (''pending'',''authorized'',''rejected'',''denied'',' +
      '''contingency'',''cancelled'')), access_key VARCHAR(44), issued_at VARCHAR(24) NOT NULL, ' +
      'authorized_at VARCHAR(24), protocol VARCHAR(20), status_code INTEGER, status_reason VARCHAR(255), ' +
      'total_cents BIGINT NOT NULL CHECK (total_cents >= 0), customer_document VARCHAR(14), ' +
      'xml BLOB SUB_TYPE TEXT CHARACTER SET UTF8, cancel_protocol VARCHAR(20), cancel_reason VARCHAR(255), ' +
      'cancelled_at VARCHAR(24), attempts INTEGER DEFAULT 0 NOT NULL, ' +
      'version INTEGER DEFAULT 1 NOT NULL CHECK (version BETWEEN 1 AND 2147483647), ' + Stamps + ', ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id), ' +
      'CONSTRAINT uq_fiscal_documents_number UNIQUE (establishment_id, model, series, doc_number, environment))',
    StampTrigger('fiscal_documents'),
    'CREATE INDEX ix_fiscal_documents_status ON fiscal_documents (establishment_id, status)',
    'CREATE INDEX ix_fiscal_documents_order ON fiscal_documents (order_id)',
    'CREATE TABLE fiscal_events (' + IdColumn + ', establishment_id VARCHAR(36) NOT NULL, ' +
      'document_id VARCHAR(36) REFERENCES fiscal_documents(id), kind VARCHAR(20) NOT NULL, ' +
      'status_code INTEGER, status_reason VARCHAR(255), protocol VARCHAR(20), created_by VARCHAR(36), ' +
      'created_at VARCHAR(24) NOT NULL)',
    StampTrigger('fiscal_events', False),
    'CREATE INDEX ix_fiscal_events_document ON fiscal_events (document_id)',
    'CREATE TABLE fiscal_invalidations (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, ' +
      'establishment_id VARCHAR(36) NOT NULL, model SMALLINT DEFAULT 65 NOT NULL, series INTEGER NOT NULL, ' +
      'first_number INTEGER NOT NULL, last_number INTEGER NOT NULL, environment SMALLINT NOT NULL, ' +
      'reason VARCHAR(255) NOT NULL, status VARCHAR(12) NOT NULL CHECK (status IN (''authorized'',''rejected'')), ' +
      'status_code INTEGER, status_reason VARCHAR(255), protocol VARCHAR(20), created_by VARCHAR(36) NOT NULL, ' +
      Stamps + ', CHECK (first_number >= 1 AND last_number >= first_number), ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id))',
    StampTrigger('fiscal_invalidations'),
    // Permissões de comandas, pagamentos e emissão/cancelamento fiscal (escopo filial).
    'INSERT INTO permissions(code, scope_kind) SELECT code, ''establishment'' FROM (' +
      'SELECT ''orders.read'' AS code FROM RDB$DATABASE UNION ALL SELECT ''orders.write'' FROM RDB$DATABASE ' +
      'UNION ALL SELECT ''orders.cancel_item'' FROM RDB$DATABASE UNION ALL SELECT ''orders.close'' FROM RDB$DATABASE ' +
      'UNION ALL SELECT ''orders.reopen'' FROM RDB$DATABASE UNION ALL SELECT ''payments.write'' FROM RDB$DATABASE ' +
      'UNION ALL SELECT ''payments.refund'' FROM RDB$DATABASE UNION ALL SELECT ''fiscal.emit'' FROM RDB$DATABASE ' +
      'UNION ALL SELECT ''fiscal.cancel'' FROM RDB$DATABASE)',
    GrantToInstallationRole(['orders.read', 'orders.write', 'orders.cancel_item', 'orders.close',
      'orders.reopen', 'payments.write', 'payments.refund', 'fiscal.emit', 'fiscal.cancel'])
  ]), TMigration.New(9, '009_cash_sessions', [
    // Caixa (CX-01..04): uma sessão aberta por operador e filial; vários caixas por filial.
    // Os valores contados e a diferença só existem depois do fechamento (fechamento cego).
    'CREATE TABLE cash_sessions (' + IdColumn + ', company_id VARCHAR(36) NOT NULL, ' +
      'establishment_id VARCHAR(36) NOT NULL, operator_id VARCHAR(36) NOT NULL, business_date VARCHAR(10) NOT NULL, ' +
      'status VARCHAR(10) NOT NULL CHECK (status IN (''open'',''closed'')), opened_at VARCHAR(24) NOT NULL, ' +
      'opening_cents BIGINT NOT NULL CHECK (opening_cents >= 0), opening_note VARCHAR(140), ' +
      'closed_at VARCHAR(24), closed_by VARCHAR(36), closing_note VARCHAR(140), counted_cents BIGINT, ' +
      'expected_cents BIGINT, difference_cents BIGINT, ' +
      'version INTEGER DEFAULT 1 NOT NULL CHECK (version BETWEEN 1 AND 2147483647), ' + Stamps + ', ' +
      'CHECK ((status = ''open'' AND closed_at IS NULL) OR (status = ''closed'' AND closed_at IS NOT NULL ' +
      'AND counted_cents IS NOT NULL AND expected_cents IS NOT NULL AND difference_cents IS NOT NULL)), ' +
      'FOREIGN KEY (establishment_id, company_id) REFERENCES establishments(id, company_id))',
    StampTrigger('cash_sessions'),
    'CREATE UNIQUE INDEX ux_cash_sessions_open ON cash_sessions COMPUTED BY ' +
      '(IIF(status = ''open'', establishment_id || ''|'' || operator_id, NULL))',
    'CREATE INDEX ix_cash_sessions_date ON cash_sessions (establishment_id, business_date)',
    // Fechamento por forma de pagamento: esperado, contado e diferença (contado - esperado).
    'CREATE TABLE cash_session_totals (session_id VARCHAR(36) NOT NULL REFERENCES cash_sessions(id), ' +
      'method VARCHAR(10) NOT NULL, expected_cents BIGINT NOT NULL, ' +
      'counted_cents BIGINT NOT NULL CHECK (counted_cents >= 0), difference_cents BIGINT NOT NULL, ' +
      'CONSTRAINT pk_cash_session_totals PRIMARY KEY (session_id, method))',
    // Movimentos: suprimento e sangria (em dinheiro, com motivo), recebimentos e troco. O rowid
    // (gerador) dá a ordem de lançamento, inclusive entre recebimento e troco do mesmo instante.
    'CREATE SEQUENCE seq_cash_movements',
    'CREATE TABLE cash_movements (' + IdColumn + ', rowid INTEGER NOT NULL UNIQUE, session_id VARCHAR(36) NOT NULL REFERENCES cash_sessions(id), ' +
      'kind VARCHAR(10) NOT NULL CHECK (kind IN (''supply'',''withdrawal'',''payment'',''change'')), ' +
      'method VARCHAR(10) NOT NULL, amount_cents BIGINT NOT NULL CHECK (amount_cents > 0), reason VARCHAR(140), ' +
      'order_id VARCHAR(36) REFERENCES orders(id), payment_id VARCHAR(36) REFERENCES order_payments(id), ' +
      'created_by VARCHAR(36) NOT NULL, created_at VARCHAR(24) NOT NULL, ' +
      'CHECK (kind IN (''payment'',''change'') OR (reason IS NOT NULL AND CHAR_LENGTH(TRIM(reason)) >= 3)))',
    StampTrigger('cash_movements', False, True),
    'CREATE INDEX ix_cash_movements_session ON cash_movements (session_id)',
    // CX-01: todo pagamento novo aponta o caixa aberto de quem recebeu.
    'ALTER TABLE order_payments ADD cash_session_id VARCHAR(36)',
    'ALTER TABLE order_payments ADD CONSTRAINT fk_order_payments_cash FOREIGN KEY (cash_session_id) ' +
      'REFERENCES cash_sessions(id)',
    // Correção da 008: o SELECT ... UNION ALL de literais virou CHAR do maior tamanho e gravou
    // os códigos com espaços à direita ('orders.read       '). O Firebird compara ignorando
    // esses espaços, mas a validação de perfis (Delphi) não, e recusava as permissões.
    'UPDATE role_permissions SET permission_code = TRIM(permission_code) ' +
      'WHERE CHAR_LENGTH(permission_code) <> CHAR_LENGTH(TRIM(permission_code))',
    'UPDATE permissions SET code = TRIM(code) WHERE CHAR_LENGTH(code) <> CHAR_LENGTH(TRIM(code))',
    'INSERT INTO permissions(code, scope_kind) VALUES (''cash.operate'', ''establishment'')',
    'INSERT INTO permissions(code, scope_kind) VALUES (''cash.manage'', ''establishment'')',
    GrantToInstallationRole(['cash.operate', 'cash.manage'])
  ]), TMigration.New(10, '010_payment_methods', Migration010),
    TMigration.New(11, '011_customers', Migration011),
    TMigration.New(12, '012_delivery_and_pickup', Migration012),
    TMigration.New(13, '013_order_options', Migration013),
    TMigration.New(14, '014_printing', Migration014),
    TMigration.New(15, '015_utc_now_fix', Migration015),
    TMigration.New(16, '016_split_and_call_number', Migration016),
    TMigration.New(17, '017_nfce_emission', Migration017),
    TMigration.New(18, '018_table_terminals', Migration018),
    TMigration.New(19, '019_tablet_order_submissions', Migration019),
    TMigration.New(20, '020_service_requests', Migration020),
    TMigration.New(21, '021_tablet_self_open', Migration021),
    TMigration.New(22, '022_tablet_attendance_start', Migration022),
    TMigration.New(23, '023_phase_9_9_pin_hmac_and_mobile_terminals', Migration023),
    TMigration.New(24, '024_production', Migration024),
    TMigration.New(25, '025_production_commercial_pending', Migration025),
    TMigration.New(26, '026_public_panel_and_tracking', Migration026),
    TMigration.New(27, '027_tracking_receipt', Migration027),
    TMigration.New(28, '028_panel_credential_expiry_and_tracking_permissions', Migration028),
    TMigration.New(29, '029_user_email', Migration029),
    TMigration.New(30, '030_stock', Migration030),
    TMigration.New(31, '031_stock_inventory', Migration031),
    TMigration.New(32, '032_suppliers', Migration032),
    TMigration.New(33, '033_people_trysil', Migration033),
    TMigration.New(34, '034_financial_trysil', Migration034),
    TMigration.New(35, '035_floor_trysil', Migration035),
    TMigration.New(36, '036_catalog_trysil', Migration036),
    TMigration.New(37, '037_stock_trysil', Migration037),
    TMigration.New(38, '038_production_trysil', Migration038),
    TMigration.New(39, '039_orders_trysil', Migration039),
    TMigration.New(40, '040_card_payments', Migration040),
    TMigration.New(41, '041_card_manual', Migration041),
    TMigration.New(42, '042_fiscal_reissue', Migration042),
    TMigration.New(43, '043_financial_categories', Migration043),
    TMigration.New(44, '044_payables', Migration044),
    TMigration.New(45, '045_receivables', Migration045),
    TMigration.New(46, '046_financial_report', Migration046),
    TMigration.New(47, '047_supplier_address', Migration047),
    TMigration.New(48, '048_table_tabs', Migration048),
    TMigration.New(49, '049_tablet_free', Migration049),
    TMigration.New(50, '050_product_sizes', Migration050),
    TMigration.New(51, '051_tab_cards', Migration051),
    TMigration.New(52, '052_order_item_moves', Migration052),
    TMigration.New(53, '053_kitchen_flow', Migration053),
    TMigration.New(54, '054_default_data', Migration054),
    TMigration.New(55, '055_staff_roles', Migration055),
    TMigration.New(56, '056_staff_assignments', Migration056)];
end;

end.
