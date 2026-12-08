unit RhemAliceFood.Infrastructure.People.CustomerLedger;

// Persistência da conta-corrente do cliente em SQL parametrizado (Firebird). O saldo atual é o
// balance_cents do último lançamento (maior rowid); a trava na linha do cliente serializa os
// lançamentos (isolamento read committed: depois da trava, o último lançamento está visível).

interface

uses
  System.SysUtils, FireDAC.Comp.Client, RhemAliceFood.Domain.People.Account, RhemAliceFood.Domain.People.Repositories,
  RhemAliceFood.Infrastructure.Core.AppDbContext;

type
  TCustomerLedger = class(TInterfacedObject, ICustomerLedger)
  private
    FConnection: TFDConnection;
    FDbRef: IInterface; // a conexão é do contexto da requisição
  public
    constructor Create(const ADb: TAppDbContext);
    function Find(const ACompanyId, AId: string; out ACustomer: TCustomerAccountInfo): Boolean;
    function Lock(const ACompanyId, AId: string; out ACustomer: TCustomerAccountInfo): Boolean;
    function Balances(const ACompanyId: string): TArray<TCustomerAccountInfo>;
    function Entries(const ACustomerId: string; const ALimit: Integer): TArray<TLedgerEntry>;
    function HasKey(const ACustomerId, AIdempotencyKey: string): Boolean;
    procedure InsertReceipt(const AEntry: TLedgerEntry; const AReference: string);
  end;

// Compartilhadas com o pagamento de comanda (fiado).
function ReadCustomerAccount(const AConnection: TFDConnection; const ACompanyId, AId: string;
  const ALock: Boolean; out ACustomer: TCustomerAccountInfo): Boolean;
procedure InsertLedgerEntry(const AConnection: TFDConnection; const AEntry: TLedgerEntry);

implementation

uses
  System.Variants, Data.DB, FireDAC.Stan.Param;

function Nullable(const AText: string): Variant;
begin
  if AText = '' then Result := Null else Result := AText;
end;

function NewQuery(const AConnection: TFDConnection; const ASql: string): TFDQuery;
begin
  Result := TFDQuery.Create(nil);
  Result.Connection := AConnection;
  Result.SQL.Text := ASql;
end;

function ReadCustomerAccount(const AConnection: TFDConnection; const ACompanyId, AId: string;
  const ALock: Boolean; out ACustomer: TCustomerAccountInfo): Boolean;
var
  Q: TFDQuery;
  Sql: string;
begin
  ACustomer := Default(TCustomerAccountInfo);
  Sql := 'SELECT id, company_id, name, active, credit_limit_cents FROM customers WHERE id = :id AND company_id = :c';
  if ALock then
    Sql := Sql + ' WITH LOCK';
  Q := NewQuery(AConnection, Sql);
  try
    Q.ParamByName('id').AsString := AId;
    Q.ParamByName('c').AsString := ACompanyId;
    Q.Open;
    Result := not Q.Eof;
    if not Result then
      Exit;
    ACustomer.Id := Q.FieldByName('id').AsString;
    ACustomer.CompanyId := Q.FieldByName('company_id').AsString;
    ACustomer.Name := Q.FieldByName('name').AsString;
    ACustomer.Active := Q.FieldByName('active').AsInteger = 1;
    ACustomer.CreditLimitCents := Q.FieldByName('credit_limit_cents').AsLargeInt;
    Q.Close;
    Q.SQL.Text := 'SELECT FIRST 1 balance_cents FROM customer_ledger WHERE customer_id = :id ORDER BY rowid DESC';
    Q.ParamByName('id').AsString := AId;
    Q.Open;
    if not Q.Eof then
      ACustomer.BalanceCents := Q.FieldByName('balance_cents').AsLargeInt;
  finally
    Q.Free;
  end;
end;

procedure InsertLedgerEntry(const AConnection: TFDConnection; const AEntry: TLedgerEntry);
var
  Q: TFDQuery;
begin
  Q := NewQuery(AConnection, 'INSERT INTO customer_ledger (id, company_id, customer_id, kind, amount_cents, ' +
    'balance_cents, establishment_id, order_id, payment_id, payment_method_id, cash_session_id, cash_movement_id, ' +
    'idempotency_key, note, created_by) VALUES (:id, :company, :customer, :kind, :amount, :balance, ' +
    ':establishment, :order_id, :payment_id, :method, :session, :movement, :key, :note, :created_by)');
  try
    Q.Prepare;
    Q.ParamByName('id').AsString := AEntry.Id;
    Q.ParamByName('company').AsString := AEntry.CompanyId;
    Q.ParamByName('customer').AsString := AEntry.CustomerId;
    Q.ParamByName('kind').AsString := TCustomerRules.KindText(AEntry.Kind);
    Q.ParamByName('amount').AsLargeInt := AEntry.AmountCents;
    Q.ParamByName('balance').AsLargeInt := AEntry.BalanceCents;
    Q.ParamByName('establishment').AsString := AEntry.EstablishmentId;
    Q.ParamByName('order_id').Value := Nullable(AEntry.OrderId);
    Q.ParamByName('payment_id').Value := Nullable(AEntry.PaymentId);
    Q.ParamByName('method').Value := Nullable(AEntry.PaymentMethodId);
    Q.ParamByName('session').Value := Nullable(AEntry.CashSessionId);
    Q.ParamByName('movement').Value := Nullable(AEntry.CashMovementId);
    Q.ParamByName('key').Value := Nullable(AEntry.IdempotencyKey);
    Q.ParamByName('note').Value := Nullable(AEntry.Note);
    Q.ParamByName('created_by').AsString := AEntry.CreatedBy;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

{ TCustomerLedger }

constructor TCustomerLedger.Create(const ADb: TAppDbContext);
begin
  inherited Create;
  FDbRef := ADb;
  FConnection := ADb.Connection;
end;

function TCustomerLedger.Find(const ACompanyId, AId: string; out ACustomer: TCustomerAccountInfo): Boolean;
begin
  Result := ReadCustomerAccount(FConnection, ACompanyId, AId, False, ACustomer);
end;

function TCustomerLedger.Lock(const ACompanyId, AId: string; out ACustomer: TCustomerAccountInfo): Boolean;
begin
  Result := ReadCustomerAccount(FConnection, ACompanyId, AId, True, ACustomer);
end;

function TCustomerLedger.Balances(const ACompanyId: string): TArray<TCustomerAccountInfo>;
var
  Q: TFDQuery;
  Customer: TCustomerAccountInfo;
begin
  Result := nil;
  Q := NewQuery(FConnection, 'SELECT * FROM (SELECT c.id, c.name, c.phone, c.active, c.credit_limit_cents, ' +
    'COALESCE((SELECT FIRST 1 l.balance_cents FROM customer_ledger l WHERE l.customer_id = c.id ' +
    'ORDER BY l.rowid DESC), 0) AS balance_cents FROM customers c WHERE c.company_id = :c) a ' +
    'WHERE a.balance_cents <> 0 OR a.credit_limit_cents > 0 ORDER BY a.name, a.id');
  try
    Q.ParamByName('c').AsString := ACompanyId;
    Q.Open;
    while not Q.Eof do
    begin
      Customer := Default(TCustomerAccountInfo);
      Customer.Id := Q.FieldByName('id').AsString;
      Customer.CompanyId := ACompanyId;
      Customer.Name := Q.FieldByName('name').AsString;
      Customer.Phone := Q.FieldByName('phone').AsString;
      Customer.Active := Q.FieldByName('active').AsInteger = 1;
      Customer.CreditLimitCents := Q.FieldByName('credit_limit_cents').AsLargeInt;
      Customer.BalanceCents := Q.FieldByName('balance_cents').AsLargeInt;
      Result := Result + [Customer];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TCustomerLedger.Entries(const ACustomerId: string; const ALimit: Integer): TArray<TLedgerEntry>;
var
  Q: TFDQuery;
  Entry: TLedgerEntry;
begin
  Result := nil;
  Q := NewQuery(FConnection, 'SELECT l.id, l.company_id, l.customer_id, l.kind, l.amount_cents, l.balance_cents, ' +
    'l.establishment_id, l.order_id, l.payment_id, l.payment_method_id, m.code AS method_code, l.cash_session_id, ' +
    'l.cash_movement_id, l.idempotency_key, l.note, l.created_by, l.created_at FROM customer_ledger l ' +
    'LEFT JOIN payment_methods m ON m.id = COALESCE(l.payment_method_id, ' +
    '(SELECT p.payment_method_id FROM order_payments p WHERE p.id = l.payment_id)) ' +
    'WHERE l.customer_id = :id ORDER BY l.rowid DESC FETCH FIRST :n ROWS ONLY');
  try
    Q.ParamByName('id').AsString := ACustomerId;
    Q.ParamByName('n').AsInteger := ALimit;
    Q.Open;
    while not Q.Eof do
    begin
      Entry := Default(TLedgerEntry);
      Entry.Id := Q.FieldByName('id').AsString;
      Entry.CompanyId := Q.FieldByName('company_id').AsString;
      Entry.CustomerId := Q.FieldByName('customer_id').AsString;
      Entry.Kind := TCustomerRules.ParseKind(Q.FieldByName('kind').AsString);
      Entry.AmountCents := Q.FieldByName('amount_cents').AsLargeInt;
      Entry.BalanceCents := Q.FieldByName('balance_cents').AsLargeInt;
      Entry.EstablishmentId := Q.FieldByName('establishment_id').AsString;
      Entry.OrderId := Q.FieldByName('order_id').AsString;
      Entry.PaymentId := Q.FieldByName('payment_id').AsString;
      Entry.PaymentMethodId := Q.FieldByName('payment_method_id').AsString;
      Entry.MethodCode := Q.FieldByName('method_code').AsString;
      Entry.CashSessionId := Q.FieldByName('cash_session_id').AsString;
      Entry.CashMovementId := Q.FieldByName('cash_movement_id').AsString;
      Entry.IdempotencyKey := Q.FieldByName('idempotency_key').AsString;
      Entry.Note := Q.FieldByName('note').AsString;
      Entry.CreatedBy := Q.FieldByName('created_by').AsString;
      Entry.CreatedAt := Q.FieldByName('created_at').AsString;
      Result := Result + [Entry];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TCustomerLedger.HasKey(const ACustomerId, AIdempotencyKey: string): Boolean;
begin
  Result := FConnection.ExecSQLScalar('SELECT COUNT(*) FROM customer_ledger WHERE customer_id = :c AND ' +
    'idempotency_key = :k', [ACustomerId, AIdempotencyKey]) > 0;
end;

procedure TCustomerLedger.InsertReceipt(const AEntry: TLedgerEntry; const AReference: string);
var
  Q: TFDQuery;
  Reason: string;
begin
  // O recebimento entra no caixa como "payment" sem comanda, apontando o cliente.
  Reason := 'Recebimento de fiado';
  if AReference <> '' then
    Reason := Reason + ' (ref. ' + AReference + ')';
  Q := NewQuery(FConnection, 'INSERT INTO cash_movements (id, session_id, kind, method, amount_cents, reason, ' +
    'customer_id, created_by) VALUES (:id, :session, ''payment'', :method, :amount, :reason, :customer, :created_by)');
  try
    Q.Prepare;
    Q.ParamByName('id').AsString := AEntry.CashMovementId;
    Q.ParamByName('session').AsString := AEntry.CashSessionId;
    Q.ParamByName('method').AsString := AEntry.PaymentMethodId;
    Q.ParamByName('amount').AsLargeInt := AEntry.AmountCents;
    Q.ParamByName('reason').AsString := Copy(Reason, 1, 140);
    Q.ParamByName('customer').AsString := AEntry.CustomerId;
    Q.ParamByName('created_by').AsString := AEntry.CreatedBy;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
  InsertLedgerEntry(FConnection, AEntry);
end;

end.
