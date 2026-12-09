unit RhemAliceFood.Infrastructure.Financial.PayableRepository;

// Contas a pagar em SQL parametrizado (Firebird): o saldo do título é a soma das baixas que não
// são estorno nem foram estornadas, e a alteração trava a linha do título.

interface

uses
  System.SysUtils, FireDAC.Comp.Client, RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Financial.Payable,
  RhemAliceFood.Domain.Financial.Repositories, RhemAliceFood.Infrastructure.Core.AppDbContext;

type
  TPayableRepository = class(TInterfacedObject, IPayableRepository)
  private
    FConnection: TFDConnection;
    FDbRef: IInterface; // mantém o contexto da requisição vivo enquanto o repositório existir
    function NewQuery(const ASql: string): TFDQuery;
    function ReadAll(const AQuery: TFDQuery): TArray<TPayable>;
    function StateOf(const ASql, ACompanyId, AId: string): TReferenceState;
  public
    constructor Create(const ADb: TAppDbContext);
    function List(const AEstablishmentId: string; const AFilter: TPayableFilter;
      const ALimit: Integer): TArray<TPayable>;
    function Find(const AEstablishmentId, AId: string; out APayable: TPayable): Boolean;
    function Lock(const AEstablishmentId, AId: string): Boolean;
    function FindByKey(const AEstablishmentId, AKey: string): TArray<TPayable>;
    procedure Insert(const APayable: TPayable; const AKey, ACreatedBy: string);
    procedure Update(const APayable: TPayable);
    procedure Cancel(const APayable: TPayable; const ACancelledBy: string);
    function Payments(const APayableId: string): TArray<TPayablePayment>;
    procedure InsertPayment(const APayment: TPayablePayment);
    function CategoryState(const ACompanyId, AId: string): TReferenceState;
    function SupplierState(const ACompanyId, AId: string): TReferenceState;
    function FindMethod(const ACompanyId, AId: string; out AActive, AIsCash, AOnAccount: Boolean): Boolean;
  end;

implementation

uses
  System.Variants, Data.DB, FireDAC.Stan.Param;

const
  // Baixas que valem: nem estorno nem estornadas.
  Effective = ' FROM payable_payments x WHERE x.payable_id = p.id AND x.reversal_of IS NULL AND NOT EXISTS ' +
    '(SELECT 1 FROM payable_payments r WHERE r.reversal_of = x.id)';
  // Tabela derivada: os filtros de situação usam as somas.
  Source = 'SELECT * FROM (SELECT p.*, c.name AS category_name, c.parent_id AS category_parent_id, ' +
    's.name AS supplier_name, ' +
    'CAST(COALESCE((SELECT SUM(x.amount_cents + x.discount_cents - x.interest_cents - x.fine_cents)' + Effective +
    '), 0) AS BIGINT) AS settled_cents, ' +
    'CAST(COALESCE((SELECT SUM(x.amount_cents)' + Effective + '), 0) AS BIGINT) AS paid_cents ' +
    'FROM payables p JOIN financial_categories c ON c.id = p.category_id ' +
    'LEFT JOIN suppliers s ON s.id = p.supplier_id) q WHERE q.establishment_id = :e';

function Nullable(const AText: string): Variant;
begin
  if AText = '' then Result := Null else Result := AText;
end;

constructor TPayableRepository.Create(const ADb: TAppDbContext);
begin
  inherited Create;
  FDbRef := ADb;
  FConnection := ADb.Connection;
end;

function TPayableRepository.NewQuery(const ASql: string): TFDQuery;
begin
  Result := TFDQuery.Create(nil);
  Result.Connection := FConnection;
  Result.SQL.Text := ASql;
end;

function TPayableRepository.ReadAll(const AQuery: TFDQuery): TArray<TPayable>;
var
  Payable: TPayable;
begin
  AQuery.Open;
  Result := nil;
  while not AQuery.Eof do
  begin
    Payable := Default(TPayable);
    Payable.Id := AQuery.FieldByName('id').AsString;
    Payable.CompanyId := AQuery.FieldByName('company_id').AsString;
    Payable.EstablishmentId := AQuery.FieldByName('establishment_id').AsString;
    Payable.GroupId := AQuery.FieldByName('group_id').AsString;
    Payable.Data.CategoryId := AQuery.FieldByName('category_id').AsString;
    Payable.Data.SupplierId := AQuery.FieldByName('supplier_id').AsString;
    Payable.Data.Description := AQuery.FieldByName('description').AsString;
    Payable.Data.Document := AQuery.FieldByName('document').AsString;
    Payable.Data.DueDate := AQuery.FieldByName('due_date').AsString;
    Payable.Data.CompetenceDate := AQuery.FieldByName('competence_date').AsString;
    Payable.Data.AmountCents := AQuery.FieldByName('amount_cents').AsLargeInt;
    Payable.CategoryName := AQuery.FieldByName('category_name').AsString;
    Payable.SupplierName := AQuery.FieldByName('supplier_name').AsString;
    Payable.Installment := AQuery.FieldByName('installment').AsInteger;
    Payable.Installments := AQuery.FieldByName('installments').AsInteger;
    Payable.Version := AQuery.FieldByName('version').AsInteger;
    Payable.SettledCents := AQuery.FieldByName('settled_cents').AsLargeInt;
    Payable.PaidCents := AQuery.FieldByName('paid_cents').AsLargeInt;
    Payable.CancelledAt := AQuery.FieldByName('cancelled_at').AsString;
    Payable.CancelReason := AQuery.FieldByName('cancel_reason').AsString;
    Result := Result + [Payable];
    AQuery.Next;
  end;
end;

function TPayableRepository.List(const AEstablishmentId: string; const AFilter: TPayableFilter;
  const ALimit: Integer): TArray<TPayable>;
var
  Sql: string;
  Q: TFDQuery;

  procedure Bind(const AName, AValue: string);
  begin
    if AValue <> '' then
      Q.ParamByName(AName).AsString := AValue;
  end;

begin
  Sql := Source;
  if AFilter.Status = 'cancelled' then
    Sql := Sql + ' AND q.cancelled_at IS NOT NULL'
  else if AFilter.Status = 'paid' then
    Sql := Sql + ' AND q.cancelled_at IS NULL AND q.settled_cents >= q.amount_cents'
  else if (AFilter.Status = 'open') or (AFilter.Status = 'overdue') then
    Sql := Sql + ' AND q.cancelled_at IS NULL AND q.settled_cents < q.amount_cents';
  if AFilter.Status = 'overdue' then
    Sql := Sql + ' AND q.due_date < :today';
  if AFilter.DueFrom <> '' then
    Sql := Sql + ' AND q.due_date >= :due_from';
  if AFilter.DueUntil <> '' then
    Sql := Sql + ' AND q.due_date <= :due_until';
  // A categoria principal traz as subcategorias.
  if AFilter.CategoryId <> '' then
    Sql := Sql + ' AND (q.category_id = :category OR q.category_parent_id = :category)';
  if AFilter.SupplierId <> '' then
    Sql := Sql + ' AND q.supplier_id = :supplier';
  if AFilter.Search <> '' then
    Sql := Sql + ' AND POSITION(LOWER(CAST(:q AS VARCHAR(120))) IN LOWER(q.description || '' '' || ' +
      'COALESCE(q.document, '''') || '' '' || COALESCE(q.supplier_name, ''''))) > 0';
  Q := NewQuery(Sql + ' ORDER BY q.due_date, q.description, q.installment, q.id ROWS ' + IntToStr(ALimit));
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    if AFilter.Status = 'overdue' then
      Bind('today', AFilter.Today);
    Bind('due_from', AFilter.DueFrom);
    Bind('due_until', AFilter.DueUntil);
    Bind('category', AFilter.CategoryId);
    Bind('supplier', AFilter.SupplierId);
    Bind('q', AFilter.Search);
    Result := ReadAll(Q);
  finally
    Q.Free;
  end;
end;

function TPayableRepository.Find(const AEstablishmentId, AId: string; out APayable: TPayable): Boolean;
var
  Q: TFDQuery;
  Found: TArray<TPayable>;
begin
  Q := NewQuery(Source + ' AND q.id = :id');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('id').AsString := AId;
    Found := ReadAll(Q);
  finally
    Q.Free;
  end;
  Result := Length(Found) = 1;
  if Result then
    APayable := Found[0]
  else
    APayable := Default(TPayable);
end;

function TPayableRepository.FindByKey(const AEstablishmentId, AKey: string): TArray<TPayable>;
var
  Q: TFDQuery;
begin
  Q := NewQuery(Source + ' AND q.idempotency_key = :k ORDER BY q.installment');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('k').AsString := AKey;
    Result := ReadAll(Q);
  finally
    Q.Free;
  end;
end;

function TPayableRepository.Lock(const AEstablishmentId, AId: string): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewQuery('SELECT id FROM payables WHERE id = :id AND establishment_id = :e WITH LOCK');
  try
    Q.ParamByName('id').AsString := AId;
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.Open;
    Result := not Q.Eof;
  finally
    Q.Free;
  end;
end;

procedure TPayableRepository.Insert(const APayable: TPayable; const AKey, ACreatedBy: string);
var
  Q: TFDQuery;
begin
  Q := NewQuery('INSERT INTO payables (id, company_id, establishment_id, group_id, category_id, supplier_id, ' +
    'description, document, due_date, competence_date, amount_cents, installment, installments, version, ' +
    'idempotency_key, created_by) VALUES (:id, :company, :establishment, :group_id, :category, :supplier, ' +
    ':description, :document, :due_date, :competence, :amount, :installment, :installments, 1, :k, :created_by)');
  try
    Q.Prepare;
    Q.ParamByName('id').AsString := APayable.Id;
    Q.ParamByName('company').AsString := APayable.CompanyId;
    Q.ParamByName('establishment').AsString := APayable.EstablishmentId;
    Q.ParamByName('group_id').AsString := APayable.GroupId;
    Q.ParamByName('category').AsString := APayable.Data.CategoryId;
    Q.ParamByName('supplier').Value := Nullable(APayable.Data.SupplierId);
    Q.ParamByName('description').AsString := APayable.Data.Description;
    Q.ParamByName('document').Value := Nullable(APayable.Data.Document);
    Q.ParamByName('due_date').AsString := APayable.Data.DueDate;
    Q.ParamByName('competence').AsString := APayable.Data.CompetenceDate;
    Q.ParamByName('amount').AsLargeInt := APayable.Data.AmountCents;
    Q.ParamByName('installment').AsInteger := APayable.Installment;
    Q.ParamByName('installments').AsInteger := APayable.Installments;
    Q.ParamByName('k').AsString := AKey;
    Q.ParamByName('created_by').AsString := ACreatedBy;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

procedure TPayableRepository.Update(const APayable: TPayable);
var
  Q: TFDQuery;
begin
  Q := NewQuery('UPDATE payables SET category_id = :category, supplier_id = :supplier, ' +
    'description = :description, document = :document, due_date = :due_date, competence_date = :competence, ' +
    'amount_cents = :amount, version = :version, updated_at = utc_now() WHERE id = :id');
  try
    Q.Prepare;
    Q.ParamByName('category').AsString := APayable.Data.CategoryId;
    Q.ParamByName('supplier').Value := Nullable(APayable.Data.SupplierId);
    Q.ParamByName('description').AsString := APayable.Data.Description;
    Q.ParamByName('document').Value := Nullable(APayable.Data.Document);
    Q.ParamByName('due_date').AsString := APayable.Data.DueDate;
    Q.ParamByName('competence').AsString := APayable.Data.CompetenceDate;
    Q.ParamByName('amount').AsLargeInt := APayable.Data.AmountCents;
    Q.ParamByName('version').AsInteger := APayable.Version;
    Q.ParamByName('id').AsString := APayable.Id;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

procedure TPayableRepository.Cancel(const APayable: TPayable; const ACancelledBy: string);
begin
  FConnection.ExecSQL('UPDATE payables SET cancelled_at = :at, cancelled_by = :cancelled_by, ' +
    'cancel_reason = :reason, version = :version, updated_at = utc_now() WHERE id = :id',
    [APayable.CancelledAt, ACancelledBy, APayable.CancelReason, APayable.Version, APayable.Id]);
end;

function TPayableRepository.Payments(const APayableId: string): TArray<TPayablePayment>;
var
  Q: TFDQuery;
  Payment: TPayablePayment;
begin
  Q := NewQuery('SELECT x.*, m.description AS method_description, ' +
    '(SELECT COUNT(*) FROM payable_payments r WHERE r.reversal_of = x.id) AS reversals ' +
    'FROM payable_payments x LEFT JOIN payment_methods m ON m.id = x.payment_method_id ' +
    'WHERE x.payable_id = :id ORDER BY x.rowid');
  try
    Q.ParamByName('id').AsString := APayableId;
    Q.Open;
    Result := nil;
    while not Q.Eof do
    begin
      Payment := Default(TPayablePayment);
      Payment.Id := Q.FieldByName('id').AsString;
      Payment.PayableId := APayableId;
      Payment.PaidOn := Q.FieldByName('paid_on').AsString;
      Payment.PaymentMethodId := Q.FieldByName('payment_method_id').AsString;
      Payment.MethodDescription := Q.FieldByName('method_description').AsString;
      Payment.Note := Q.FieldByName('note').AsString;
      Payment.ReversalOf := Q.FieldByName('reversal_of').AsString;
      Payment.CashMovementId := Q.FieldByName('cash_movement_id').AsString;
      Payment.IdempotencyKey := Q.FieldByName('idempotency_key').AsString;
      Payment.CreatedBy := Q.FieldByName('created_by').AsString;
      Payment.CreatedAt := Q.FieldByName('created_at').AsString;
      Payment.AmountCents := Q.FieldByName('amount_cents').AsLargeInt;
      Payment.DiscountCents := Q.FieldByName('discount_cents').AsLargeInt;
      Payment.InterestCents := Q.FieldByName('interest_cents').AsLargeInt;
      Payment.FineCents := Q.FieldByName('fine_cents').AsLargeInt;
      Payment.Reversed := Q.FieldByName('reversals').AsInteger > 0;
      Result := Result + [Payment];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TPayableRepository.InsertPayment(const APayment: TPayablePayment);
var
  Q: TFDQuery;
begin
  Q := NewQuery('INSERT INTO payable_payments (id, payable_id, paid_on, payment_method_id, amount_cents, ' +
    'discount_cents, interest_cents, fine_cents, note, reversal_of, cash_movement_id, idempotency_key, ' +
    'created_by) VALUES (:id, :payable, :paid_on, :method, :amount, :discount, :interest, :fine, :note, ' +
    ':reversal_of, :movement, :k, :created_by)');
  try
    Q.Prepare;
    Q.ParamByName('id').AsString := APayment.Id;
    Q.ParamByName('payable').AsString := APayment.PayableId;
    Q.ParamByName('paid_on').AsString := APayment.PaidOn;
    Q.ParamByName('method').Value := Nullable(APayment.PaymentMethodId);
    Q.ParamByName('amount').AsLargeInt := APayment.AmountCents;
    Q.ParamByName('discount').AsLargeInt := APayment.DiscountCents;
    Q.ParamByName('interest').AsLargeInt := APayment.InterestCents;
    Q.ParamByName('fine').AsLargeInt := APayment.FineCents;
    Q.ParamByName('note').Value := Nullable(APayment.Note);
    Q.ParamByName('reversal_of').Value := Nullable(APayment.ReversalOf);
    Q.ParamByName('movement').Value := Nullable(APayment.CashMovementId);
    Q.ParamByName('k').AsString := APayment.IdempotencyKey;
    Q.ParamByName('created_by').AsString := APayment.CreatedBy;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

function TPayableRepository.StateOf(const ASql, ACompanyId, AId: string): TReferenceState;
var
  Found: Variant;
begin
  Found := FConnection.ExecSQLScalar(ASql, [AId, ACompanyId]);
  // Sem linha o FireDAC devolve Empty, não Null.
  if VarIsEmpty(Found) or VarIsNull(Found) then
    Exit(rfMissing);
  if Integer(Found) = 1 then
    Exit(rfActive);
  Result := rfInactive;
end;

function TPayableRepository.CategoryState(const ACompanyId, AId: string): TReferenceState;
begin
  Result := StateOf('SELECT active FROM financial_categories WHERE id = :id AND company_id = :c ' +
    'AND kind = ''expense''', ACompanyId, AId);
end;

function TPayableRepository.SupplierState(const ACompanyId, AId: string): TReferenceState;
begin
  Result := StateOf('SELECT active FROM suppliers WHERE id = :id AND company_id = :c', ACompanyId, AId);
end;

function TPayableRepository.FindMethod(const ACompanyId, AId: string;
  out AActive, AIsCash, AOnAccount: Boolean): Boolean;
var
  Q: TFDQuery;
begin
  AActive := False;
  AIsCash := False;
  AOnAccount := False;
  Q := NewQuery('SELECT active, fiscal_code, on_account FROM payment_methods WHERE id = :id AND company_id = :c');
  try
    Q.ParamByName('id').AsString := AId;
    Q.ParamByName('c').AsString := ACompanyId;
    Q.Open;
    Result := not Q.Eof;
    if Result then
    begin
      AActive := Q.FieldByName('active').AsInteger = 1;
      AIsCash := Q.FieldByName('fiscal_code').AsString = '01';
      AOnAccount := Q.FieldByName('on_account').AsInteger = 1;
    end;
  finally
    Q.Free;
  end;
end;

end.
