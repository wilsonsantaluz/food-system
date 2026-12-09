unit RhemAliceFood.Infrastructure.Financial.ReceivableRepository;

// Taxas (Trysil) e recebíveis (SQL parametrizado). Entram os pagamentos confirmados em formas que
// não são dinheiro, fiado nem "sem pagamento", feitos depois da migração 045.

interface

uses
  System.SysUtils, FireDAC.Comp.Client, Trysil.Types, Trysil.Attributes, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Financial.Receivable, RhemAliceFood.Domain.Financial.Repositories,
  RhemAliceFood.Infrastructure.Core.AppDbContext, RhemAliceFood.Infrastructure.Core.TrysilRepository;

type
  [TTable('card_fee_rules')]
  [TSequence('seq_card_fee_rules')]
  TCardFeeRuleRow = class(TScopedRow)
  public
    [TColumn('payment_method_id')]
    PaymentMethodId: String;
    [TColumn('brand')]
    Brand: TTNullable<String>;
    [TColumn('acquirer')]
    Acquirer: TTNullable<String>;
    [TColumn('min_installments')]
    MinInstallments: Integer;
    [TColumn('max_installments')]
    MaxInstallments: Integer;
    [TColumn('fee_bps')]
    FeeBps: Integer;
    [TColumn('days')]
    Days: Integer;
    [TColumn('valid_from')]
    ValidFrom: TTNullable<String>;
    [TColumn('valid_until')]
    ValidUntil: TTNullable<String>;
  end;

  TCardFeeRuleRepository = class(TRecordRepository<TCardFeeRuleRow, TCardFeeRuleData, TCardFeeRule>,
    IScopedRepository<TCardFeeRule>)
  strict protected
    function ListSpec: TListSpec; override;
    function ReferenceSpec: TArray<TTableReference>; override;
  end;

  TReceivableRepository = class(TInterfacedObject, IReceivableRepository)
  private
    FConnection: TFDConnection;
    FDbRef: IInterface; // mantém o contexto da requisição vivo enquanto o repositório existir
    function NewQuery(const ASql: string): TFDQuery;
    function ReadAll(const AQuery: TFDQuery): TArray<TReceivable>;
  public
    constructor Create(const ADb: TAppDbContext);
    function Rules(const ACompanyId: string): TArray<TCardFeeRuleData>;
    function NewSales(const AEstablishmentId: string; const ALimit: Integer): TArray<TCardSale>;
    procedure CancelRefunded(const AEstablishmentId: string);
    function WithoutRule(const AEstablishmentId: string): TArray<TReceivable>;
    function SaleTotal(const APaymentId: string): Int64;
    procedure UpdateTerms(const AItem: TReceivable);
    function List(const AEstablishmentId: string; const AFilter: TReceivableFilter;
      const ALimit: Integer): TArray<TReceivable>;
    function Find(const AEstablishmentId, AId: string; out AItem: TReceivable): Boolean;
    function FindByKey(const AEstablishmentId, AKey: string; out AItem: TReceivable): Boolean;
    function Lock(const AEstablishmentId, AId: string): Boolean;
    procedure Insert(const AItem: TReceivable; const AKey, ACreatedBy: string);
    procedure SaveState(const AItem: TReceivable);
    procedure AddEvent(const AId, AReceivableId, AKind, ADate: string; const AAmountCents: Int64;
      const AReason, ACreatedBy: string);
    function IncomeCategoryState(const ACompanyId, AId: string): TReferenceState;
  end;

implementation

uses
  System.Variants, Data.DB, FireDAC.Stan.Param, RhemAliceFood.Infrastructure.Core.Database;

const
  Source = 'SELECT r.*, m.description AS method_description, c.name AS category_name FROM receivables r ' +
    'LEFT JOIN payment_methods m ON m.id = r.payment_method_id ' +
    'LEFT JOIN financial_categories c ON c.id = r.category_id WHERE r.establishment_id = :e';

function Nullable(const AText: string): Variant;
begin
  if AText = '' then Result := Null else Result := AText;
end;

function TCardFeeRuleRepository.ListSpec: TListSpec;
begin
  Result.ScopeColumn := 'company_id';
  Result.SearchColumns := ['brand', 'acquirer'];
  Result.SortColumns := ['brand', 'acquirer', 'min_installments', 'fee_bps', 'days'];
  Result.NumericColumns := ['min_installments', 'fee_bps', 'days'];
  Result.FilterColumns := ['payment_method_id'];
  Result.DefaultOrder := 'payment_method_id, min_installments';
end;

function TCardFeeRuleRepository.ReferenceSpec: TArray<TTableReference>;
begin
  Result := [TTableReference.Create('payment_method_id', 'payment_methods')];
end;

constructor TReceivableRepository.Create(const ADb: TAppDbContext);
begin
  inherited Create;
  FDbRef := ADb;
  FConnection := ADb.Connection;
end;

function TReceivableRepository.NewQuery(const ASql: string): TFDQuery;
begin
  Result := TFDQuery.Create(nil);
  Result.Connection := FConnection;
  Result.SQL.Text := ASql;
end;

function TReceivableRepository.Rules(const ACompanyId: string): TArray<TCardFeeRuleData>;
var
  Q: TFDQuery;
  Rule: TCardFeeRuleData;
begin
  Q := NewQuery('SELECT * FROM card_fee_rules WHERE company_id = :c AND active = 1 ORDER BY rowid');
  try
    Q.ParamByName('c').AsString := ACompanyId;
    Q.Open;
    Result := nil;
    while not Q.Eof do
    begin
      Rule.PaymentMethodId := Q.FieldByName('payment_method_id').AsString;
      Rule.Brand := Q.FieldByName('brand').AsString;
      Rule.Acquirer := Q.FieldByName('acquirer').AsString;
      Rule.MinInstallments := Q.FieldByName('min_installments').AsInteger;
      Rule.MaxInstallments := Q.FieldByName('max_installments').AsInteger;
      Rule.FeeBps := Q.FieldByName('fee_bps').AsInteger;
      Rule.Days := Q.FieldByName('days').AsInteger;
      Rule.ValidFrom := Q.FieldByName('valid_from').AsString;
      Rule.ValidUntil := Q.FieldByName('valid_until').AsString;
      Result := Result + [Rule];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TReceivableRepository.NewSales(const AEstablishmentId: string; const ALimit: Integer): TArray<TCardSale>;
var
  Q: TFDQuery;
  Sale: TCardSale;
begin
  Q := NewQuery('SELECT p.id, p.payment_method_id, p.amount_cents - p.change_cents AS amount, o.business_date, ' +
    'o.order_number, i.installments, i.brand, i.acquirer FROM order_payments p ' +
    'JOIN orders o ON o.id = p.order_id JOIN payment_methods m ON m.id = p.payment_method_id ' +
    'LEFT JOIN payment_intents i ON i.payment_id = p.id ' +
    'WHERE o.establishment_id = :e AND p.status = ''confirmed'' AND m.fiscal_code NOT IN (''01'', ''05'', ''90'') ' +
    'AND m.on_account = 0 AND p.created_at >= (SELECT since FROM receivable_start) ' +
    'AND NOT EXISTS (SELECT 1 FROM receivables r WHERE r.payment_id = p.id) ' +
    'ORDER BY p.created_at, p.id ROWS ' + IntToStr(ALimit));
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.Open;
    Result := nil;
    while not Q.Eof do
    begin
      Sale.PaymentId := Q.FieldByName('id').AsString;
      Sale.PaymentMethodId := Q.FieldByName('payment_method_id').AsString;
      Sale.AmountCents := Q.FieldByName('amount').AsLargeInt;
      Sale.SaleDate := Q.FieldByName('business_date').AsString;
      Sale.Description := 'Venda ' + Q.FieldByName('order_number').AsString;
      Sale.Installments := Q.FieldByName('installments').AsInteger;
      if Sale.Installments < 1 then
        Sale.Installments := 1;
      Sale.Brand := Q.FieldByName('brand').AsString;
      Sale.Acquirer := Q.FieldByName('acquirer').AsString;
      Result := Result + [Sale];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TReceivableRepository.CancelRefunded(const AEstablishmentId: string);
begin
  FConnection.ExecSQL('UPDATE receivables SET cancelled_at = utc_now(), cancel_reason = ''Venda estornada'', ' +
    'version = version + 1, updated_at = utc_now() WHERE establishment_id = :e AND cancelled_at IS NULL ' +
    'AND payment_id IN (SELECT p.id FROM order_payments p WHERE p.status = ''refunded'')', [AEstablishmentId]);
end;

function TReceivableRepository.ReadAll(const AQuery: TFDQuery): TArray<TReceivable>;
var
  Item: TReceivable;
begin
  AQuery.Open;
  Result := nil;
  while not AQuery.Eof do
  begin
    Item := Default(TReceivable);
    Item.Id := AQuery.FieldByName('id').AsString;
    Item.CompanyId := AQuery.FieldByName('company_id').AsString;
    Item.EstablishmentId := AQuery.FieldByName('establishment_id').AsString;
    Item.PaymentId := AQuery.FieldByName('payment_id').AsString;
    Item.PaymentMethodId := AQuery.FieldByName('payment_method_id').AsString;
    Item.CategoryId := AQuery.FieldByName('category_id').AsString;
    Item.Description := AQuery.FieldByName('description').AsString;
    Item.Brand := AQuery.FieldByName('brand').AsString;
    Item.Acquirer := AQuery.FieldByName('acquirer').AsString;
    Item.SaleDate := AQuery.FieldByName('sale_date').AsString;
    Item.ExpectedDate := AQuery.FieldByName('expected_date').AsString;
    Item.ReceivedOn := AQuery.FieldByName('received_on').AsString;
    Item.CancelledAt := AQuery.FieldByName('cancelled_at').AsString;
    Item.CancelReason := AQuery.FieldByName('cancel_reason').AsString;
    Item.MethodDescription := AQuery.FieldByName('method_description').AsString;
    Item.CategoryName := AQuery.FieldByName('category_name').AsString;
    Item.GrossCents := AQuery.FieldByName('gross_cents').AsLargeInt;
    Item.FeeCents := AQuery.FieldByName('fee_cents').AsLargeInt;
    Item.ReceivedCents := AQuery.FieldByName('received_cents').AsLargeInt;
    Item.Installment := AQuery.FieldByName('installment').AsInteger;
    Item.Installments := AQuery.FieldByName('installments').AsInteger;
    Item.Version := AQuery.FieldByName('version').AsInteger;
    Item.HasRule := AQuery.FieldByName('has_rule').AsInteger = 1;
    Result := Result + [Item];
    AQuery.Next;
  end;
end;

function TReceivableRepository.WithoutRule(const AEstablishmentId: string): TArray<TReceivable>;
var
  Q: TFDQuery;
begin
  Q := NewQuery(Source + ' AND r.has_rule = 0 AND r.received_on IS NULL AND r.cancelled_at IS NULL ROWS 2000');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Result := ReadAll(Q);
  finally
    Q.Free;
  end;
end;

function TReceivableRepository.SaleTotal(const APaymentId: string): Int64;
begin
  Result := FConnection.ExecSQLScalar('SELECT CAST(SUM(gross_cents) AS BIGINT) FROM receivables ' +
    'WHERE payment_id = :p', [APaymentId]);
end;

procedure TReceivableRepository.UpdateTerms(const AItem: TReceivable);
begin
  FConnection.ExecSQL('UPDATE receivables SET fee_cents = :fee, expected_date = :expected, has_rule = 1, ' +
    'version = version + 1, updated_at = utc_now() WHERE id = :id',
    [AItem.FeeCents, AItem.ExpectedDate, AItem.Id]);
end;

function TReceivableRepository.List(const AEstablishmentId: string; const AFilter: TReceivableFilter;
  const ALimit: Integer): TArray<TReceivable>;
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
    Sql := Sql + ' AND r.cancelled_at IS NOT NULL'
  else if AFilter.Status = 'received' then
    Sql := Sql + ' AND r.cancelled_at IS NULL AND r.received_on IS NOT NULL'
  else if AFilter.Status <> '' then
    Sql := Sql + ' AND r.cancelled_at IS NULL AND r.received_on IS NULL';
  if AFilter.Status = 'late' then
    Sql := Sql + ' AND r.expected_date < :today';
  if AFilter.DateFrom <> '' then
    Sql := Sql + ' AND r.expected_date >= :date_from';
  if AFilter.DateUntil <> '' then
    Sql := Sql + ' AND r.expected_date <= :date_until';
  if AFilter.PaymentMethodId <> '' then
    Sql := Sql + ' AND r.payment_method_id = :method';
  if AFilter.Search <> '' then
    Sql := Sql + ' AND POSITION(LOWER(CAST(:q AS VARCHAR(120))) IN LOWER(r.description || '' '' || ' +
      'COALESCE(r.brand, '''') || '' '' || COALESCE(r.acquirer, ''''))) > 0';
  Q := NewQuery(Sql + ' ORDER BY r.expected_date, r.sale_date, r.description, r.installment, r.id ROWS ' +
    IntToStr(ALimit));
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    if AFilter.Status = 'late' then
      Bind('today', AFilter.Today);
    Bind('date_from', AFilter.DateFrom);
    Bind('date_until', AFilter.DateUntil);
    Bind('method', AFilter.PaymentMethodId);
    Bind('q', AFilter.Search);
    Result := ReadAll(Q);
  finally
    Q.Free;
  end;
end;

function TReceivableRepository.Find(const AEstablishmentId, AId: string; out AItem: TReceivable): Boolean;
var
  Q: TFDQuery;
  Found: TArray<TReceivable>;
begin
  Q := NewQuery(Source + ' AND r.id = :id');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('id').AsString := AId;
    Found := ReadAll(Q);
  finally
    Q.Free;
  end;
  Result := Length(Found) = 1;
  if Result then
    AItem := Found[0]
  else
    AItem := Default(TReceivable);
end;

function TReceivableRepository.FindByKey(const AEstablishmentId, AKey: string; out AItem: TReceivable): Boolean;
var
  Q: TFDQuery;
  Found: TArray<TReceivable>;
begin
  Q := NewQuery(Source + ' AND r.idempotency_key = :k');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('k').AsString := AKey;
    Found := ReadAll(Q);
  finally
    Q.Free;
  end;
  Result := Length(Found) = 1;
  if Result then
    AItem := Found[0]
  else
    AItem := Default(TReceivable);
end;

function TReceivableRepository.Lock(const AEstablishmentId, AId: string): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewQuery('SELECT id FROM receivables WHERE id = :id AND establishment_id = :e WITH LOCK');
  try
    Q.ParamByName('id').AsString := AId;
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.Open;
    Result := not Q.Eof;
  finally
    Q.Free;
  end;
end;

procedure TReceivableRepository.Insert(const AItem: TReceivable; const AKey, ACreatedBy: string);
var
  Q: TFDQuery;
begin
  Q := NewQuery('INSERT INTO receivables (id, company_id, establishment_id, payment_id, payment_method_id, ' +
    'category_id, description, brand, acquirer, sale_date, expected_date, gross_cents, fee_cents, installment, ' +
    'installments, has_rule, version, idempotency_key, created_by) VALUES (:id, :company, :establishment, ' +
    ':payment, :method, :category, :description, :brand, :acquirer, :sale_date, :expected, :gross, :fee, ' +
    ':installment, :installments, :has_rule, 1, :k, :created_by)');
  try
    for var Name in ['payment', 'method', 'category', 'brand', 'acquirer', 'k', 'created_by'] do
      Q.ParamByName(Name).DataType := ftString;
    Q.Prepare;
    Q.ParamByName('id').AsString := AItem.Id;
    Q.ParamByName('company').AsString := AItem.CompanyId;
    Q.ParamByName('establishment').AsString := AItem.EstablishmentId;
    Q.ParamByName('payment').Value := Nullable(AItem.PaymentId);
    Q.ParamByName('method').Value := Nullable(AItem.PaymentMethodId);
    Q.ParamByName('category').Value := Nullable(AItem.CategoryId);
    Q.ParamByName('description').AsString := AItem.Description;
    Q.ParamByName('brand').Value := Nullable(AItem.Brand);
    Q.ParamByName('acquirer').Value := Nullable(AItem.Acquirer);
    Q.ParamByName('sale_date').AsString := AItem.SaleDate;
    Q.ParamByName('expected').AsString := AItem.ExpectedDate;
    Q.ParamByName('gross').AsLargeInt := AItem.GrossCents;
    Q.ParamByName('fee').AsLargeInt := AItem.FeeCents;
    Q.ParamByName('installment').AsInteger := AItem.Installment;
    Q.ParamByName('installments').AsInteger := AItem.Installments;
    Q.ParamByName('has_rule').AsSmallInt := Ord(AItem.HasRule);
    Q.ParamByName('k').Value := Nullable(AKey);
    Q.ParamByName('created_by').Value := Nullable(ACreatedBy);
    try
      Q.ExecSQL;
    except
      // Duas consultas ao mesmo tempo geram o mesmo recebível da venda: vale o primeiro.
      on E: Exception do
        if (AItem.PaymentId = '') or not IsDuplicateKey(E) then
          raise;
    end;
  finally
    Q.Free;
  end;
end;

procedure TReceivableRepository.SaveState(const AItem: TReceivable);
var
  Q: TFDQuery;
begin
  Q := NewQuery('UPDATE receivables SET received_on = :received_on, received_cents = :received, ' +
    'cancelled_at = :cancelled_at, cancel_reason = :reason, version = :version, updated_at = utc_now() ' +
    'WHERE id = :id');
  try
    Q.ParamByName('received_on').DataType := ftString;
    Q.ParamByName('received').DataType := ftLargeint;
    Q.ParamByName('cancelled_at').DataType := ftString;
    Q.ParamByName('reason').DataType := ftString;
    Q.Prepare;
    Q.ParamByName('received_on').Value := Nullable(AItem.ReceivedOn);
    if AItem.ReceivedOn = '' then
      Q.ParamByName('received').Clear
    else
      Q.ParamByName('received').AsLargeInt := AItem.ReceivedCents;
    Q.ParamByName('cancelled_at').Value := Nullable(AItem.CancelledAt);
    Q.ParamByName('reason').Value := Nullable(AItem.CancelReason);
    Q.ParamByName('version').AsInteger := AItem.Version;
    Q.ParamByName('id').AsString := AItem.Id;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

procedure TReceivableRepository.AddEvent(const AId, AReceivableId, AKind, ADate: string; const AAmountCents: Int64;
  const AReason, ACreatedBy: string);
var
  Q: TFDQuery;
begin
  Q := NewQuery('INSERT INTO receivable_events (id, receivable_id, kind, event_date, amount_cents, reason, ' +
    'created_by) VALUES (:id, :receivable, :kind, :event_date, :amount, :reason, :created_by)');
  try
    Q.ParamByName('reason').DataType := ftString;
    Q.Prepare;
    Q.ParamByName('id').AsString := AId;
    Q.ParamByName('receivable').AsString := AReceivableId;
    Q.ParamByName('kind').AsString := AKind;
    Q.ParamByName('event_date').AsString := ADate;
    Q.ParamByName('amount').AsLargeInt := AAmountCents;
    Q.ParamByName('reason').Value := Nullable(AReason);
    Q.ParamByName('created_by').AsString := ACreatedBy;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

function TReceivableRepository.IncomeCategoryState(const ACompanyId, AId: string): TReferenceState;
var
  Found: Variant;
begin
  Found := FConnection.ExecSQLScalar('SELECT active FROM financial_categories WHERE id = :id AND company_id = :c ' +
    'AND kind = ''income''', [AId, ACompanyId]);
  if VarIsEmpty(Found) or VarIsNull(Found) then
    Exit(rfMissing);
  if Integer(Found) = 1 then
    Exit(rfActive);
  Result := rfInactive;
end;

end.
