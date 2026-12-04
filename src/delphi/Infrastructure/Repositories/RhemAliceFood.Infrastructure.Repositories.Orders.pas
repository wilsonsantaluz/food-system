unit RhemAliceFood.Infrastructure.Repositories.Orders;

// Persistência das comandas em SQL parametrizado (Firebird). A numeração diária usa
// order_counters com UPDATE ... RETURNING (a linha do contador serializa as aberturas).

interface

uses
  System.SysUtils, FireDAC.Comp.Client, RhemAliceFood.Application.Services.Orders,
  RhemAliceFood.Domain.Rules.Options, RhemAliceFood.Domain.Rules.Orders, RhemAliceFood.Domain.Rules.Customers;

type
  TOrderRepository = class(TInterfacedObject, IOrderRepository)
  private
    FConnection: TFDConnection;
    function NewQuery(const ASql: string): TFDQuery;
    procedure ReadOrder(const AQuery: TFDQuery; out AOrder: TOrder);
    procedure LoadDetails(var AOrder: TOrder);
    procedure SetDetailParams(const AQuery: TFDQuery; const AOrder: TOrder);
  public
    constructor Create(const AConnection: TFDConnection);
    function NextNumber(const AEstablishmentId, ABusinessDate: string): Integer;
    function NextCallNumber(const AEstablishmentId, ABusinessDate: string): Integer;
    function TableIsUsable(const AEstablishmentId, ATableId: string): Boolean;
    function ServiceFeeBps(const AEstablishmentId: string): Integer;
    function ServiceFeeExempt(const ACompanyId, AProductId: string): Boolean;
    procedure Insert(const AOrder: TOrder);
    function Lock(const AEstablishmentId, AId: string): Boolean;
    function Find(const AEstablishmentId, AId: string; const ADetails: Boolean; out AOrder: TOrder): Boolean;
    function List(const AEstablishmentId, AStatus, AChannel, ATableId: string; const ALimit: Integer): TArray<TOrder>;
    procedure Update(const AOrder: TOrder);
    procedure InsertItem(const AOrderId, ACompanyId: string; const AItem: TOrderItem);
    procedure CancelItem(const AOrderId, AItemId, AUserId, AReason, AAt: string);
    procedure UpdateItemQuantity(const AOrderId, AItemId: string; const AQuantity: Integer;
      const ATotalCents: Int64);
    function OptionGroups(const ACompanyId, AProductId: string): TArray<TOptionGroup>;
    function MarkSent(const AOrderId, AAt: string): Integer;
    function LockOpenCashSession(const AEstablishmentId, AUserId: string): string;
    function FindPaymentMethod(const ACompanyId, AId: string; out AMethod: TPaymentMethodInfo): Boolean;
    function CashMethodId(const ACompanyId: string): string;
    procedure InsertPayment(const AOrderId: string; const APayment: TOrderPayment; const AChangeMethodId: string);
    function LockCustomer(const ACompanyId, AId: string; out ACustomer: TCustomerAccountInfo): Boolean;
    procedure InsertLedgerEntry(const AEntry: TLedgerEntry);
    function FindCustomerContact(const ACompanyId, AId: string; out AContact: TCustomerContact): Boolean;
    function FindCustomerAddress(const ACompanyId, ACustomerId, AId: string; out AAddress: TDeliveryAddress): Boolean;
    function FindDeliveryZone(const AEstablishmentId, AId: string; out AZone: TDeliveryZoneInfo): Boolean;
    function UserIsActive(const AUserId: string): Boolean;
    procedure InsertStage(const AOrderId: string; const AEntry: TOrderStageEntry);
    function CurrentTableOrder(const AEstablishmentId, ATableId: string): string;
    function FindSubmission(const ATerminalId, AKey: string; out ARow: TTabletSubmissionRow): Boolean;
    procedure InsertSubmission(const ARow: TTabletSubmissionRow);
    function MarkSubmissionSent(const AOrderId, ASubmissionId, AAt: string): Integer;
    function TabletSelfOpen(const AEstablishmentId: string): Boolean;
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
    'o.cancel_reason, o.version, o.customer_id, o.customer_name, o.customer_phone, o.address_id, ' +
    'o.delivery_zip_code, o.delivery_street, o.delivery_number, o.delivery_complement, o.delivery_district, ' +
    'o.delivery_city, o.delivery_state, o.delivery_reference, o.delivery_zone_id, ' +
    'z.description AS delivery_zone_description, o.delivery_fee_cents, o.estimated_minutes, o.scheduled_for, ' +
    'o.courier_id, o.attendant_id, o.note, o.stage, o.finish_on_payment, o.call_number';
  OrderFrom = ' FROM orders o LEFT JOIN dining_tables t ON t.id = o.table_id ' +
    'LEFT JOIN delivery_zones z ON z.id = o.delivery_zone_id';
  // Colunas de retirada e entrega (Fase 4), gravadas na abertura e em toda alteração.
  DetailColumns: array[0..22] of string = ('customer_id', 'customer_name', 'customer_phone', 'address_id',
    'delivery_zip_code', 'delivery_street', 'delivery_number', 'delivery_complement', 'delivery_district',
    'delivery_city', 'delivery_state', 'delivery_reference', 'delivery_zone_id', 'delivery_fee_cents',
    'estimated_minutes', 'scheduled_for', 'courier_id', 'attendant_id', 'note', 'stage', 'finish_on_payment',
    'total_cents', 'call_number');

function DetailList(const APrefix, ASeparator: string): string;
var
  Column: string;
begin
  Result := '';
  for Column in DetailColumns do
  begin
    if Result <> '' then
      Result := Result + ', ';
    if ASeparator = '' then
      Result := Result + APrefix + Column
    else
      Result := Result + Column + ASeparator + Column;
  end;
end;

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

function TOrderRepository.NextCallNumber(const AEstablishmentId, ABusinessDate: string): Integer;
var
  Value: Variant;
begin
  Value := FConnection.ExecSQLScalar('UPDATE order_counters SET last_call = last_call + 1 ' +
    'WHERE establishment_id = :e AND business_date = :d RETURNING last_call', [AEstablishmentId, ABusinessDate]);
  if VarIsNull(Value) or VarIsEmpty(Value) then
    raise EOrderConflict.Create('order_number_busy');
  Result := Value;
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
    'table_id, status, people, opened_by, opened_at, service_fee_bps, version, ' + DetailList('', '') +
    ') VALUES (:id, :company, :establishment, :business_date, :order_number, :channel, :table_id, :status, :people, ' +
    ':opened_by, :opened_at, :service_fee_bps, 1, ' + DetailList(':', '') + ')');
  try
    Q.Prepare;
    SetDetailParams(Q, AOrder);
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
  AOrder.CustomerId := AQuery.FieldByName('customer_id').AsString;
  AOrder.CustomerName := AQuery.FieldByName('customer_name').AsString;
  AOrder.CustomerPhone := AQuery.FieldByName('customer_phone').AsString;
  AOrder.AddressId := AQuery.FieldByName('address_id').AsString;
  AOrder.DeliveryAddress.ZipCode := AQuery.FieldByName('delivery_zip_code').AsString;
  AOrder.DeliveryAddress.Street := AQuery.FieldByName('delivery_street').AsString;
  AOrder.DeliveryAddress.Number := AQuery.FieldByName('delivery_number').AsString;
  AOrder.DeliveryAddress.Complement := AQuery.FieldByName('delivery_complement').AsString;
  AOrder.DeliveryAddress.District := AQuery.FieldByName('delivery_district').AsString;
  AOrder.DeliveryAddress.City := AQuery.FieldByName('delivery_city').AsString;
  AOrder.DeliveryAddress.State := AQuery.FieldByName('delivery_state').AsString;
  AOrder.DeliveryAddress.Reference := AQuery.FieldByName('delivery_reference').AsString;
  AOrder.DeliveryZoneId := AQuery.FieldByName('delivery_zone_id').AsString;
  AOrder.DeliveryZoneDescription := AQuery.FieldByName('delivery_zone_description').AsString;
  AOrder.DeliveryFeeCents := AQuery.FieldByName('delivery_fee_cents').AsLargeInt;
  if AQuery.FieldByName('estimated_minutes').IsNull then
    AOrder.EstimatedMinutes := -1
  else
    AOrder.EstimatedMinutes := AQuery.FieldByName('estimated_minutes').AsInteger;
  AOrder.ScheduledFor := AQuery.FieldByName('scheduled_for').AsString;
  AOrder.CourierId := AQuery.FieldByName('courier_id').AsString;
  AOrder.AttendantId := AQuery.FieldByName('attendant_id').AsString;
  AOrder.Note := AQuery.FieldByName('note').AsString;
  AOrder.Stage := AQuery.FieldByName('stage').AsString;
  AOrder.FinishOnPayment := AQuery.FieldByName('finish_on_payment').AsInteger = 1;
  AOrder.CallNumber := AQuery.FieldByName('call_number').AsString;
end;

procedure TOrderRepository.SetDetailParams(const AQuery: TFDQuery; const AOrder: TOrder);
begin
  AQuery.ParamByName('customer_id').Value := Nullable(AOrder.CustomerId);
  AQuery.ParamByName('customer_name').Value := Nullable(AOrder.CustomerName);
  AQuery.ParamByName('customer_phone').Value := Nullable(AOrder.CustomerPhone);
  AQuery.ParamByName('address_id').Value := Nullable(AOrder.AddressId);
  AQuery.ParamByName('delivery_zip_code').Value := Nullable(AOrder.DeliveryAddress.ZipCode);
  AQuery.ParamByName('delivery_street').Value := Nullable(AOrder.DeliveryAddress.Street);
  AQuery.ParamByName('delivery_number').Value := Nullable(AOrder.DeliveryAddress.Number);
  AQuery.ParamByName('delivery_complement').Value := Nullable(AOrder.DeliveryAddress.Complement);
  AQuery.ParamByName('delivery_district').Value := Nullable(AOrder.DeliveryAddress.District);
  AQuery.ParamByName('delivery_city').Value := Nullable(AOrder.DeliveryAddress.City);
  AQuery.ParamByName('delivery_state').Value := Nullable(AOrder.DeliveryAddress.State);
  AQuery.ParamByName('delivery_reference').Value := Nullable(AOrder.DeliveryAddress.Reference);
  AQuery.ParamByName('delivery_zone_id').Value := Nullable(AOrder.DeliveryZoneId);
  AQuery.ParamByName('delivery_fee_cents').AsLargeInt := AOrder.DeliveryFeeCents;
  if AOrder.EstimatedMinutes < 0 then
    AQuery.ParamByName('estimated_minutes').Value := Null
  else
    AQuery.ParamByName('estimated_minutes').Value := AOrder.EstimatedMinutes;
  AQuery.ParamByName('scheduled_for').Value := Nullable(AOrder.ScheduledFor);
  AQuery.ParamByName('courier_id').Value := Nullable(AOrder.CourierId);
  AQuery.ParamByName('attendant_id').Value := Nullable(AOrder.AttendantId);
  AQuery.ParamByName('note').Value := Nullable(AOrder.Note);
  AQuery.ParamByName('stage').Value := Nullable(AOrder.Stage);
  AQuery.ParamByName('finish_on_payment').Value := Ord(AOrder.FinishOnPayment);
  AQuery.ParamByName('total_cents').AsLargeInt := AOrder.TotalCents;
  AQuery.ParamByName('call_number').Value := Nullable(AOrder.CallNumber);
end;

procedure TOrderRepository.LoadDetails(var AOrder: TOrder);
var
  Q: TFDQuery;
  Item: TOrderItem;
  Payment: TOrderPayment;
  Stage: TOrderStageEntry;
  PaidItem: TPaymentItem;
  I: Integer;
begin
  AOrder.Items := nil;
  AOrder.Payments := nil;
  Q := NewQuery('SELECT id, parent_item_id, kind, option_id, line_number, product_id, code, description, unit_code, quantity, unit_price_cents, ' +
    'total_cents, note, status, service_fee_exempt, created_by, sent_at, cancelled_at, cancel_reason, created_at, ' +
    'origin, submission_id, ' +
    '(SELECT COALESCE(SUM(pi.quantity), 0) FROM payment_items pi JOIN order_payments p ON p.id = pi.payment_id ' +
    'WHERE pi.order_item_id = order_items.id AND p.status = ''confirmed'') AS paid_quantity ' +
    'FROM order_items WHERE order_id = :id ORDER BY line_number');
  try
    Q.ParamByName('id').AsString := AOrder.Id;
    Q.Open;
    while not Q.Eof do
    begin
      Item := Default(TOrderItem);
      Item.Id := Q.FieldByName('id').AsString;
      Item.LineNumber := Q.FieldByName('line_number').AsInteger;
      Item.ParentItemId := Q.FieldByName('parent_item_id').AsString;
      Item.Kind := Q.FieldByName('kind').AsString;
      Item.OptionId := Q.FieldByName('option_id').AsString;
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
      Item.PaidQuantity := Q.FieldByName('paid_quantity').AsInteger;
      Item.Origin := Q.FieldByName('origin').AsString;
      Item.SubmissionId := Q.FieldByName('submission_id').AsString;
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
    // Fase 7: itens quitados por cada pagamento.
    Q.SQL.Text := 'SELECT pi.payment_id, pi.order_item_id, pi.quantity, pi.amount_cents FROM payment_items pi ' +
      'JOIN order_payments p ON p.id = pi.payment_id WHERE p.order_id = :id ORDER BY pi.payment_id, pi.id';
    Q.ParamByName('id').AsString := AOrder.Id;
    Q.Open;
    while not Q.Eof do
    begin
      for I := 0 to High(AOrder.Payments) do
        if AOrder.Payments[I].Id = Q.FieldByName('payment_id').AsString then
        begin
          PaidItem.ItemId := Q.FieldByName('order_item_id').AsString;
          PaidItem.Quantity := Q.FieldByName('quantity').AsInteger;
          PaidItem.AmountCents := Q.FieldByName('amount_cents').AsLargeInt;
          AOrder.Payments[I].Items := AOrder.Payments[I].Items + [PaidItem];
        end;
      Q.Next;
    end;
    Q.Close;
    Q.SQL.Text := 'SELECT stage, courier_id, created_by, created_at FROM order_stages WHERE order_id = :id ' +
      'ORDER BY rowid';
    Q.ParamByName('id').AsString := AOrder.Id;
    Q.Open;
    AOrder.Stages := nil;
    while not Q.Eof do
    begin
      Stage := Default(TOrderStageEntry);
      Stage.Stage := Q.FieldByName('stage').AsString;
      Stage.CourierId := Q.FieldByName('courier_id').AsString;
      Stage.CreatedBy := Q.FieldByName('created_by').AsString;
      Stage.CreatedAt := Q.FieldByName('created_at').AsString;
      AOrder.Stages := AOrder.Stages + [Stage];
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

function TOrderRepository.List(const AEstablishmentId, AStatus, AChannel, ATableId: string;
  const ALimit: Integer): TArray<TOrder>;
var
  Q: TFDQuery;
  Order: TOrder;
  Sql: string;
begin
  // Sem filtro: comandas em andamento (abertas e em fechamento) mais as do dia. "active" é o
  // filtro explícito usado pelo Web para mesas/comandas, sem carregar o dia inteiro no React.
  Sql := 'SELECT ' + OrderColumns + OrderFrom + ' WHERE o.establishment_id = :e';
  if AStatus = 'active' then
    Sql := Sql + ' AND o.status IN (''open'', ''closing'')'
  else if AStatus <> '' then
    Sql := Sql + ' AND o.status = :status'
  else
    Sql := Sql + ' AND (o.status IN (''open'', ''closing'') OR o.business_date = :today)';
  if AChannel <> '' then
    Sql := Sql + ' AND o.channel = :channel';
  if ATableId <> '' then
    Sql := Sql + ' AND o.table_id = :table_id';
  Q := NewQuery(Sql + ' ORDER BY o.business_date DESC, o.order_number DESC FETCH FIRST ' +
    IntToStr(ALimit) + ' ROWS ONLY');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    if (AStatus <> '') and (AStatus <> 'active') then
      Q.ParamByName('status').AsString := AStatus
    else if AStatus = '' then
      Q.ParamByName('today').AsString := LocalBusinessDate;
    if AChannel <> '' then
      Q.ParamByName('channel').AsString := AChannel;
    if ATableId <> '' then
      Q.ParamByName('table_id').AsString := ATableId;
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
    'discount_reason = :discount_reason, paid_cents = :paid, change_cents = :change, ' +
    'cancel_reason = :cancel_reason, version = :version, updated_at = utc_now(), ' + DetailList('', ' = :') +
    ' WHERE id = :id');
  try
    Q.Prepare;
    SetDetailParams(Q, AOrder);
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
    'unit_code, quantity, unit_price_cents, total_cents, note, status, service_fee_exempt, created_by, parent_item_id, kind, option_id, ' +
    'origin, submission_id) ' +
    'VALUES (:id, :order_id, (SELECT COALESCE(MAX(line_number), 0) + 1 FROM order_items WHERE order_id = :order_id2), ' +
    ':company, :product, :code, :description, :unit_code, :quantity, :unit_price, :total, :note, ''pending'', ' +
    ':exempt, :created_by, :parent, :kind, :option_id, :origin, :submission_id)');
  try
    Q.Prepare;
    Q.ParamByName('id').AsString := AItem.Id;
    Q.ParamByName('order_id').AsString := AOrderId;
    Q.ParamByName('order_id2').AsString := AOrderId;
    Q.ParamByName('company').AsString := ACompanyId;
    Q.ParamByName('product').Value := Nullable(AItem.ProductId);
    Q.ParamByName('parent').Value := Nullable(AItem.ParentItemId);
    Q.ParamByName('kind').AsString := AItem.Kind;
    Q.ParamByName('option_id').Value := Nullable(AItem.OptionId);
    Q.ParamByName('code').AsString := AItem.Code;
    Q.ParamByName('description').AsString := AItem.Description;
    Q.ParamByName('unit_code').AsString := AItem.UnitCode;
    Q.ParamByName('quantity').AsInteger := AItem.Quantity;
    Q.ParamByName('unit_price').AsLargeInt := AItem.UnitPriceCents;
    Q.ParamByName('total').AsLargeInt := AItem.TotalCents;
    Q.ParamByName('note').Value := Nullable(AItem.Note);
    Q.ParamByName('exempt').Value := Ord(AItem.ServiceFeeExempt);
    Q.ParamByName('created_by').AsString := AItem.CreatedBy;
    if AItem.Origin = '' then
      Q.ParamByName('origin').AsString := 'staff'
    else
      Q.ParamByName('origin').AsString := AItem.Origin;
    Q.ParamByName('submission_id').Value := Nullable(AItem.SubmissionId);
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

procedure TOrderRepository.UpdateItemQuantity(const AOrderId, AItemId: string; const AQuantity: Integer;
  const ATotalCents: Int64);
var
  Q: TFDQuery;
begin
  Q := NewQuery('UPDATE order_items SET quantity = :quantity, total_cents = :total, updated_at = utc_now() ' +
    'WHERE id = :id AND order_id = :order_id');
  try
    Q.ParamByName('quantity').AsInteger := AQuantity;
    Q.ParamByName('total').AsLargeInt := ATotalCents;
    Q.ParamByName('id').AsString := AItemId;
    Q.ParamByName('order_id').AsString := AOrderId;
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
    'cancel_reason = :reason, updated_at = utc_now() WHERE (id = :id OR parent_item_id = :id) AND order_id = :order_id');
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

function TOrderRepository.OptionGroups(const ACompanyId, AProductId: string): TArray<TOptionGroup>;
var Q, Items: TFDQuery; Group: TOptionGroup; Option: TOptionDefinition;
begin
  Result := nil;
  Q := NewQuery('SELECT g.* FROM product_option_groups l JOIN option_groups g ON ' +
    'g.id = l.option_group_id AND g.company_id = l.company_id WHERE l.company_id = :c ' +
    'AND l.product_id = :p AND l.active = 1 AND g.active = 1 ORDER BY l."POSITION", g.id');
  try
    Q.ParamByName('c').AsString := ACompanyId;
    Q.ParamByName('p').AsString := AProductId;
    Q.Open;
    while not Q.Eof do
    begin
      Group := Default(TOptionGroup);
      Group.Id := Q.FieldByName('id').AsString;
      Group.Question := Q.FieldByName('question').AsString;
      Group.Pricing := Q.FieldByName('pricing').AsString;
      Group.MinAnswers := Q.FieldByName('min_answers').AsInteger;
      Group.MaxAnswers := Q.FieldByName('max_answers').AsInteger;
      Group.MinQuantity := Q.FieldByName('min_quantity').AsInteger;
      Group.MaxQuantity := Q.FieldByName('max_quantity').AsInteger;
      Items := NewQuery('SELECT i.* FROM option_group_items i LEFT JOIN products p ON ' +
        'p.id = i.product_id AND p.company_id = i.company_id WHERE i.company_id = :c AND ' +
        'i.option_group_id = :g AND i.active = 1 AND (i.product_id IS NULL OR p.active = 1) ' +
        'ORDER BY i."POSITION", i.id');
      try
        Items.ParamByName('c').AsString := ACompanyId;
        Items.ParamByName('g').AsString := Group.Id;
        Items.Open;
        while not Items.Eof do
        begin
          Option := Default(TOptionDefinition);
          Option.Id := Items.FieldByName('id').AsString;
          Option.GroupId := Group.Id;
          Option.ProductId := Items.FieldByName('product_id').AsString;
          Option.Description := Items.FieldByName('description').AsString;
          Option.AdditionalCents := Items.FieldByName('additional_cents').AsLargeInt;
          Option.Included := Items.FieldByName('included').AsInteger = 1;
          Group.Options := Group.Options + [Option];
          Items.Next;
        end;
      finally Items.Free; end;
      Result := Result + [Group];
      Q.Next;
    end;
  finally Q.Free; end;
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
  Paid: TPaymentItem;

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
    // Fase 7: itens quitados por este pagamento.
    for Paid in APayment.Items do
    begin
      Q.SQL.Text := 'INSERT INTO payment_items (id, payment_id, order_item_id, quantity, amount_cents) ' +
        'VALUES (:id, :payment_id, :item_id, :quantity, :amount)';
      Q.Prepare;
      Q.ParamByName('id').AsString := LowerCase(TGUID.NewGuid.ToString.Substring(1, 36));
      Q.ParamByName('payment_id').AsString := APayment.Id;
      Q.ParamByName('item_id').AsString := Paid.ItemId;
      Q.ParamByName('quantity').AsInteger := Paid.Quantity;
      Q.ParamByName('amount').AsLargeInt := Paid.AmountCents;
      Q.ExecSQL;
    end;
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

function TOrderRepository.FindCustomerContact(const ACompanyId, AId: string; out AContact: TCustomerContact): Boolean;
var
  Q: TFDQuery;
begin
  AContact := Default(TCustomerContact);
  Q := NewQuery('SELECT id, name, phone, active FROM customers WHERE id = :id AND company_id = :c');
  try
    Q.ParamByName('id').AsString := AId;
    Q.ParamByName('c').AsString := ACompanyId;
    Q.Open;
    Result := not Q.Eof;
    if Result then
    begin
      AContact.Id := Q.FieldByName('id').AsString;
      AContact.Name := Q.FieldByName('name').AsString;
      AContact.Phone := Q.FieldByName('phone').AsString;
      AContact.Active := Q.FieldByName('active').AsInteger = 1;
    end;
  finally
    Q.Free;
  end;
end;

function TOrderRepository.FindCustomerAddress(const ACompanyId, ACustomerId, AId: string;
  out AAddress: TDeliveryAddress): Boolean;
var
  Q: TFDQuery;
begin
  AAddress := Default(TDeliveryAddress);
  Q := NewQuery('SELECT zip_code, street, number, complement, district, city, state, reference ' +
    'FROM customer_addresses WHERE id = :id AND customer_id = :customer AND company_id = :c AND active = 1');
  try
    Q.ParamByName('id').AsString := AId;
    Q.ParamByName('customer').AsString := ACustomerId;
    Q.ParamByName('c').AsString := ACompanyId;
    Q.Open;
    Result := not Q.Eof;
    if Result then
    begin
      AAddress.ZipCode := Q.FieldByName('zip_code').AsString;
      AAddress.Street := Q.FieldByName('street').AsString;
      AAddress.Number := Q.FieldByName('number').AsString;
      AAddress.Complement := Q.FieldByName('complement').AsString;
      AAddress.District := Q.FieldByName('district').AsString;
      AAddress.City := Q.FieldByName('city').AsString;
      AAddress.State := Q.FieldByName('state').AsString;
      AAddress.Reference := Q.FieldByName('reference').AsString;
    end;
  finally
    Q.Free;
  end;
end;

function TOrderRepository.FindDeliveryZone(const AEstablishmentId, AId: string; out AZone: TDeliveryZoneInfo): Boolean;
var
  Q: TFDQuery;
begin
  AZone := Default(TDeliveryZoneInfo);
  Q := NewQuery('SELECT id, description, fee_cents, estimated_minutes, active FROM delivery_zones ' +
    'WHERE id = :id AND establishment_id = :e');
  try
    Q.ParamByName('id').AsString := AId;
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.Open;
    Result := not Q.Eof;
    if Result then
    begin
      AZone.Id := Q.FieldByName('id').AsString;
      AZone.Description := Q.FieldByName('description').AsString;
      AZone.FeeCents := Q.FieldByName('fee_cents').AsLargeInt;
      AZone.EstimatedMinutes := Q.FieldByName('estimated_minutes').AsInteger;
      AZone.Active := Q.FieldByName('active').AsInteger = 1;
    end;
  finally
    Q.Free;
  end;
end;

function TOrderRepository.UserIsActive(const AUserId: string): Boolean;
begin
  Result := FConnection.ExecSQLScalar('SELECT COUNT(*) FROM users WHERE id = :id AND active = 1', [AUserId]) = 1;
end;

procedure TOrderRepository.InsertStage(const AOrderId: string; const AEntry: TOrderStageEntry);
var
  Q: TFDQuery;
begin
  Q := NewQuery('INSERT INTO order_stages (id, order_id, stage, courier_id, created_by, created_at) ' +
    'VALUES (:id, :order_id, :stage, :courier_id, :created_by, :created_at)');
  try
    Q.Prepare;
    Q.ParamByName('id').AsString := LowerCase(TGUID.NewGuid.ToString.Substring(1, 36));
    Q.ParamByName('order_id').AsString := AOrderId;
    Q.ParamByName('stage').AsString := AEntry.Stage;
    Q.ParamByName('courier_id').Value := Nullable(AEntry.CourierId);
    Q.ParamByName('created_by').AsString := AEntry.CreatedBy;
    Q.ParamByName('created_at').AsString := AEntry.CreatedAt;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

function TOrderRepository.CurrentTableOrder(const AEstablishmentId, ATableId: string): string;
var
  Value: Variant;
begin
  // ux_orders_open_table garante no máximo uma comanda aberta ou em fechamento por mesa (CM-01).
  Value := FConnection.ExecSQLScalar('SELECT id FROM orders WHERE establishment_id = :e AND table_id = :t AND ' +
    'status IN (''open'', ''closing'')', [AEstablishmentId, ATableId]);
  if VarIsNull(Value) or VarIsEmpty(Value) then
    Result := ''
  else
    Result := Value;
end;

function TOrderRepository.FindSubmission(const ATerminalId, AKey: string; out ARow: TTabletSubmissionRow): Boolean;
var
  Q: TFDQuery;
begin
  ARow := Default(TTabletSubmissionRow);
  Q := NewQuery('SELECT id, company_id, establishment_id, terminal_id, order_id, idempotency_key, content_hash, ' +
    'item_count, total_cents, created_at FROM tablet_order_submissions WHERE terminal_id = :t AND idempotency_key = :k');
  try
    Q.ParamByName('t').AsString := ATerminalId;
    Q.ParamByName('k').AsString := AKey;
    Q.Open;
    Result := not Q.Eof;
    if Result then
    begin
      ARow.Id := Q.FieldByName('id').AsString;
      ARow.CompanyId := Q.FieldByName('company_id').AsString;
      ARow.EstablishmentId := Q.FieldByName('establishment_id').AsString;
      ARow.TerminalId := Q.FieldByName('terminal_id').AsString;
      ARow.OrderId := Q.FieldByName('order_id').AsString;
      ARow.IdempotencyKey := Q.FieldByName('idempotency_key').AsString;
      ARow.ContentHash := Q.FieldByName('content_hash').AsString;
      ARow.ItemCount := Q.FieldByName('item_count').AsInteger;
      ARow.TotalCents := Q.FieldByName('total_cents').AsLargeInt;
      ARow.CreatedAt := Q.FieldByName('created_at').AsString;
    end;
  finally
    Q.Free;
  end;
end;

procedure TOrderRepository.InsertSubmission(const ARow: TTabletSubmissionRow);
var
  Q: TFDQuery;
begin
  Q := NewQuery('INSERT INTO tablet_order_submissions (id, company_id, establishment_id, terminal_id, order_id, ' +
    'idempotency_key, content_hash, item_count, total_cents, created_at) VALUES (:id, :c, :e, :t, :o, :k, :h, :n, ' +
    ':total, :at)');
  try
    Q.Prepare;
    Q.ParamByName('id').AsString := ARow.Id;
    Q.ParamByName('c').AsString := ARow.CompanyId;
    Q.ParamByName('e').AsString := ARow.EstablishmentId;
    Q.ParamByName('t').AsString := ARow.TerminalId;
    Q.ParamByName('o').AsString := ARow.OrderId;
    Q.ParamByName('k').AsString := ARow.IdempotencyKey;
    Q.ParamByName('h').AsString := ARow.ContentHash;
    Q.ParamByName('n').AsInteger := ARow.ItemCount;
    Q.ParamByName('total').AsLargeInt := ARow.TotalCents;
    Q.ParamByName('at').AsString := ARow.CreatedAt;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

function TOrderRepository.MarkSubmissionSent(const AOrderId, ASubmissionId, AAt: string): Integer;
begin
  Result := FConnection.ExecSQL('UPDATE order_items SET status = ''sent'', sent_at = :at, updated_at = utc_now() ' +
    'WHERE order_id = :id AND submission_id = :s AND status = ''pending''', [AAt, AOrderId, ASubmissionId]);
end;

function TOrderRepository.TabletSelfOpen(const AEstablishmentId: string): Boolean;
begin
  Result := FConnection.ExecSQLScalar('SELECT tablet_self_open FROM establishments WHERE id = :id',
    [AEstablishmentId]) = 1;
end;

end.
