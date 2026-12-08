unit RhemAliceFood.Infrastructure.Financial.CashRepository;

// Persistência do caixa em SQL parametrizado (Firebird). O índice ux_cash_sessions_open
// garante um caixa aberto por operador e filial mesmo com aberturas simultâneas.

interface

uses
  System.SysUtils, FireDAC.Comp.Client, RhemAliceFood.Domain.Financial.Repositories,
  RhemAliceFood.Domain.Financial.CashRules, RhemAliceFood.Infrastructure.Core.AppDbContext;

type
  TCashRepository = class(TInterfacedObject, ICashRepository)
  private
    FConnection: TFDConnection;
    FDbRef: IInterface; // mantém o contexto da requisição vivo enquanto o repositório existir
    function NewQuery(const ASql: string): TFDQuery;
    procedure ReadSession(const AQuery: TFDQuery; out ASession: TCashSession);
    procedure LoadDetails(var ASession: TCashSession);
  public
    constructor Create(const ADb: TAppDbContext);
    procedure Insert(const ASession: TCashSession);
    function FindOpen(const AEstablishmentId, AOperatorId: string; out AId: string): Boolean;
    function Lock(const AEstablishmentId, AId: string): Boolean;
    function Find(const AEstablishmentId, AId: string; out ASession: TCashSession): Boolean;
    function List(const AEstablishmentId, ABusinessDate: string): TArray<TCashSession>;
    procedure InsertMovement(const ASessionId: string; const AMovement: TCashMovement);
    procedure Touch(const ASessionId: string; const AVersion: Integer);
    procedure Close(const ASession: TCashSession);
    function CashMethodId(const ACompanyId: string): string;
    function MethodExists(const ACompanyId, AMethodId: string): Boolean;
    function HasPendingCard(const ASessionId: string): Boolean;
    procedure MethodLabel(const AMethodId: string; out ACode, ADescription: string);
  end;

implementation

uses
  System.Variants, Data.DB, FireDAC.Stan.Param, RhemAliceFood.Infrastructure.Core.Database,
  RhemAliceFood.Infrastructure.Orders.Repository;

const
  SessionColumns = 's.id, s.company_id, s.establishment_id, s.operator_id, u.display_name AS operator_name, ' +
    's.business_date, s.status, s.opened_at, s.opening_cents, s.opening_note, s.closed_at, s.closed_by, ' +
    's.closing_note, s.counted_cents, s.expected_cents, s.difference_cents, s.version';
  SessionFrom = ' FROM cash_sessions s LEFT JOIN users u ON u.id = s.operator_id';

function Nullable(const AText: string): Variant;
begin
  if AText = '' then Result := Null else Result := AText;
end;

constructor TCashRepository.Create(const ADb: TAppDbContext);
begin
  inherited Create;
  FDbRef := ADb;
  FConnection := ADb.Connection;
end;

function TCashRepository.NewQuery(const ASql: string): TFDQuery;
begin
  Result := TFDQuery.Create(nil);
  Result.Connection := FConnection;
  Result.SQL.Text := ASql;
end;

procedure TCashRepository.Insert(const ASession: TCashSession);
var
  Q: TFDQuery;
begin
  Q := NewQuery('INSERT INTO cash_sessions (id, company_id, establishment_id, operator_id, business_date, status, ' +
    'opened_at, opening_cents, opening_note, version) VALUES (:id, :company, :establishment, :operator, ' +
    ':business_date, ''open'', :opened_at, :opening, :note, 1)');
  try
    Q.Prepare;
    Q.ParamByName('id').AsString := ASession.Id;
    Q.ParamByName('company').AsString := ASession.CompanyId;
    Q.ParamByName('establishment').AsString := ASession.EstablishmentId;
    Q.ParamByName('operator').AsString := ASession.OperatorId;
    Q.ParamByName('business_date').AsString := ASession.BusinessDate;
    Q.ParamByName('opened_at').AsString := ASession.OpenedAt;
    Q.ParamByName('opening').AsLargeInt := ASession.OpeningCents;
    Q.ParamByName('note').Value := Nullable(ASession.OpeningNote);
    try
      Q.ExecSQL;
    except
      on E: Exception do
        if IsDuplicateKey(E) then
          raise ECashConflict.Create('cash_already_open')
        else
          raise;
    end;
  finally
    Q.Free;
  end;
end;

function TCashRepository.FindOpen(const AEstablishmentId, AOperatorId: string; out AId: string): Boolean;
var
  Value: Variant;
begin
  Value := FConnection.ExecSQLScalar('SELECT id FROM cash_sessions WHERE establishment_id = :e AND ' +
    'operator_id = :u AND status = ''open''', [AEstablishmentId, AOperatorId]);
  Result := not VarIsNull(Value) and not VarIsEmpty(Value);
  if Result then
    AId := Value
  else
    AId := '';
end;

function TCashRepository.Lock(const AEstablishmentId, AId: string): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewQuery('SELECT id FROM cash_sessions WHERE id = :id AND establishment_id = :e WITH LOCK');
  try
    Q.ParamByName('id').AsString := AId;
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.Open;
    Result := not Q.Eof;
  finally
    Q.Free;
  end;
end;

procedure TCashRepository.ReadSession(const AQuery: TFDQuery; out ASession: TCashSession);
begin
  ASession := Default(TCashSession);
  ASession.Id := AQuery.FieldByName('id').AsString;
  ASession.CompanyId := AQuery.FieldByName('company_id').AsString;
  ASession.EstablishmentId := AQuery.FieldByName('establishment_id').AsString;
  ASession.OperatorId := AQuery.FieldByName('operator_id').AsString;
  ASession.OperatorName := AQuery.FieldByName('operator_name').AsString;
  ASession.BusinessDate := AQuery.FieldByName('business_date').AsString;
  ASession.Status := AQuery.FieldByName('status').AsString;
  ASession.OpenedAt := AQuery.FieldByName('opened_at').AsString;
  ASession.OpeningCents := AQuery.FieldByName('opening_cents').AsLargeInt;
  ASession.OpeningNote := AQuery.FieldByName('opening_note').AsString;
  ASession.ClosedAt := AQuery.FieldByName('closed_at').AsString;
  ASession.ClosedBy := AQuery.FieldByName('closed_by').AsString;
  ASession.ClosingNote := AQuery.FieldByName('closing_note').AsString;
  ASession.CountedCents := AQuery.FieldByName('counted_cents').AsLargeInt;
  ASession.ExpectedCents := AQuery.FieldByName('expected_cents').AsLargeInt;
  ASession.DifferenceCents := AQuery.FieldByName('difference_cents').AsLargeInt;
  ASession.Version := AQuery.FieldByName('version').AsInteger;
end;

procedure TCashRepository.LoadDetails(var ASession: TCashSession);
var
  Q: TFDQuery;
  Movement: TCashMovement;
  Total: TCashTotal;
begin
  ASession.Movements := nil;
  ASession.Totals := nil;
  Q := NewQuery('SELECT c.id, c.kind, c.method, m.code AS method_code, m.description AS method_description, ' +
    'c.amount_cents, c.reason, c.order_id, c.payment_id, c.customer_id, c.created_by, c.created_at, ' +
    'o.order_number, o.channel AS order_channel, t.identification AS table_identification ' +
    'FROM cash_movements c ' +
    'JOIN payment_methods m ON m.id = c.method ' +
    'LEFT JOIN orders o ON o.id = c.order_id LEFT JOIN dining_tables t ON t.id = o.table_id ' +
    'WHERE c.session_id = :id ORDER BY c.rowid');
  try
    Q.ParamByName('id').AsString := ASession.Id;
    Q.Open;
    while not Q.Eof do
    begin
      Movement := Default(TCashMovement);
      Movement.Id := Q.FieldByName('id').AsString;
      Movement.Kind := Q.FieldByName('kind').AsString;
      Movement.Method := Q.FieldByName('method').AsString;
      Movement.MethodCode := Q.FieldByName('method_code').AsString;
      Movement.MethodDescription := Q.FieldByName('method_description').AsString;
      Movement.AmountCents := Q.FieldByName('amount_cents').AsLargeInt;
      Movement.Reason := Q.FieldByName('reason').AsString;
      Movement.OrderId := Q.FieldByName('order_id').AsString;
      Movement.PaymentId := Q.FieldByName('payment_id').AsString;
      Movement.CustomerId := Q.FieldByName('customer_id').AsString;
      Movement.CreatedBy := Q.FieldByName('created_by').AsString;
      Movement.CreatedAt := Q.FieldByName('created_at').AsString;
      Movement.OrderNumber := Q.FieldByName('order_number').AsInteger;
      Movement.OrderChannel := Q.FieldByName('order_channel').AsString;
      Movement.TableIdentification := Q.FieldByName('table_identification').AsString;
      ASession.Movements := ASession.Movements + [Movement];
      Q.Next;
    end;
    Q.Close;
    // Gaveta (forma 01) primeiro; depois a ordem do cadastro das formas.
    Q.SQL.Text := 'SELECT t.method, m.code, m.description, t.expected_cents, t.counted_cents, t.difference_cents ' +
      'FROM cash_session_totals t JOIN payment_methods m ON m.id = t.method WHERE t.session_id = :id ' +
      'ORDER BY IIF(m.fiscal_code = ''01'', 0, 1), m."POSITION", m.description, m.id';
    Q.ParamByName('id').AsString := ASession.Id;
    Q.Open;
    while not Q.Eof do
    begin
      Total.Method := Q.FieldByName('method').AsString;
      Total.Code := Q.FieldByName('code').AsString;
      Total.Description := Q.FieldByName('description').AsString;
      Total.ExpectedCents := Q.FieldByName('expected_cents').AsLargeInt;
      Total.CountedCents := Q.FieldByName('counted_cents').AsLargeInt;
      Total.DifferenceCents := Q.FieldByName('difference_cents').AsLargeInt;
      ASession.Totals := ASession.Totals + [Total];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TCashRepository.Find(const AEstablishmentId, AId: string; out ASession: TCashSession): Boolean;
var
  Q: TFDQuery;
begin
  ASession := Default(TCashSession);
  Q := NewQuery('SELECT ' + SessionColumns + SessionFrom + ' WHERE s.id = :id AND s.establishment_id = :e');
  try
    Q.ParamByName('id').AsString := AId;
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.Open;
    Result := not Q.Eof;
    if Result then
      ReadSession(Q, ASession);
  finally
    Q.Free;
  end;
  if Result then
    LoadDetails(ASession);
end;

function TCashRepository.List(const AEstablishmentId, ABusinessDate: string): TArray<TCashSession>;
var
  Q: TFDQuery;
  Session: TCashSession;
begin
  Q := NewQuery('SELECT ' + SessionColumns + SessionFrom + ' WHERE s.establishment_id = :e AND ' +
    's.business_date = :d ORDER BY s.opened_at, s.id');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('d').AsString := ABusinessDate;
    Q.Open;
    Result := nil;
    while not Q.Eof do
    begin
      ReadSession(Q, Session);
      Result := Result + [Session];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
  // Os totais por forma acompanham a lista (só existem nos caixas fechados).
  for var I := 0 to High(Result) do
    LoadDetails(Result[I]);
end;

procedure TCashRepository.InsertMovement(const ASessionId: string; const AMovement: TCashMovement);
var
  Q: TFDQuery;
begin
  Q := NewQuery('INSERT INTO cash_movements (id, session_id, kind, method, amount_cents, reason, order_id, ' +
    'payment_id, created_by) VALUES (:id, :session, :kind, :method, :amount, :reason, :order_id, ' +
    ':payment_id, :created_by)');
  try
    Q.Prepare;
    Q.ParamByName('id').AsString := AMovement.Id;
    Q.ParamByName('session').AsString := ASessionId;
    Q.ParamByName('kind').AsString := AMovement.Kind;
    Q.ParamByName('method').AsString := AMovement.Method;
    Q.ParamByName('amount').AsLargeInt := AMovement.AmountCents;
    Q.ParamByName('reason').Value := Nullable(AMovement.Reason);
    Q.ParamByName('order_id').Value := Nullable(AMovement.OrderId);
    Q.ParamByName('payment_id').Value := Nullable(AMovement.PaymentId);
    Q.ParamByName('created_by').AsString := AMovement.CreatedBy;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

function TCashRepository.CashMethodId(const ACompanyId: string): string;
begin
  Result := CashPaymentMethodId(FConnection, ACompanyId);
end;

procedure TCashRepository.MethodLabel(const AMethodId: string; out ACode, ADescription: string);
var
  Q: TFDQuery;
begin
  ACode := '';
  ADescription := '';
  Q := NewQuery('SELECT code, description FROM payment_methods WHERE id = :id');
  try
    Q.ParamByName('id').AsString := AMethodId;
    Q.Open;
    if not Q.Eof then
    begin
      ACode := Q.FieldByName('code').AsString;
      ADescription := Q.FieldByName('description').AsString;
    end;
  finally
    Q.Free;
  end;
end;

function TCashRepository.MethodExists(const ACompanyId, AMethodId: string): Boolean;
begin
  Result := FConnection.ExecSQLScalar('SELECT COUNT(*) FROM payment_methods WHERE id = :id AND company_id = :c',
    [AMethodId, ACompanyId]) = 1;
end;

function TCashRepository.HasPendingCard(const ASessionId: string): Boolean;
begin
  Result := FConnection.ExecSQLScalar('SELECT COUNT(*) FROM payment_intents i WHERE i.cash_session_id = :s AND ' +
    '(i.status IN (''sending'',''pending'',''processing'',''unknown'',''approved'',''refund_pending'') OR ' +
    '(i.status = ''refunded'' AND EXISTS(SELECT 1 FROM order_payments p WHERE p.id = i.payment_id AND ' +
    'p.status = ''confirmed'')))', [ASessionId]) > 0;
end;

procedure TCashRepository.Touch(const ASessionId: string; const AVersion: Integer);
begin
  FConnection.ExecSQL('UPDATE cash_sessions SET version = :v, updated_at = utc_now() WHERE id = :id',
    [AVersion, ASessionId]);
end;

procedure TCashRepository.Close(const ASession: TCashSession);
var
  Q: TFDQuery;
  Total: TCashTotal;
begin
  Q := NewQuery('UPDATE cash_sessions SET status = ''closed'', closed_at = :closed_at, closed_by = :closed_by, ' +
    'closing_note = :note, counted_cents = :counted, expected_cents = :expected, difference_cents = :difference, ' +
    'version = :version, updated_at = utc_now() WHERE id = :id');
  try
    Q.Prepare;
    Q.ParamByName('closed_at').AsString := ASession.ClosedAt;
    Q.ParamByName('closed_by').AsString := ASession.ClosedBy;
    Q.ParamByName('note').Value := Nullable(ASession.ClosingNote);
    Q.ParamByName('counted').AsLargeInt := ASession.CountedCents;
    Q.ParamByName('expected').AsLargeInt := ASession.ExpectedCents;
    Q.ParamByName('difference').AsLargeInt := ASession.DifferenceCents;
    Q.ParamByName('version').AsInteger := ASession.Version;
    Q.ParamByName('id').AsString := ASession.Id;
    Q.ExecSQL;
    Q.SQL.Text := 'INSERT INTO cash_session_totals (session_id, method, expected_cents, counted_cents, ' +
      'difference_cents) VALUES (:session, :method, :expected, :counted, :difference)';
    Q.Prepare;
    for Total in ASession.Totals do
    begin
      Q.ParamByName('session').AsString := ASession.Id;
      Q.ParamByName('method').AsString := Total.Method;
      Q.ParamByName('expected').AsLargeInt := Total.ExpectedCents;
      Q.ParamByName('counted').AsLargeInt := Total.CountedCents;
      Q.ParamByName('difference').AsLargeInt := Total.DifferenceCents;
      Q.ExecSQL;
    end;
  finally
    Q.Free;
  end;
end;

end.
