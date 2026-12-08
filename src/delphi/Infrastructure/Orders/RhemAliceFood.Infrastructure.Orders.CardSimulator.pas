unit RhemAliceFood.Infrastructure.Orders.CardSimulator;

// Maquininha virtual: o mesmo contrato do provedor real, com o estado no banco (sobrevive a
// reinício). Não há valor financeiro nem dados de cartão; NSU e autorização começam com "SIM".

interface

uses
  System.SysUtils, FireDAC.Comp.Client, RhemAliceFood.Application.Orders.CardPorts;

type
  TSimulatedPaymentGateway = class(TInterfacedObject, IPaymentGateway, ICardSimulator)
  private
    FConnection: TFDConnection;
    function State(const ACharge: TCardCharge; out AState: string; out AReady: Boolean): Boolean;
    function ResultOf(const AIntentId: string; const AState: TGatewayState): TCardResult;
    function Change(const AIntentId, AState, AReason, AFrom: string): Boolean;
  public
    constructor Create(const AConnection: TFDConnection);
    function CreateCharge(const AAccount: TGatewayAccount; const ACharge: TCardCharge): TCardResult;
    function Query(const AAccount: TGatewayAccount; const ACharge: TCardCharge): TCardResult;
    function Cancel(const AAccount: TGatewayAccount; const ACharge: TCardCharge): TCardResult;
    function Refund(const AAccount: TGatewayAccount; const ACharge: TCardCharge): TCardResult;
    function Screen(const AKey: string; out AScreen: TSimulatorScreen): Boolean;
    function Act(const AKey, AIntentId, AAction: string; out AEstablishmentId: string): Boolean;
  end;

implementation

uses
  FireDAC.Stan.Param;

const
  TerminalByKey = 'SELECT t.id, t.name, t.establishment_id FROM payment_terminals t ' +
    'JOIN payment_integration p ON p.establishment_id = t.establishment_id ' +
    'WHERE t.simulator_key = :k AND t.active = 1 AND p.enabled = 1 AND p.environment = ''simulation'' ' +
    'AND NOT EXISTS (SELECT 1 FROM establishment_fiscal f WHERE f.establishment_id = t.establishment_id ' +
    'AND f.environment = 1)';

constructor TSimulatedPaymentGateway.Create(const AConnection: TFDConnection);
begin
  inherited Create;
  FConnection := AConnection;
end;

function TSimulatedPaymentGateway.ResultOf(const AIntentId: string; const AState: TGatewayState): TCardResult;
var
  Code: string;
begin
  Result := Default(TCardResult);
  Result.State := AState;
  Result.ExternalId := 'SIM-' + AIntentId;
  if AState in [gsApproved, gsRefunded, gsRefundPending, gsRefundRejected] then
  begin
    Code := UpperCase(Copy(AIntentId, 1, 8));
    Result.Nsu := 'SIM' + Code;
    Result.AuthorizationCode := 'SIM' + Copy(Code, 1, 6);
    Result.Brand := 'SIMULADO';
    Result.Acquirer := 'SIMULADOR';
  end;
end;

function TSimulatedPaymentGateway.State(const ACharge: TCardCharge; out AState: string;
  out AReady: Boolean): Boolean;
var
  Q: TFDQuery;
begin
  Q := TFDQuery.Create(nil);
  try
    Q.Connection := FConnection;
    Q.SQL.Text := 'SELECT state, IIF(ready_at IS NULL OR ready_at <= CURRENT_TIMESTAMP, 1, 0) AS ready ' +
      'FROM payment_simulator_charges WHERE intent_id = :id';
    Q.ParamByName('id').AsString := ACharge.IntentId;
    Q.Open;
    Result := not Q.Eof;
    AState := '';
    AReady := False;
    if Result then
    begin
      AState := Q.FieldByName('state').AsString;
      AReady := Q.FieldByName('ready').AsInteger = 1;
    end;
  finally
    Q.Free;
  end;
end;

function TSimulatedPaymentGateway.Change(const AIntentId, AState, AReason, AFrom: string): Boolean;
begin
  Result := FConnection.ExecSQL('UPDATE payment_simulator_charges SET state = :s, reason = :r, ready_at = NULL ' +
    'WHERE intent_id = :id AND POSITION(state IN CAST(:f AS VARCHAR(80))) > 0', [AState, AReason, AIntentId, AFrom]) > 0;
end;

function TSimulatedPaymentGateway.CreateCharge(const AAccount: TGatewayAccount;
  const ACharge: TCardCharge): TCardResult;
begin
  FConnection.ExecSQL('INSERT INTO payment_simulator_charges (intent_id, terminal_id, state) ' +
    'VALUES (:id, :t, ''waiting'')', [ACharge.IntentId, ACharge.TerminalId]);
  Result := ResultOf(ACharge.IntentId, gsPending);
end;

function TSimulatedPaymentGateway.Query(const AAccount: TGatewayAccount; const ACharge: TCardCharge): TCardResult;
var
  Current, Reason: string;
  Ready: Boolean;
begin
  if not State(ACharge, Current, Ready) then
    Exit(ResultOf(ACharge.IntentId, gsNotFound));
  if Current = 'silent' then
    raise EGatewayUnknown.Create('card_no_answer');
  Reason := '';
  if Current = 'waiting' then
    Result := ResultOf(ACharge.IntentId, gsPending)
  else if (Current = 'approved') and not Ready then
    Result := ResultOf(ACharge.IntentId, gsProcessing)
  else if Current = 'approved' then
    Result := ResultOf(ACharge.IntentId, gsApproved)
  else if Current = 'cancelled' then
    Result := ResultOf(ACharge.IntentId, gsCancelled)
  else if Current = 'refunding' then
    Result := ResultOf(ACharge.IntentId, gsRefundPending)
  else if Current = 'refunded' then
    Result := ResultOf(ACharge.IntentId, gsRefunded)
  else if Current = 'refund_rejected' then
    Result := ResultOf(ACharge.IntentId, gsRefundRejected)
  else
  begin
    Result := ResultOf(ACharge.IntentId, gsDeclined);
    if Current = 'busy' then
      Result.Reason := 'terminal_busy';
  end;
end;

function TSimulatedPaymentGateway.Cancel(const AAccount: TGatewayAccount; const ACharge: TCardCharge): TCardResult;
begin
  if not Change(ACharge.IntentId, 'cancelled', '', 'waiting') then
    raise EGatewayRejected.Create('card_cancel_unavailable');
  Result := ResultOf(ACharge.IntentId, gsCancelled);
end;

function TSimulatedPaymentGateway.Refund(const AAccount: TGatewayAccount; const ACharge: TCardCharge): TCardResult;
begin
  if not Change(ACharge.IntentId, 'refunding', '', 'approved,refund_rejected') then
    raise EGatewayRejected.Create('card_refund_unavailable');
  Result := ResultOf(ACharge.IntentId, gsRefundPending);
end;

function TSimulatedPaymentGateway.Screen(const AKey: string; out AScreen: TSimulatorScreen): Boolean;
var
  Q: TFDQuery;
  Terminal: string;
  Item: TSimulatorCharge;
begin
  AScreen := Default(TSimulatorScreen);
  Q := TFDQuery.Create(nil);
  try
    Q.Connection := FConnection;
    Q.SQL.Text := TerminalByKey;
    Q.ParamByName('k').AsString := AKey;
    Q.Open;
    if Q.Eof then
      Exit(False);
    Terminal := Q.FieldByName('id').AsString;
    AScreen.TerminalName := Q.FieldByName('name').AsString;
    Q.Close;
    Q.SQL.Text := 'SELECT FIRST 10 s.intent_id, s.state, i.kind, i.amount_cents, i.installments, o.order_number, ' +
      'd.identification, m.description FROM payment_simulator_charges s ' +
      'JOIN payment_intents i ON i.id = s.intent_id JOIN orders o ON o.id = i.order_id ' +
      'LEFT JOIN dining_tables d ON d.id = o.table_id JOIN payment_methods m ON m.id = i.payment_method_id ' +
      'WHERE s.terminal_id = :t ORDER BY i.created_at DESC, i.id';
    Q.ParamByName('t').AsString := Terminal;
    Q.Open;
    while not Q.Eof do
    begin
      Item := Default(TSimulatorCharge);
      Item.Id := Q.FieldByName('intent_id').AsString;
      Item.State := Q.FieldByName('state').AsString;
      Item.Kind := Q.FieldByName('kind').AsString;
      Item.AmountCents := Q.FieldByName('amount_cents').AsLargeInt;
      Item.Installments := Q.FieldByName('installments').AsInteger;
      Item.OrderNumber := Q.FieldByName('order_number').AsInteger;
      Item.TableIdentification := Q.FieldByName('identification').AsString;
      Item.MethodDescription := Q.FieldByName('description').AsString;
      AScreen.Charges := AScreen.Charges + [Item];
      Q.Next;
    end;
    Result := True;
  finally
    Q.Free;
  end;
end;

function TSimulatedPaymentGateway.Act(const AKey, AIntentId, AAction: string;
  out AEstablishmentId: string): Boolean;
var
  Q: TFDQuery;
  Terminal: string;
  Ignored: Integer;
begin
  AEstablishmentId := '';
  Q := TFDQuery.Create(nil);
  try
    Q.Connection := FConnection;
    Q.SQL.Text := TerminalByKey;
    Q.ParamByName('k').AsString := AKey;
    Q.Open;
    if Q.Eof then
      Exit(False);
    Terminal := Q.FieldByName('id').AsString;
    AEstablishmentId := Q.FieldByName('establishment_id').AsString;
  finally
    Q.Free;
  end;
  Ignored := FConnection.ExecSQLScalar('SELECT COUNT(*) FROM payment_simulator_charges ' +
    'WHERE intent_id = :id AND terminal_id = :t', [AIntentId, Terminal]);
  if Ignored = 0 then
    Exit(False);
  // "silent" (tempo esgotado) ainda pode ser aprovada depois: aprovação atrasada.
  if (AAction = 'approve') or (AAction = 'duplicate') then
    Result := Change(AIntentId, 'approved', '', 'waiting,silent')
  else if AAction = 'delay' then
    Result := FConnection.ExecSQL('UPDATE payment_simulator_charges SET state = ''approved'', ' +
      'ready_at = DATEADD(30 SECOND TO CURRENT_TIMESTAMP) WHERE intent_id = :id AND state IN (''waiting'',''silent'')',
      [AIntentId]) > 0
  else if AAction = 'decline' then
    Result := Change(AIntentId, 'declined', '', 'waiting,silent')
  else if AAction = 'cancel' then
    Result := Change(AIntentId, 'cancelled', '', 'waiting,silent')
  else if AAction = 'busy' then
    Result := Change(AIntentId, 'busy', '', 'waiting')
  else if AAction = 'timeout' then
    Result := Change(AIntentId, 'silent', '', 'waiting')
  else if AAction = 'refund_approve' then
    Result := Change(AIntentId, 'refunded', '', 'refunding')
  else
    Result := Change(AIntentId, 'refund_rejected', '', 'refunding');
end;

end.
