unit RhemAliceFood.Infrastructure.Repositories.Orders;

// Persistência das comandas em SQL parametrizado (Firebird). A numeração diária usa
// order_counters com UPDATE ... RETURNING (a linha do contador serializa as aberturas).

interface

uses
  System.SysUtils, FireDAC.Comp.Client, RhemAliceFood.Application.Services.Orders,
  RhemAliceFood.Domain.Rules.Orders, RhemAliceFood.Domain.Rules.Customers;

type
  TOrderRepository = class(TInterfacedObject, IOrderRepository)
  private
    FConnection: TFDConnection;
    function NewQuery(const ASql: string): TFDQuery;
    procedure ReadOrder(const AQuery: TFDQuery; out AOrder: TOrder);
    procedure LoadDetails(var AOrder: TOrder);
  public
    constructor Create(const AConnection: TFDConnection);
    function NextNumber(const AEstablishmentId, ABusinessDate: string): Integer;
    function TableIsUsable(const AEstablishmentId, ATableId: string): Boolean;
    function ServiceFeeBps(const AEstablishmentId: string): Integer;
    function ServiceFeeExempt(const ACompanyId, AProductId: string): Boolean;
    procedure Insert(const AOrder: TOrder);
    function Lock(const AEstablishmentId, AId: string): Boolean;
    function Find(const AEstablishmentId, AId: string; const ADetails: Boolean; out AOrder: TOrder): Boolean;
    function List(const AEstablishmentId, AStatus: string): TArray<TOrder>;
    procedure Update(const AOrder: TOrder);
    procedure InsertItem(const AOrderId, ACompanyId: string; const AItem: TOrderItem);
    procedure CancelItem(const AOrderId, AItemId, AUserId, AReason, AAt: string);
    function MarkSent(const AOrderId, AAt: string): Integer;
    function LockOpenCashSession(const AEstablishmentId, AUserId: string): string;
    function FindPaymentMethod(const ACompanyId, AId: string; out AMethod: TPaymentMethodInfo): Boolean;
    function CashMethodId(const ACompanyId: string): string;
    procedure InsertPayment(const AOrderId: string; const APayment: TOrderPayment; const AChangeMethodId: string);
    function LockCustomer(const ACompanyId, AId: string; out ACustomer: TCustomerAccountInfo): Boolean;
    procedure InsertLedgerEntry(const AEntry: TLedgerEntry);
  end;

// Forma 01 (dinheiro) da empresa, a gaveta do caixa ('' se não houver). Usada também pelo caixa.
function CashPaymentMethodId(const AConnection: TFDConnection; const ACompanyId: string): string;

implementation

uses
  System.Variants, Data.DB, FireDAC.Stan.Param, RhemAliceFood.Infrastructure.Context.Database,
  RhemAliceFood.Infrastructure.Repositories.Customers;

const
  OrderColumns = 'o.id, o.company_id, o.establishment_id, o.business_date, o.order_number, o.channel, ' +
    'o.table_id, t.identification AS table_identification, o.status, o.people, o.customer_document, ' +
    'o.opened_by, o.closed_by, o.opened_at, o.closed_at, o.paid_at, o.subtotal_cents, o.service_fee_bps, ' +
    'o.service_fee_cents, o.discount_cents, o.discount_reason, o.total_cents, o.paid_cents, o.change_cents, ' +
    'o.cancel_reason, o.version';
  OrderFrom = ' FROM orders o LEFT JOIN dining_tables t ON t.id = o.table_id';

function Nullable(const AText: string): Variant;
begin
  if AText = '' then Result := Null else Result := AText;
end;

function CashPaymentMethodId(const AConnection: TFDConnection; const ACompanyId: string): string;
var
  Value: Variant;
begin
  // ux_payment_methods_cash garante no máximo uma forma 01 por empresa.
  Value := AConnection.ExecSQLScalar('SELECT id FROM payment_methods WHERE company_id = :c AND fiscal_code = ''01''',
    [ACompanyId]);
  if VarIsNull(Value) or VarIsEmpty(Value) then
    Result := ''
  else
    Result := Value;
end;

constructor TOrderRepository.Create(const AConnection: TFDConnection);
begin
  inherited Create;
  FConnection := AConnection;
end;

function TOrderRepository.NewQuery(const ASql: string): TFDQuery;
begin
  Result := TFDQuery.Create(nil);
  Result.Connection := FConnection;
  Result.SQL.Text := ASql;
end;

function TOrderRepository.NextNumber(const AEstablishmentId, ABusinessDate: string): Integer;
var
  Value: Variant;
  Attempt: Integer;
begin
  for Attempt := 1 to 3 do
  begin
    Value := FConnection.ExecSQLScalar('UPDATE order_counters SET last_number = last_number + 1 ' +
      'WHERE establishment_id = :e AND business_date = :d RETURNING last_number', [AEstablishmentId, ABusinessDate]);
    if not VarIsNull(Value) and not VarIsEmpty(Value) then
      Exit(Value);
    try
      FConnection.ExecSQL('INSERT INTO order_counters(establishment_id, business_date, last_number) ' +
        'VALUES (:e, :d, 1)', [AEstablishmentId, ABusinessDate]);
      Exit(1);
    except
      on E: Exception do
        if not IsDuplicateKey(E) then
          raise; // outra abertura criou o contador ao mesmo tempo: incrementa na próxima volta
    end;
  end;
  raise EOrderConflict.Create('order_number_busy');
end;

function TOrderRepository.TableIsUsable(const AEstablishmentId, ATableId: string): Boolean;
begin
  Result := FConnection.ExecSQLScalar('SELECT COUNT(*) FROM dining_tables t JOIN rooms r ON r.id = t.room_id ' +
    'WHERE t.id = :id AND t.establishment_id = :e AND t.active = 1 AND r.active = 1',
    [ATableId, AEstablishmentId]) = 1;
end;

function TOrderRepository.ServiceFeeBps(const AEstablishmentId: string): Integer;
begin
  Result := FConnection.ExecSQLScalar('SELECT service_fee_bps FROM establishments WHERE id = :id', [AEstablishmentId]);
end;

function TOrderRepository.ServiceFeeExempt(const ACompanyId, AProductId: string): Boolean;
begin
  Result := FConnection.ExecSQLScalar('SELECT COUNT(*) FROM product_fiscal WHERE company_id = :c AND ' +
    'product_id = :p AND active = 1 AND service_fee_exempt = 1', [ACompanyId, AProductId]) > 0;
end;

procedure TOrderRepository.Insert(const AOrder: TOrder);
var
  Q: TFDQuery;
begin
  Q := NewQuery('INSERT INTO orders (id, company_id, establishment_id, business_date, order_number, channel, ' +
    'table_id, status, people, opened_by, opened_at, service_fee_bps, version) VALUES (:id, :company, ' +
    ':establishment, :business_date, :order_number, :channel, :table_id, :status, :people, :opened_by, ' +
    ':opened_at, :service_fee_bps, 1)');
  try
    Q.Prepare;
    Q.ParamByName('id').AsString := AOrder.Id;
    Q.ParamByName('company').AsString := AOrder.CompanyId;
    Q.ParamByName('establishment').AsString := AOrder.EstablishmentId;
    Q.ParamByName('business_date').AsString := AOrder.BusinessDate;
    Q.ParamByName('order_number').AsInteger := AOrder.Number;
    Q.ParamByName('channel').AsString := AOrder.Channel;
    Q.ParamByName('table_id').Value := Nullable(AOrder.TableId);
    Q.ParamByName('status').AsString := TOrderRules.StatusText(AOrder.Status);
    if AOrder.People > 0 then
      Q.ParamByName('people').AsInteger := AOrder.People
    else
      Q.ParamByName('people').Value := Null;
    Q.ParamByName('opened_by').AsString := AOrder.OpenedBy;
    Q.ParamByName('opened_at').AsString := AOrder.OpenedAt;
    Q.ParamByName('service_fee_bps').AsInteger := AOrder.ServiceFeeBps;
    try
      Q.ExecSQL;
    except
      on E: Exception do
        if IsDuplicateKey(E) then
          raise EOrderConflict.Create('table_occupied')
        else
          raise;
    end;
  finally
    Q.Free;
  end;
end;

function TOrderRepository.Lock(const AEstablishmentId, AId: string): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewQuery('SELECT id FROM orders WHERE id = :id AND establishment_id = :e WITH LOCK');
  try
    Q.ParamByName('id').AsString := AId;
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.Open;
    Result := not Q.Eof;
  finally
    Q.Free;
  end;
end;

procedure TOrderRepository.ReadOrder(const AQuery: TFDQuery; out AOrder: TOrder);
begin
  AOrder := Default(TOrder);
  AOrder.Id := AQuery.FieldByName('id').AsString;
  AOrder.CompanyId := AQuery.FieldByName('company_id').AsString;
  AOrder.EstablishmentId := AQuery.FieldByName('establishment_id').AsString;
  AOrder.BusinessDate := AQuery.FieldByName('business_date').AsString;
  AOrder.Number := AQuery.FieldByName('order_number').AsInteger;
  AOrder.Channel := AQuery.FieldByName('channel').AsString;
  AOrder.TableId := AQuery.FieldByName('table_id').AsString;
  AOrder.TableIdentification := AQuery.FieldByName('table_identification').AsString;
  AOrder.Status := TOrderRules.ParseStatus(AQuery.FieldByName('status').AsString);
  AOrder.People := AQuery.FieldByName('people').AsInteger;
  AOrder.CustomerDocument := AQuery.FieldByName('customer_document').AsString;
  AOrder.OpenedBy := AQuery.FieldByName('opened_by').AsString;
  AOrder.ClosedBy := AQuery.FieldByName('closed_by').AsString;
  AOrder.OpenedAt := AQuery.FieldByName('opened_at').AsString;
  AOrder.ClosedAt := AQuery.FieldByName('closed_at').AsString;
  AOrder.PaidAt := AQuery.FieldByName('paid_at').AsString;
  AOrder.SubtotalCents := AQuery.FieldByName('subtotal_cents').AsLargeInt;
  AOrder.ServiceFeeBps := AQuery.FieldByName('service_fee_bps').AsInteger;
  AOrder.ServiceFeeCents := AQuery.FieldByName('service_fee_cents').AsLargeInt;
  AOrder.DiscountCents := AQuery.FieldByName('discount_cents').AsLargeInt;
  AOrder.DiscountReason := AQuery.FieldByName('discount_reason').AsString;
  AOrder.TotalCents := AQuery.FieldByName('total_cents').AsLargeInt;
  AOrder.PaidCents := AQuery.FieldByName('paid_cents').AsLargeInt;
  AOrder.ChangeCents := AQuery.FieldByName('change_cents').AsLargeInt;
  AOrder.CancelReason := AQuery.FieldByName('cancel_reason').AsString;
  AOrder.Version := AQuery.FieldByName('version').AsInteger;
end;

procedure TOrderRepository.LoadDetails(var AOrder: TOrder);
var
  Q: TFDQuery;
  Item: TOrderItem;
  Payment: TOrderPayment;
begin
  AOrder.Items := nil;
  AOrder.Payments := nil;
  Q := NewQuery('SELECT id, line_number, product_id, code, description, unit_code, quantity, unit_price_cents, ' +
    'total_cents, note, status, service_fee_exempt, created_by, sent_at, cancelled_at, cancel_reason, created_at ' +
    'FROM order_items WHERE order_id = :id ORDER BY line_number');
  try
    Q.ParamByName('id').AsString := AOrder.Id;
    Q.Open;
    while not Q.Eof do
    begin
      Item := Default(TOrderItem);
      Item.Id := Q.FieldByName('id').AsString;
      Item.LineNumber := Q.FieldByName('line_number').AsInteger;
      Item.ProductId := Q.FieldByName('product_id').AsString;
      Item.Code := Q.FieldByName('code').AsString;
      Item.Description := Q.FieldByName('description').AsString;
      Item.UnitCode := Q.FieldByName('unit_code').AsString;
      Item.Quantity := Q.FieldByName('quantity').AsInteger;
      Item.UnitPriceCents := Q.FieldByName('unit_price_cents').AsLargeInt;
      Item.TotalCents := Q.FieldByName('total_cents').AsLargeInt;
      Item.Note := Q.FieldByName('note').AsString;
      Item.Status := TOrderRules.ParseItemStatus(Q.FieldByName('status').AsString);
      Item.ServiceFeeExempt := Q.FieldByName('service_fee_exempt').AsInteger = 1;
      Item.CreatedBy := Q.FieldByName('created_by').AsString;
      Item.SentAt := Q.FieldByName('sent_at').AsString;
      Item.CancelledAt := Q.FieldByName('cancelled_at').AsString;
      Item.CancelReason := Q.FieldByName('cancel_reason').AsString;
      Item.CreatedAt := Q.FieldByName('created_at').AsString;
      AOrder.Items := AOrder.Items + [Item];
      Q.Next;
    end;
    Q.Close;
    Q.SQL.Text := 'SELECT p.id, p.payment_method_id, m.code AS method_code, m.description AS method_description, ' +
      'p.fiscal_code, p.amount_cents, p.change_cents, p.reference, p.note, p.idempotency_key, p.status, ' +
      'p.created_by, p.created_at, p.cash_session_id, p.customer_id FROM order_payments p ' +
      'JOIN payment_methods m ON m.id = p.payment_method_id WHERE p.order_id = :id ORDER BY p.created_at, p.id';
    Q.ParamByName('id').AsString := AOrder.Id;
    Q.Open;
    while not Q.Eof do
    begin
      Payment := Default(TOrderPayment);
      Payment.Id := Q.FieldByName('id').AsString;
      Payment.PaymentMethodId := Q.FieldByName('payment_method_id').AsString;
      Payment.MethodCode := Q.FieldByName('method_code').AsString;
      Payment.MethodDescription := Q.FieldByName('method_description').AsString;
      Payment.FiscalCode := Q.FieldByName('fiscal_code').AsString;
      Payment.Note := Q.FieldByName('note').AsString;
      Payment.AmountCents := Q.FieldByName('amount_cents').AsLargeInt;
      Payment.ChangeCents := Q.FieldByName('change_cents').AsLargeInt;
      Payment.Reference := Q.FieldByName('reference').AsString;
      Payment.IdempotencyKey := Q.FieldByName('idempotency_key').AsString;
      Payment.Status := Q.FieldByName('status').AsString;
      Payment.CreatedBy := Q.FieldByName('created_by').AsString;
      Payment.CreatedAt := Q.FieldByName('created_at').AsString;
      Payment.CashSessionId := Q.FieldByName('cash_session_id').AsString;
      Payment.CustomerId := Q.FieldByName('customer_id').AsString;
      AOrder.Payments := AOrder.Payments + [Payment];
      Q.Next;
    end;
    Q.Close;
    Q.SQL.Text := 'SELECT FIRST 1 id, status, series, doc_number, access_key FROM fiscal_documents ' +
      'WHERE order_id = :id ORDER BY created_at DESC, id';
    Q.ParamByName('id').AsString := AOrder.Id;
    Q.Open;
    AOrder.Fiscal := Default(TOrderFiscal);
    if not Q.Eof then
    begin
      AOrder.Fiscal.Present := True;
      AOrder.Fiscal.DocumentId := Q.FieldByName('id').AsString;
      AOrder.Fiscal.Status := Q.FieldByName('status').AsString;
      AOrder.Fiscal.Series := Q.FieldByName('series').AsInteger;
      AOrder.Fiscal.Number := Q.FieldByName('doc_number').AsInteger;
      AOrder.Fiscal.AccessKey := Q.FieldByName('access_key').AsString;
    end;
  finally
    Q.Free;
  end;
end;

function TOrderRepository.Find(const AEstablishmentId, AId: string; const ADetails: Boolean;
  out AOrder: TOrder): Boolean;
var
  Q: TFDQuery;
begin
  AOrder := Default(TOrder);
  Q := NewQuery('SELECT ' + OrderColumns + OrderFrom + ' WHERE o.id = :id AND o.establishment_id = :e');
  try
    Q.ParamByName('id').AsString := AId;
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.Open;
    Result := not Q.Eof;
    if Result then
      ReadOrder(Q, AOrder);
  finally
    Q.Free;
  end;
  if Result and ADetails then
    LoadDetails(AOrder);
end;

function TOrderRepository.List(const AEstablishmentId, AStatus: string): TArray<TOrder>;
var
  Q: TFDQuery;
  Order: TOrder;
  Sql: string;
begin
  // Sem filtro: comandas em andamento (abertas e em fechamento) mais as do dia.
  Sql := 'SELECT ' + OrderColumns + OrderFrom + ' WHERE o.establishment_id = :e';
  if AStatus <> '' then
    Sql := Sql + ' AND o.status = :status'
  else
    Sql := Sql + ' AND (o.status IN (''open'', ''closing'') OR o.business_date = :today)';
  Q := NewQuery(Sql + ' ORDER BY o.business_date DESC, o.order_number DESC FETCH FIRST 500 ROWS ONLY');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    if AStatus <> '' then
      Q.ParamByName('status').AsString := AStatus
    else
      Q.ParamByName('today').AsString := LocalBusinessDate;
    Q.Open;
    Result := nil;
    while not Q.Eof do
    begin
      ReadOrder(Q, Order);
      Result := Result + [Order];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TOrderRepository.Update(const AOrder: TOrder);
var
  Q: TFDQuery;
begin
  Q := NewQuery('UPDATE orders SET table_id = :table_id, status = :status, customer_document = :customer_document, ' +
    'closed_by = :closed_by, closed_at = :closed_at, paid_at = :paid_at, subtotal_cents = :subtotal, ' +
    'service_fee_bps = :fee_bps, service_fee_cents = :fee, discount_cents = :discount, ' +
    'discount_reason = :discount_reason, total_cents = :total, paid_cents = :paid, change_cents = :change, ' +
    'cancel_reason = :cancel_reason, version = :version, updated_at = utc_now() WHERE id = :id');
  try
    Q.Prepare;
    Q.ParamByName('table_id').Value := Nullable(AOrder.TableId);
    Q.ParamByName('status').AsString := TOrderRules.StatusText(AOrder.Status);
    Q.ParamByName('customer_document').Value := Nullable(AOrder.CustomerDocument);
    Q.ParamByName('closed_by').Value := Nullable(AOrder.ClosedBy);
    Q.ParamByName('closed_at').Value := Nullable(AOrder.ClosedAt);
    Q.ParamByName('paid_at').Value := Nullable(AOrder.PaidAt);
    Q.ParamByName('subtotal').AsLargeInt := AOrder.SubtotalCents;
    Q.ParamByName('fee_bps').AsInteger := AOrder.ServiceFeeBps;
    Q.ParamByName('fee').AsLargeInt := AOrder.ServiceFeeCents;
    Q.ParamByName('discount').AsLargeInt := AOrder.DiscountCents;
    Q.ParamByName('discount_reason').Value := Nullable(AOrder.DiscountReason);
    Q.ParamByName('total').AsLargeInt := AOrder.TotalCents;
    Q.ParamByName('paid').AsLargeInt := AOrder.PaidCents;
    Q.ParamByName('change').AsLargeInt := AOrder.ChangeCents;
    Q.ParamByName('cancel_reason').Value := Nullable(AOrder.CancelReason);
    Q.ParamByName('version').AsInteger := AOrder.Version;
    Q.ParamByName('id').AsString := AOrder.Id;
    try
      Q.ExecSQL;
    except
      on E: Exception do
        if IsDuplicateKey(E) then
          raise EOrderConflict.Create('table_occupied')
        else
          raise;
    end;
  finally
    Q.Free;
  end;
end;

procedure TOrderRepository.InsertItem(const AOrderId, ACompanyId: string; const AItem: TOrderItem);
var
  Q: TFDQuery;
begin
  // A comanda está travada pelo chamador: MAX(line_number) + 1 não disputa com outro garçom.
  Q := NewQuery('INSERT INTO order_items (id, order_id, line_number, company_id, product_id, code, description, ' +
    'unit_code, quantity, unit_price_cents, total_cents, note, status, service_fee_exempt, created_by) ' +
    'VALUES (:id, :order_id, (SELECT COALESCE(MAX(line_number), 0) + 1 FROM order_items WHERE order_id = :order_id2), ' +
    ':company, :product, :code, :description, :unit_code, :quantity, :unit_price, :total, :note, ''pending'', ' +
    ':exempt, :created_by)');
  try
    Q.Prepare;
    Q.ParamByName('id').AsString := AItem.Id;
    Q.ParamByName('order_id').AsString := AOrderId;
    Q.ParamByName('order_id2').AsString := AOrderId;
    Q.ParamByName('company').AsString := ACompanyId;
    Q.ParamByName('product').AsString := AItem.ProductId;
    Q.ParamByName('code').AsString := AItem.Code;
    Q.ParamByName('description').AsString := AItem.Description;
    Q.ParamByName('unit_code').AsString := AItem.UnitCode;
    Q.ParamByName('quantity').AsInteger := AItem.Quantity;
    Q.ParamByName('unit_price').AsLargeInt := AItem.UnitPriceCents;
    Q.ParamByName('total').AsLargeInt := AItem.TotalCents;
    Q.ParamByName('note').Value := Nullable(AItem.Note);
    Q.ParamByName('exempt').Value := Ord(AItem.ServiceFeeExempt);
    Q.ParamByName('created_by').AsString := AItem.CreatedBy;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

procedure TOrderRepository.CancelItem(const AOrderId, AItemId, AUserId, AReason, AAt: string);
var
  Q: TFDQuery;
begin
  Q := NewQuery('UPDATE order_items SET status = ''cancelled'', cancelled_by = :user_id, cancelled_at = :at, ' +
    'cancel_reason = :reason, updated_at = utc_now() WHERE id = :id AND order_id = :order_id');
  try
    Q.Prepare;
    Q.ParamByName('user_id').AsString := AUserId;
    Q.ParamByName('at').AsString := AAt;
    Q.ParamByName('reason').Value := Nullable(AReason);
    Q.ParamByName('id').AsString := AItemId;
    Q.ParamByName('order_id').AsString := AOrderId;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

function TOrderRepository.MarkSent(const AOrderId, AAt: string): Integer;
begin
  Result := FConnection.ExecSQL('UPDATE order_items SET status = ''sent'', sent_at = :at, updated_at = utc_now() ' +
    'WHERE order_id = :id AND status = ''pending''', [AAt, AOrderId]);
end;

function TOrderRepository.LockOpenCashSession(const AEstablishmentId, AUserId: string): string;
var
  Q: TFDQuery;
begin
  Q := NewQuery('SELECT id FROM cash_sessions WHERE establishment_id = :e AND operator_id = :u AND ' +
    'status = ''open'' WITH LOCK');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('u').AsString := AUserId;
    Q.Open;
    if Q.Eof then
      Result := ''
    else
      Result := Q.FieldByName('id').AsString;
  finally
    Q.Free;
  end;
end;

function TOrderRepository.FindPaymentMethod(const ACompanyId, AId: string; out AMethod: TPaymentMethodInfo): Boolean;
var
  Q: TFDQuery;
begin
  AMethod := Default(TPaymentMethodInfo);
  Q := NewQuery('SELECT id, code, description, fiscal_code, active, requires_reference, allows_change, on_account ' +
    'FROM payment_methods WHERE id = :id AND company_id = :c');
  try
    Q.ParamByName('id').AsString := AId;
    Q.ParamByName('c').AsString := ACompanyId;
    Q.Open;
    Result := not Q.Eof;
    if Result then
    begin
      AMethod.Id := Q.FieldByName('id').AsString;
      AMethod.Code := Q.FieldByName('code').AsString;
      AMethod.Description := Q.FieldByName('description').AsString;
      AMethod.FiscalCode := Q.FieldByName('fiscal_code').AsString;
      AMethod.Active := Q.FieldByName('active').AsInteger = 1;
      AMethod.RequiresReference := Q.FieldByName('requires_reference').AsInteger = 1;
      AMethod.AllowsChange := Q.FieldByName('allows_change').AsInteger = 1;
      AMethod.OnAccount := Q.FieldByName('on_account').AsInteger = 1;
    end;
  finally
    Q.Free;
  end;
end;

function TOrderRepository.CashMethodId(const ACompanyId: string): string;
begin
  Result := CashPaymentMethodId(FConnection, ACompanyId);
end;

procedure TOrderRepository.InsertPayment(const AOrderId: string; const APayment: TOrderPayment;
  const AChangeMethodId: string);
const
  MovementSql = 'INSERT INTO cash_movements (id, session_id, kind, method, amount_cents, order_id, payment_id, ' +
    'created_by) VALUES (:id, :session, :kind, :method, :amount, :order_id, :payment_id, :created_by)';
var
  Q: TFDQuery;

  procedure Movement(const AKind, AMethod: string; const AAmount: Int64);
  begin
    Q.SQL.Text := MovementSql;
    Q.Prepare;
    Q.ParamByName('id').AsString := LowerCase(TGUID.NewGuid.ToString.Substring(1, 36));
    Q.ParamByName('session').AsString := APayment.CashSessionId;
    Q.ParamByName('kind').AsString := AKind;
    Q.ParamByName('method').AsString := AMethod;
    Q.ParamByName('amount').AsLargeInt := AAmount;
    Q.ParamByName('order_id').AsString := AOrderId;
    Q.ParamByName('payment_id').AsString := APayment.Id;
    Q.ParamByName('created_by').AsString := APayment.CreatedBy;
    Q.ExecSQL;
  end;

begin
  Q := NewQuery('INSERT INTO order_payments (id, order_id, payment_method_id, fiscal_code, amount_cents, ' +
    'change_cents, reference, note, idempotency_key, created_by, cash_session_id, customer_id) VALUES (:id, ' +
    ':order_id, :method, :fiscal_code, :amount, :change, :reference, :note, :key, :created_by, :cash_session_id, ' +
    ':customer_id)');
  try
    Q.Prepare;
    Q.ParamByName('id').AsString := APayment.Id;
    Q.ParamByName('order_id').AsString := AOrderId;
    Q.ParamByName('method').AsString := APayment.PaymentMethodId;
    Q.ParamByName('fiscal_code').AsString := APayment.FiscalCode;
    Q.ParamByName('note').Value := Nullable(APayment.Note);
    Q.ParamByName('amount').AsLargeInt := APayment.AmountCents;
    Q.ParamByName('change').AsLargeInt := APayment.ChangeCents;
    Q.ParamByName('reference').Value := Nullable(APayment.Reference);
    Q.ParamByName('key').AsString := APayment.IdempotencyKey;
    Q.ParamByName('created_by').AsString := APayment.CreatedBy;
    Q.ParamByName('cash_session_id').AsString := APayment.CashSessionId;
    Q.ParamByName('customer_id').Value := Nullable(APayment.CustomerId);
    Q.ExecSQL;
    // Movimentos do caixa: o valor recebido na forma do pagamento; o troco sai da gaveta.
    // Fiado (com cliente) não entra no caixa: vira débito na conta-corrente do cliente.
    if APayment.CustomerId = '' then
      Movement('payment', APayment.PaymentMethodId, APayment.AmountCents);
    if APayment.ChangeCents > 0 then
      Movement('change', AChangeMethodId, APayment.ChangeCents);
  finally
    Q.Free;
  end;
end;

function TOrderRepository.LockCustomer(const ACompanyId, AId: string; out ACustomer: TCustomerAccountInfo): Boolean;
begin
  Result := ReadCustomerAccount(FConnection, ACompanyId, AId, True, ACustomer);
end;

procedure TOrderRepository.InsertLedgerEntry(const AEntry: TLedgerEntry);
begin
  RhemAliceFood.Infrastructure.Repositories.Customers.InsertLedgerEntry(FConnection, AEntry);
end;

end.
