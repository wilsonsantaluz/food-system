unit RhemAliceFood.Infrastructure.Orders.CardRepository;

// Cobranças em maquininha: configuração, terminais de pagamento e intenções (SQL parametrizado,
// por causa das travas de linha). Não faz commit.

interface

uses
  System.SysUtils, System.Classes, System.Variants, FireDAC.Comp.Client, RhemAliceFood.Application.Orders.CardPorts;

type
  TCardPaymentRepository = class(TInterfacedObject, ICardPaymentRepository)
  private
    FConnection: TFDConnection;
    function NewQuery(const ASql: string; const AParams: array of Variant): TFDQuery;
    procedure Execute(const ASql: string; const AParams: array of Variant);
    function Exists(const ASql: string; const AParams: array of Variant): Boolean;
    function ReadIntents(const AWhere: string; const AParams: array of Variant): TArray<TCardIntent>;
  public
    constructor Create(const AConnection: TFDConnection);
    function LoadSettings(const AEstablishmentId: string; out ARow: TCardSettingsRow): Boolean;
    procedure SaveSettings(const ACompanyId, AEstablishmentId: string; const ARow: TCardSettingsRow);
    function Terminals(const AEstablishmentId: string): TArray<TCardTerminal>;
    procedure SaveTerminal(const ACompanyId, AEstablishmentId: string; const ATerminal: TCardTerminal);
    function LockTerminal(const AEstablishmentId, AId: string; out ATerminal: TCardTerminal): Boolean;
    function TerminalBusy(const ATerminalId: string): Boolean;
    function Methods(const AEstablishmentId: string): TArray<TCardMethod>;
    procedure ReplaceMethods(const AEstablishmentId: string; const AMethods: TArray<TCardMethod>);
    function FiscalProduction(const AEstablishmentId: string): Boolean;
    procedure InsertIntent(const AIntent: TCardIntent);
    function FindIntent(const AEstablishmentId, AId: string; const ALock: Boolean;
      out AIntent: TCardIntent): Boolean;
    function FindIntentByKey(const AOrderId, AKey: string; out AIntent: TCardIntent): Boolean;
    procedure UpdateIntent(const AIntent: TCardIntent);
    function HasUnknown(const AOrderId: string): Boolean;
    function Intents(const AEstablishmentId, AOrderId: string): TArray<TCardPaymentView>;
    function Watched: TArray<TCardIntent>;
  end;

implementation

uses
  Data.DB, FireDAC.Stan.Param;

const
  IntentSql = 'SELECT i.id, i.company_id, i.establishment_id, i.order_id, i.payment_method_id, i.terminal_id, ' +
    'i.cash_session_id, i.environment, i.kind, i.amount_cents, i.installments, i.status, i.reason, i.note, ' +
    'i.items, i.idempotency_key, i.external_id, i.nsu, i.authorization_code, i.brand, i.acquirer, ' +
    'i.acquirer_document, i.payment_id, i.created_by, i.created_at, o.order_number, ' +
    'd.identification AS table_identification, m.description AS method_description, t.name AS terminal_name, ' +
    't.serial_pos, (SELECT FIRST 1 f.id FROM fiscal_documents f WHERE f.order_id = i.order_id ' +
    'AND f.status = ''authorized'' AND i.status = ''refunded'' AND i.payment_id IS NOT NULL ' +
    'AND o.status = ''closing'') AS fiscal_document_id, DATEDIFF(SECOND FROM i.changed_at TO CURRENT_TIMESTAMP) AS age_seconds ' +
    'FROM payment_intents i JOIN orders o ON o.id = i.order_id ' +
    'LEFT JOIN dining_tables d ON d.id = o.table_id ' +
    'JOIN payment_methods m ON m.id = i.payment_method_id JOIN payment_terminals t ON t.id = i.terminal_id ';

function Optional(const AText: string): Variant;
begin
  if AText = '' then Result := Null else Result := AText;
end;

constructor TCardPaymentRepository.Create(const AConnection: TFDConnection);
begin
  inherited Create;
  FConnection := AConnection;
end;

// Parâmetros na ordem em que aparecem no SQL; nulos vão como texto nulo.
function TCardPaymentRepository.NewQuery(const ASql: string; const AParams: array of Variant): TFDQuery;
var
  I: Integer;
begin
  Result := TFDQuery.Create(nil);
  try
    Result.Connection := FConnection;
    Result.SQL.Text := ASql;
    for I := 0 to High(AParams) do
      if VarIsNull(AParams[I]) then
      begin
        Result.Params[I].DataType := ftString;
        Result.Params[I].Clear;
      end
      else
        Result.Params[I].Value := AParams[I];
  except
    Result.Free;
    raise;
  end;
end;

procedure TCardPaymentRepository.Execute(const ASql: string; const AParams: array of Variant);
var
  Q: TFDQuery;
begin
  Q := NewQuery(ASql, AParams);
  try
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

function TCardPaymentRepository.Exists(const ASql: string; const AParams: array of Variant): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewQuery(ASql, AParams);
  try
    Q.Open;
    Result := not Q.Eof;
  finally
    Q.Free;
  end;
end;

function TCardPaymentRepository.LoadSettings(const AEstablishmentId: string; out ARow: TCardSettingsRow): Boolean;
var
  Q: TFDQuery;
begin
  ARow := Default(TCardSettingsRow);
  Q := NewQuery('SELECT enabled, environment, store_token, gateway_key, block_manual FROM payment_integration ' +
    'WHERE establishment_id = :e', [AEstablishmentId]);
  try
    Q.Open;
    Result := not Q.Eof;
    if not Result then
      Exit;
    ARow.Enabled := Q.FieldByName('enabled').AsInteger = 1;
    ARow.Environment := Q.FieldByName('environment').AsString;
    ARow.BlockManual := Q.FieldByName('block_manual').AsInteger = 1;
    if not Q.FieldByName('store_token').IsNull then
      ARow.StoreToken := Q.FieldByName('store_token').AsBytes;
    if not Q.FieldByName('gateway_key').IsNull then
      ARow.GatewayKey := Q.FieldByName('gateway_key').AsBytes;
  finally
    Q.Free;
  end;
end;

procedure TCardPaymentRepository.SaveSettings(const ACompanyId, AEstablishmentId: string;
  const ARow: TCardSettingsRow);
var
  Q: TFDQuery;

  procedure Secret(const AName: string; const AData: TBytes);
  var
    Stream: TBytesStream;
  begin
    if Length(AData) = 0 then
    begin
      Q.ParamByName(AName).DataType := ftBlob;
      Q.ParamByName(AName).Clear;
      Exit;
    end;
    Stream := TBytesStream.Create(AData);
    try
      Q.ParamByName(AName).LoadFromStream(Stream, ftBlob);
    finally
      Stream.Free;
    end;
  end;

begin
  Q := TFDQuery.Create(nil);
  try
    Q.Connection := FConnection;
    Q.SQL.Text := 'UPDATE OR INSERT INTO payment_integration (establishment_id, company_id, enabled, environment, ' +
      'store_token, gateway_key, block_manual) VALUES (:e, :c, :enabled, :environment, :token, :gateway, :manual) ' +
      'MATCHING (establishment_id)';
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('c').AsString := ACompanyId;
    Q.ParamByName('enabled').AsInteger := Ord(ARow.Enabled);
    Q.ParamByName('environment').AsString := ARow.Environment;
    Q.ParamByName('manual').AsInteger := Ord(ARow.BlockManual);
    Secret('token', ARow.StoreToken);
    Secret('gateway', ARow.GatewayKey);
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

function ReadTerminal(const AQuery: TFDQuery): TCardTerminal;
begin
  Result.Id := AQuery.FieldByName('id').AsString;
  Result.Name := AQuery.FieldByName('name').AsString;
  Result.SerialPos := AQuery.FieldByName('serial_pos').AsString;
  Result.SimulatorKey := AQuery.FieldByName('simulator_key').AsString;
  Result.Active := AQuery.FieldByName('active').AsInteger = 1;
end;

function TCardPaymentRepository.Terminals(const AEstablishmentId: string): TArray<TCardTerminal>;
var
  Q: TFDQuery;
begin
  Result := nil;
  Q := NewQuery('SELECT id, name, serial_pos, simulator_key, active FROM payment_terminals ' +
    'WHERE establishment_id = :e ORDER BY name, id', [AEstablishmentId]);
  try
    Q.Open;
    while not Q.Eof do
    begin
      Result := Result + [ReadTerminal(Q)];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TCardPaymentRepository.SaveTerminal(const ACompanyId, AEstablishmentId: string;
  const ATerminal: TCardTerminal);
begin
  Execute('UPDATE OR INSERT INTO payment_terminals (id, company_id, establishment_id, name, serial_pos, ' +
    'simulator_key, active) VALUES (:id, :c, :e, :name, :serial, :key, :active) MATCHING (id)',
    [ATerminal.Id, ACompanyId, AEstablishmentId, ATerminal.Name, Optional(ATerminal.SerialPos),
    ATerminal.SimulatorKey, Ord(ATerminal.Active)]);
end;

function TCardPaymentRepository.LockTerminal(const AEstablishmentId, AId: string;
  out ATerminal: TCardTerminal): Boolean;
var
  Q: TFDQuery;
begin
  ATerminal := Default(TCardTerminal);
  Q := NewQuery('SELECT id, name, serial_pos, simulator_key, active FROM payment_terminals ' +
    'WHERE id = :id AND establishment_id = :e AND active = 1 WITH LOCK', [AId, AEstablishmentId]);
  try
    Q.Open;
    Result := not Q.Eof;
    if Result then
      ATerminal := ReadTerminal(Q);
  finally
    Q.Free;
  end;
end;

function TCardPaymentRepository.TerminalBusy(const ATerminalId: string): Boolean;
begin
  Result := Exists('SELECT id FROM payment_intents WHERE terminal_id = :t AND status IN ' +
    '(''sending'',''pending'',''processing'')', [ATerminalId]);
end;

function TCardPaymentRepository.Methods(const AEstablishmentId: string): TArray<TCardMethod>;
var
  Q: TFDQuery;
  Method: TCardMethod;
begin
  Result := nil;
  Q := NewQuery('SELECT payment_method_id, kind FROM payment_integration_methods WHERE establishment_id = :e',
    [AEstablishmentId]);
  try
    Q.Open;
    while not Q.Eof do
    begin
      Method.PaymentMethodId := Q.Fields[0].AsString;
      Method.Kind := Q.Fields[1].AsString;
      Result := Result + [Method];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TCardPaymentRepository.ReplaceMethods(const AEstablishmentId: string;
  const AMethods: TArray<TCardMethod>);
var
  Method: TCardMethod;
begin
  Execute('DELETE FROM payment_integration_methods WHERE establishment_id = :e', [AEstablishmentId]);
  for Method in AMethods do
    Execute('INSERT INTO payment_integration_methods (establishment_id, payment_method_id, kind) ' +
      'VALUES (:e, :m, :k)', [AEstablishmentId, Method.PaymentMethodId, Method.Kind]);
end;

function TCardPaymentRepository.FiscalProduction(const AEstablishmentId: string): Boolean;
begin
  Result := Exists('SELECT establishment_id FROM establishment_fiscal WHERE establishment_id = :e ' +
    'AND environment = 1', [AEstablishmentId]);
end;

procedure TCardPaymentRepository.InsertIntent(const AIntent: TCardIntent);
begin
  Execute('INSERT INTO payment_intents (id, company_id, establishment_id, order_id, payment_method_id, ' +
    'terminal_id, cash_session_id, environment, kind, amount_cents, installments, status, note, items, ' +
    'idempotency_key, created_by) VALUES (:id, :c, :e, :o, :m, :t, :cash, :env, :kind, :amount, :inst, ' +
    ':status, :note, :items, :key, :by)',
    [AIntent.View.Id, AIntent.CompanyId, AIntent.EstablishmentId, AIntent.View.OrderId,
    AIntent.View.PaymentMethodId, AIntent.View.TerminalId, AIntent.CashSessionId, AIntent.View.Environment,
    AIntent.View.Kind, AIntent.View.AmountCents, AIntent.View.Installments, AIntent.View.Status,
    Optional(AIntent.Note), Optional(AIntent.Items), AIntent.IdempotencyKey, AIntent.CreatedBy]);
end;

function TCardPaymentRepository.ReadIntents(const AWhere: string;
  const AParams: array of Variant): TArray<TCardIntent>;
var
  Q: TFDQuery;
  Item: TCardIntent;

  function Text(const AName: string): string;
  begin
    Result := Q.FieldByName(AName).AsString;
  end;

begin
  Result := nil;
  Q := NewQuery(IntentSql + AWhere, AParams);
  try
    Q.Open;
    while not Q.Eof do
    begin
      Item := Default(TCardIntent);
      Item.View.Id := Text('id');
      Item.View.OrderId := Text('order_id');
      Item.View.PaymentMethodId := Text('payment_method_id');
      Item.View.TerminalId := Text('terminal_id');
      Item.View.Environment := Text('environment');
      Item.View.Kind := Text('kind');
      Item.View.Status := Text('status');
      Item.View.Reason := Text('reason');
      Item.View.AmountCents := Q.FieldByName('amount_cents').AsLargeInt;
      Item.View.Installments := Q.FieldByName('installments').AsInteger;
      Item.View.OrderNumber := Q.FieldByName('order_number').AsInteger;
      Item.View.TableIdentification := Text('table_identification');
      Item.View.MethodDescription := Text('method_description');
      Item.View.TerminalName := Text('terminal_name');
      Item.View.ExternalId := Text('external_id');
      Item.View.Nsu := Text('nsu');
      Item.View.AuthorizationCode := Text('authorization_code');
      Item.View.Brand := Text('brand');
      Item.View.Acquirer := Text('acquirer');
      Item.View.PaymentId := Text('payment_id');
      Item.View.CreatedAt := Text('created_at');
      Item.View.FiscalDocumentId := Text('fiscal_document_id');
      if (Item.View.FiscalDocumentId <> '') and (Item.View.Reason = '') then
        Item.View.Reason := 'card_refund_fiscal_pending';
      Item.CompanyId := Text('company_id');
      Item.EstablishmentId := Text('establishment_id');
      Item.CashSessionId := Text('cash_session_id');
      Item.TerminalSerial := Text('serial_pos');
      Item.Note := Text('note');
      Item.IdempotencyKey := Text('idempotency_key');
      Item.Items := Text('items');
      Item.CreatedBy := Text('created_by');
      Item.AcquirerDocument := Text('acquirer_document');
      Item.AgeSeconds := Q.FieldByName('age_seconds').AsLargeInt;
      Result := Result + [Item];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TCardPaymentRepository.FindIntent(const AEstablishmentId, AId: string; const ALock: Boolean;
  out AIntent: TCardIntent): Boolean;
var
  Found: TArray<TCardIntent>;
begin
  AIntent := Default(TCardIntent);
  // O Firebird não aceita WITH LOCK em junção: a linha é travada antes, sozinha.
  if ALock and not Exists('SELECT id FROM payment_intents WHERE id = :id AND establishment_id = :e WITH LOCK',
    [AId, AEstablishmentId]) then
    Exit(False);
  Found := ReadIntents('WHERE i.id = :id AND i.establishment_id = :e', [AId, AEstablishmentId]);
  Result := Length(Found) > 0;
  if Result then
    AIntent := Found[0];
end;

function TCardPaymentRepository.FindIntentByKey(const AOrderId, AKey: string; out AIntent: TCardIntent): Boolean;
var
  Found: TArray<TCardIntent>;
begin
  AIntent := Default(TCardIntent);
  Found := ReadIntents('WHERE i.order_id = :o AND i.idempotency_key = :k', [AOrderId, AKey]);
  Result := Length(Found) > 0;
  if Result then
    AIntent := Found[0];
end;

procedure TCardPaymentRepository.UpdateIntent(const AIntent: TCardIntent);
begin
  Execute('UPDATE payment_intents SET status = :status, reason = :reason, external_id = :external, nsu = :nsu, ' +
    'authorization_code = :auth, brand = :brand, acquirer = :acquirer, acquirer_document = :document, ' +
    'payment_id = :payment, cash_session_id = :cash, changed_at = CURRENT_TIMESTAMP, updated_at = utc_now() WHERE id = :id',
    [AIntent.View.Status, Optional(AIntent.View.Reason), Optional(AIntent.View.ExternalId),
    Optional(AIntent.View.Nsu), Optional(AIntent.View.AuthorizationCode), Optional(AIntent.View.Brand),
    Optional(AIntent.View.Acquirer), Optional(AIntent.AcquirerDocument), Optional(AIntent.View.PaymentId),
    AIntent.CashSessionId, AIntent.View.Id]);
end;

function TCardPaymentRepository.HasUnknown(const AOrderId: string): Boolean;
begin
  Result := Exists('SELECT id FROM payment_intents WHERE order_id = :o AND status IN (''sending'',''unknown'')',
    [AOrderId]);
end;

function TCardPaymentRepository.Intents(const AEstablishmentId, AOrderId: string): TArray<TCardPaymentView>;
var
  Found: TArray<TCardIntent>;
  Item: TCardIntent;
begin
  // Sem comanda: só o que ainda pede atenção na filial.
  if AOrderId = '' then
    Found := ReadIntents('WHERE i.establishment_id = :e AND i.status IN (''sending'',''pending'',''processing'',' +
      '''unknown'',''approved'',''refund_pending'') ORDER BY i.created_at DESC, i.id', [AEstablishmentId])
  else
    Found := ReadIntents('WHERE i.establishment_id = :e AND i.order_id = :o ORDER BY i.created_at DESC, i.id',
      [AEstablishmentId, AOrderId]);
  Result := nil;
  for Item in Found do
    Result := Result + [Item.View];
end;

function TCardPaymentRepository.Watched: TArray<TCardIntent>;
begin
  Result := ReadIntents('WHERE i.status IN (''sending'',''pending'',''processing'',''unknown'',''refund_pending'') ' +
    'OR (i.status = ''approved'' AND i.reason IS NULL) OR (i.status = ''refunded'' AND i.reason IS NULL AND ' +
    'EXISTS(SELECT 1 FROM order_payments p WHERE p.id = i.payment_id AND p.status = ''confirmed'')) ' +
    'ORDER BY i.created_at ROWS 50', []);
end;

end.
