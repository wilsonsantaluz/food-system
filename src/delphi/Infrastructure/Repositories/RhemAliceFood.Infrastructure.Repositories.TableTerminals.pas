unit RhemAliceFood.Infrastructure.Repositories.TableTerminals;

// Persistência dos terminais de autoatendimento em SQL parametrizado (Firebird).
// ux_table_terminals_table garante um terminal ativo por mesa mesmo com gravações simultâneas;
// ux_terminal_credentials_active, uma credencial válida por terminal.

interface

uses
  System.SysUtils, FireDAC.Comp.Client, RhemAliceFood.Application.Services.Security,
  RhemAliceFood.Application.Services.TableTerminals;

type
  TTableTerminalRepository = class(TInterfacedObject, ITableTerminalRepository)
  private
    FConnection: TFDConnection;
    function NewQuery(const ASql: string): TFDQuery;
    procedure ReadTerminal(const AQuery: TFDQuery; out ATerminal: TTableTerminal);
    procedure Write(const AQuery: TFDQuery);
  public
    constructor Create(const AConnection: TFDConnection);
    function List(const AEstablishmentId, ANow: string; const AQuery: TTerminalListQuery;
      out ATotal: Int64): TArray<TTableTerminal>;
    function Find(const AEstablishmentId, AId, ANow: string; out ATerminal: TTableTerminal): Boolean;
    function Lock(const AEstablishmentId, AId: string): Boolean;
    function TableInfo(const AEstablishmentId, ATableId: string; out AActive: Boolean): Boolean;
    procedure Insert(const ATerminal: TTableTerminal);
    procedure Update(const ATerminal: TTableTerminal);
    procedure RevokeCredentials(const ATerminalId, ANow, AUserId, AReason: string);
    procedure CancelCodes(const ATerminalId, ANow: string);
    procedure InsertCode(const AId, ATerminalId, AHash, AExpiresAt, AUserId, ANow: string);
    function FindCode(const AHash: string; out ARow: TPairingCodeRow): Boolean;
    function ConsumeCode(const ACodeId, ANow: string): Boolean;
    procedure InsertCredential(const AId, ATerminalId, AHash, ANow: string);
    function Identify(const ASecretHash: string; out AIdentity: TTerminalIdentity): Boolean;
    function PairingBlocker(const ATerminalId: string): string;
    procedure Touch(const ATerminalId, ANow: string);
    function ReadAttempt(const AOrigin: string): TLoginAttempt;
    procedure SaveAttempt(const AOrigin: string; const AAttempt: TLoginAttempt);
    procedure ClearAttempt(const AOrigin: string);
    procedure AuditTablet(const AAction, AOutcome, ACompanyId, AEstablishmentId, ATerminalId, ARequestId,
      AOrigin: string; const AAt: Int64);
    function ReadLogo(const ACompanyId: string; out AMediaType: string; out AContent: TBytes): Boolean;
    function ListRequests(const AEstablishmentId, ATableId: string; const AOpenOnly: Boolean): TArray<TServiceRequest>;
    function FindRequest(const AEstablishmentId, AId: string; out ARequest: TServiceRequest): Boolean;
    function LockRequest(const AEstablishmentId, AId: string): Boolean;
    function FindOpenRequest(const AEstablishmentId, ATableId, AKind: string; out ARequest: TServiceRequest): Boolean;
    procedure InsertRequest(const ARequest: TServiceRequest);
    procedure SaveRequestStatus(const AId, AStatus, AUserId, AAt: string);
    function ReadSelfOpen(const AEstablishmentId: string): Boolean;
    procedure SaveSelfOpen(const AEstablishmentId: string; const AValue: Boolean);
  end;

implementation

uses
  System.Variants, Data.DB, FireDAC.Stan.Param, FireDAC.Stan.Error,
  RhemAliceFood.Domain.Exceptions, RhemAliceFood.Infrastructure.Context.Database;

const
  PairingKey = 'tablet.pair';
  TerminalColumns = 't.id, t.company_id, t.establishment_id, t.table_id, d.identification AS table_identification, ' +
    'd.active AS table_active, r.id AS room_id, r.name AS room_name, r.active AS room_active, t.name, t.active, ' +
    't.last_seen_at, t.created_at, t.updated_at, t.version, ' +
    '(SELECT FIRST 1 c.created_at FROM table_terminal_credentials c WHERE c.terminal_id = t.id ' +
    'AND c.revoked_at IS NULL) AS paired_at, ' +
    '(SELECT MAX(p.expires_at) FROM table_terminal_pairing_codes p WHERE p.terminal_id = t.id ' +
    'AND p.consumed_at IS NULL AND p.cancelled_at IS NULL AND p.expires_at > :now) AS code_expires_at';
  TerminalFrom = ' FROM table_terminals t JOIN dining_tables d ON d.id = t.table_id JOIN rooms r ON r.id = d.room_id';

const
  RequestSelect = 'SELECT r.id, r.company_id, r.establishment_id, r.table_id, d.identification, rm.name AS room_name, ' +
    'r.terminal_id, t.name AS terminal_name, r.order_id, o.order_number, r.kind, r.status, r.created_at, ' +
    'r.acknowledged_at, r.resolved_at, r.cancelled_at, r.version FROM service_requests r ' +
    'JOIN dining_tables d ON d.id = r.table_id JOIN rooms rm ON rm.id = d.room_id ' +
    'JOIN table_terminals t ON t.id = r.terminal_id LEFT JOIN orders o ON o.id = r.order_id ';

function ReadRequests(const AQuery: TFDQuery): TArray<TServiceRequest>;
var
  Row: TServiceRequest;
begin
  Result := nil;
  AQuery.Open;
  while not AQuery.Eof do
  begin
    Row := Default(TServiceRequest);
    Row.Id := AQuery.FieldByName('id').AsString;
    Row.CompanyId := AQuery.FieldByName('company_id').AsString;
    Row.EstablishmentId := AQuery.FieldByName('establishment_id').AsString;
    Row.TableId := AQuery.FieldByName('table_id').AsString;
    Row.TableIdentification := AQuery.FieldByName('identification').AsString;
    Row.RoomName := AQuery.FieldByName('room_name').AsString;
    Row.TerminalId := AQuery.FieldByName('terminal_id').AsString;
    Row.TerminalName := AQuery.FieldByName('terminal_name').AsString;
    Row.OrderId := AQuery.FieldByName('order_id').AsString;
    Row.OrderNumber := AQuery.FieldByName('order_number').AsInteger;
    Row.Kind := AQuery.FieldByName('kind').AsString;
    Row.Status := AQuery.FieldByName('status').AsString;
    Row.CreatedAt := AQuery.FieldByName('created_at').AsString;
    Row.AcknowledgedAt := AQuery.FieldByName('acknowledged_at').AsString;
    Row.ResolvedAt := AQuery.FieldByName('resolved_at').AsString;
    Row.CancelledAt := AQuery.FieldByName('cancelled_at').AsString;
    Row.Version := AQuery.FieldByName('version').AsInteger;
    Result := Result + [Row];
    AQuery.Next;
  end;
end;

function Nullable(const AText: string): Variant;
begin
  if AText = '' then Result := Null else Result := AText;
end;

constructor TTableTerminalRepository.Create(const AConnection: TFDConnection);
begin
  inherited Create;
  FConnection := AConnection;
end;

function TTableTerminalRepository.NewQuery(const ASql: string): TFDQuery;
begin
  Result := TFDQuery.Create(nil);
  Result.Connection := FConnection;
  Result.SQL.Text := ASql;
end;

procedure TTableTerminalRepository.ReadTerminal(const AQuery: TFDQuery; out ATerminal: TTableTerminal);
begin
  ATerminal := Default(TTableTerminal);
  ATerminal.Id := AQuery.FieldByName('id').AsString;
  ATerminal.CompanyId := AQuery.FieldByName('company_id').AsString;
  ATerminal.EstablishmentId := AQuery.FieldByName('establishment_id').AsString;
  ATerminal.TableId := AQuery.FieldByName('table_id').AsString;
  ATerminal.TableIdentification := AQuery.FieldByName('table_identification').AsString;
  ATerminal.TableActive := (AQuery.FieldByName('table_active').AsInteger = 1) and
    (AQuery.FieldByName('room_active').AsInteger = 1);
  ATerminal.RoomId := AQuery.FieldByName('room_id').AsString;
  ATerminal.RoomName := AQuery.FieldByName('room_name').AsString;
  ATerminal.Name := AQuery.FieldByName('name').AsString;
  ATerminal.Active := AQuery.FieldByName('active').AsInteger = 1;
  ATerminal.LastSeenAt := AQuery.FieldByName('last_seen_at').AsString;
  ATerminal.CreatedAt := AQuery.FieldByName('created_at').AsString;
  ATerminal.UpdatedAt := AQuery.FieldByName('updated_at').AsString;
  ATerminal.Version := AQuery.FieldByName('version').AsInteger;
  ATerminal.PairedAt := AQuery.FieldByName('paired_at').AsString;
  ATerminal.CodeExpiresAt := AQuery.FieldByName('code_expires_at').AsString;
end;

function TTableTerminalRepository.List(const AEstablishmentId, ANow: string; const AQuery: TTerminalListQuery;
  out ATotal: Int64): TArray<TTableTerminal>;
var
  Where: string;
  Q: TFDQuery;
  Terminal: TTableTerminal;

  procedure Bind(const AQ: TFDQuery);
  begin
    AQ.ParamByName('e').AsString := AEstablishmentId;
    if AQuery.Active >= 0 then AQ.ParamByName('active').Value := AQuery.Active;
    if AQuery.Search <> '' then AQ.ParamByName('q').AsString := AQuery.Search;
    if AQuery.RoomId <> '' then AQ.ParamByName('room').AsString := LowerCase(AQuery.RoomId);
    if AQuery.TableId <> '' then AQ.ParamByName('tbl').AsString := LowerCase(AQuery.TableId);
  end;

begin
  Where := ' WHERE t.establishment_id = :e';
  if AQuery.Active >= 0 then Where := Where + ' AND t.active = :active';
  if AQuery.Search <> '' then
    Where := Where + ' AND (t.name CONTAINING :q OR d.identification CONTAINING :q OR r.name CONTAINING :q)';
  if AQuery.RoomId <> '' then Where := Where + ' AND r.id = :room';
  if AQuery.TableId <> '' then Where := Where + ' AND t.table_id = :tbl';
  Q := NewQuery('SELECT COUNT(*)' + TerminalFrom + Where);
  try
    Bind(Q);
    Q.Open;
    ATotal := Q.Fields[0].AsLargeInt;
  finally
    Q.Free;
  end;
  Result := nil;
  Q := NewQuery('SELECT ' + TerminalColumns + TerminalFrom + Where +
    ' ORDER BY r."POSITION", r.name, d."POSITION", d.identification, t.name' +
    ' OFFSET :offset ROWS FETCH NEXT :size ROWS ONLY');
  try
    Bind(Q);
    Q.ParamByName('now').AsString := ANow;
    Q.ParamByName('offset').AsInteger := (AQuery.Page - 1) * AQuery.PageSize;
    Q.ParamByName('size').AsInteger := AQuery.PageSize;
    Q.Open;
    while not Q.Eof do
    begin
      ReadTerminal(Q, Terminal);
      Result := Result + [Terminal];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TTableTerminalRepository.Find(const AEstablishmentId, AId, ANow: string;
  out ATerminal: TTableTerminal): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewQuery('SELECT ' + TerminalColumns + TerminalFrom + ' WHERE t.id = :id AND t.establishment_id = :e');
  try
    Q.ParamByName('now').AsString := ANow;
    Q.ParamByName('id').AsString := AId;
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.Open;
    Result := not Q.Eof;
    if Result then
      ReadTerminal(Q, ATerminal)
    else
      ATerminal := Default(TTableTerminal);
  finally
    Q.Free;
  end;
end;

function TTableTerminalRepository.Lock(const AEstablishmentId, AId: string): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewQuery('SELECT id FROM table_terminals WHERE id = :id AND establishment_id = :e WITH LOCK');
  try
    Q.ParamByName('id').AsString := AId;
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.Open;
    Result := not Q.Eof;
  finally
    Q.Free;
  end;
end;

function TTableTerminalRepository.TableInfo(const AEstablishmentId, ATableId: string; out AActive: Boolean): Boolean;
var
  Q: TFDQuery;
begin
  AActive := False;
  Q := NewQuery('SELECT d.active, r.active AS room_active FROM dining_tables d JOIN rooms r ON r.id = d.room_id ' +
    'WHERE d.id = :t AND d.establishment_id = :e');
  try
    Q.ParamByName('t').AsString := ATableId;
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.Open;
    Result := not Q.Eof;
    if Result then
      AActive := (Q.FieldByName('active').AsInteger = 1) and (Q.FieldByName('room_active').AsInteger = 1);
  finally
    Q.Free;
  end;
end;

procedure TTableTerminalRepository.Write(const AQuery: TFDQuery);
begin
  try
    AQuery.ExecSQL;
  except
    on E: Exception do
    begin
      if IsDuplicateKey(E) and (Pos('UX_TABLE_TERMINALS_TABLE', UpperCase(E.Message)) > 0) then
        raise ETerminalConflict.Create('table_terminal_exists');
      if IsDuplicateKey(E) then
        raise EDuplicateRecord.Create('duplicate_record');
      raise;
    end;
  end;
end;

procedure TTableTerminalRepository.Insert(const ATerminal: TTableTerminal);
var
  Q: TFDQuery;
begin
  Q := NewQuery('INSERT INTO table_terminals (id, company_id, establishment_id, table_id, name, active, version) ' +
    'VALUES (:id, :company, :e, :t, :name, :active, 1)');
  try
    Q.ParamByName('id').AsString := ATerminal.Id;
    Q.ParamByName('company').AsString := ATerminal.CompanyId;
    Q.ParamByName('e').AsString := ATerminal.EstablishmentId;
    Q.ParamByName('t').AsString := ATerminal.TableId;
    Q.ParamByName('name').AsString := ATerminal.Name;
    Q.ParamByName('active').Value := Ord(ATerminal.Active);
    Write(Q);
  finally
    Q.Free;
  end;
end;

procedure TTableTerminalRepository.Update(const ATerminal: TTableTerminal);
var
  Q: TFDQuery;
begin
  Q := NewQuery('UPDATE table_terminals SET name = :name, table_id = :t, active = :active, version = :v, ' +
    'updated_at = :u WHERE id = :id');
  try
    Q.ParamByName('name').AsString := ATerminal.Name;
    Q.ParamByName('t').AsString := ATerminal.TableId;
    Q.ParamByName('active').Value := Ord(ATerminal.Active);
    Q.ParamByName('v').AsInteger := ATerminal.Version;
    Q.ParamByName('u').AsString := ATerminal.UpdatedAt;
    Q.ParamByName('id').AsString := ATerminal.Id;
    Write(Q);
  finally
    Q.Free;
  end;
end;

procedure TTableTerminalRepository.RevokeCredentials(const ATerminalId, ANow, AUserId, AReason: string);
begin
  FConnection.ExecSQL('UPDATE table_terminal_credentials SET revoked_at = :now, ' +
    'revoked_by = NULLIF(CAST(:u AS VARCHAR(36)), ''''), revoke_reason = :r ' +
    'WHERE terminal_id = :t AND revoked_at IS NULL', [ANow, AUserId, AReason, ATerminalId]);
end;

procedure TTableTerminalRepository.CancelCodes(const ATerminalId, ANow: string);
begin
  FConnection.ExecSQL('UPDATE table_terminal_pairing_codes SET cancelled_at = :now WHERE terminal_id = :t ' +
    'AND consumed_at IS NULL AND cancelled_at IS NULL', [ANow, ATerminalId]);
end;

procedure TTableTerminalRepository.InsertCode(const AId, ATerminalId, AHash, AExpiresAt, AUserId, ANow: string);
begin
  FConnection.ExecSQL('INSERT INTO table_terminal_pairing_codes (id, terminal_id, code_hash, expires_at, ' +
    'created_by, created_at) VALUES (:id, :t, :h, :x, :u, :now)', [AId, ATerminalId, AHash, AExpiresAt, AUserId, ANow]);
end;

function TTableTerminalRepository.FindCode(const AHash: string; out ARow: TPairingCodeRow): Boolean;
var
  Q: TFDQuery;
begin
  ARow := Default(TPairingCodeRow);
  // Códigos substituídos (cancelled_at) não contam; a linha válida fica travada até o commit.
  Q := NewQuery('SELECT id, terminal_id, expires_at, consumed_at, cancelled_at FROM table_terminal_pairing_codes ' +
    'WHERE code_hash = :h AND cancelled_at IS NULL WITH LOCK');
  try
    Q.ParamByName('h').AsString := AHash;
    Q.Open;
    Result := not Q.Eof;
    if Result then
    begin
      ARow.Id := Q.FieldByName('id').AsString;
      ARow.TerminalId := Q.FieldByName('terminal_id').AsString;
      ARow.ExpiresAt := Q.FieldByName('expires_at').AsString;
      ARow.ConsumedAt := Q.FieldByName('consumed_at').AsString;
      ARow.CancelledAt := Q.FieldByName('cancelled_at').AsString;
    end;
  finally
    Q.Free;
  end;
end;

function TTableTerminalRepository.ConsumeCode(const ACodeId, ANow: string): Boolean;
begin
  Result := FConnection.ExecSQL('UPDATE table_terminal_pairing_codes SET consumed_at = :now ' +
    'WHERE id = :id AND consumed_at IS NULL AND cancelled_at IS NULL', [ANow, ACodeId]) = 1;
end;

procedure TTableTerminalRepository.InsertCredential(const AId, ATerminalId, AHash, ANow: string);
begin
  FConnection.ExecSQL('INSERT INTO table_terminal_credentials (id, terminal_id, secret_hash, created_at) ' +
    'VALUES (:id, :t, :h, :now)', [AId, ATerminalId, AHash, ANow]);
end;

function TTableTerminalRepository.Identify(const ASecretHash: string; out AIdentity: TTerminalIdentity): Boolean;
var
  Q: TFDQuery;
begin
  AIdentity := Default(TTerminalIdentity);
  Q := NewQuery('SELECT t.id, t.name, t.company_id, co.name AS company_name, t.establishment_id, ' +
    'e.name AS establishment_name, t.table_id, d.identification, r.name AS room_name, t.last_seen_at, ' +
    '(SELECT COUNT(*) FROM company_logos l WHERE l.company_id = t.company_id) AS logos ' +
    'FROM table_terminal_credentials c JOIN table_terminals t ON t.id = c.terminal_id ' +
    'JOIN dining_tables d ON d.id = t.table_id JOIN rooms r ON r.id = d.room_id ' +
    'JOIN establishments e ON e.id = t.establishment_id JOIN companies co ON co.id = t.company_id ' +
    'WHERE c.secret_hash = :h AND c.revoked_at IS NULL AND t.active = 1 AND d.active = 1 AND r.active = 1 ' +
    'AND e.active = 1 AND co.active = 1');
  try
    Q.ParamByName('h').AsString := ASecretHash;
    Q.Open;
    Result := not Q.Eof;
    if Result then
    begin
      AIdentity.TerminalId := Q.FieldByName('id').AsString;
      AIdentity.TerminalName := Q.FieldByName('name').AsString;
      AIdentity.CompanyId := Q.FieldByName('company_id').AsString;
      AIdentity.CompanyName := Q.FieldByName('company_name').AsString;
      AIdentity.EstablishmentId := Q.FieldByName('establishment_id').AsString;
      AIdentity.EstablishmentName := Q.FieldByName('establishment_name').AsString;
      AIdentity.TableId := Q.FieldByName('table_id').AsString;
      AIdentity.TableIdentification := Q.FieldByName('identification').AsString;
      AIdentity.RoomName := Q.FieldByName('room_name').AsString;
      AIdentity.LastSeenAt := Q.FieldByName('last_seen_at').AsString;
      AIdentity.HasLogo := Q.FieldByName('logos').AsInteger > 0;
    end;
  finally
    Q.Free;
  end;
end;

function TTableTerminalRepository.PairingBlocker(const ATerminalId: string): string;
var
  Q: TFDQuery;
begin
  Q := NewQuery('SELECT t.active, d.active AS table_active, r.active AS room_active FROM table_terminals t ' +
    'JOIN dining_tables d ON d.id = t.table_id JOIN rooms r ON r.id = d.room_id WHERE t.id = :t');
  try
    Q.ParamByName('t').AsString := ATerminalId;
    Q.Open;
    if Q.Eof or (Q.FieldByName('active').AsInteger <> 1) then
      Result := 'terminal_inactive'
    else if (Q.FieldByName('table_active').AsInteger <> 1) or (Q.FieldByName('room_active').AsInteger <> 1) then
      Result := 'table_inactive'
    else
      Result := '';
  finally
    Q.Free;
  end;
end;

function TTableTerminalRepository.ReadSelfOpen(const AEstablishmentId: string): Boolean;
begin
  Result := FConnection.ExecSQLScalar('SELECT tablet_self_open FROM establishments WHERE id = :e',
    [AEstablishmentId]) = 1;
end;

procedure TTableTerminalRepository.SaveSelfOpen(const AEstablishmentId: string; const AValue: Boolean);
begin
  FConnection.ExecSQL('UPDATE establishments SET tablet_self_open = :v WHERE id = :e',
    [Ord(AValue), AEstablishmentId]);
end;

procedure TTableTerminalRepository.Touch(const ATerminalId, ANow: string);
begin
  // Sem mudar version/updated_at: última comunicação não é edição do cadastro.
  FConnection.ExecSQL('UPDATE table_terminals SET last_seen_at = :now WHERE id = :t', [ANow, ATerminalId]);
end;

function TTableTerminalRepository.ReadAttempt(const AOrigin: string): TLoginAttempt;
var
  Q: TFDQuery;
begin
  Result := Default(TLoginAttempt);
  Q := NewQuery('SELECT window_start, failures, blocked_until FROM login_attempts ' +
    'WHERE identity_key = :k AND origin = :o');
  try
    Q.ParamByName('k').AsString := PairingKey;
    Q.ParamByName('o').AsString := AOrigin;
    Q.Open;
    if not Q.Eof then
    begin
      Result.WindowStart := Q.FieldByName('window_start').AsLargeInt;
      Result.Failures := Q.FieldByName('failures').AsInteger;
      Result.BlockedUntil := Q.FieldByName('blocked_until').AsLargeInt;
    end;
  finally
    Q.Free;
  end;
end;

procedure TTableTerminalRepository.SaveAttempt(const AOrigin: string; const AAttempt: TLoginAttempt);
begin
  FConnection.ExecSQL('UPDATE OR INSERT INTO login_attempts (identity_key, origin, window_start, failures, ' +
    'blocked_until) VALUES (:k, :o, :w, :f, :b) MATCHING (identity_key, origin)',
    [PairingKey, AOrigin, AAttempt.WindowStart, AAttempt.Failures, AAttempt.BlockedUntil]);
end;

procedure TTableTerminalRepository.ClearAttempt(const AOrigin: string);
begin
  FConnection.ExecSQL('DELETE FROM login_attempts WHERE identity_key = :k AND origin = :o', [PairingKey, AOrigin]);
end;

procedure TTableTerminalRepository.AuditTablet(const AAction, AOutcome, ACompanyId, AEstablishmentId, ATerminalId,
  ARequestId, AOrigin: string; const AAt: Int64);
begin
  FConnection.ExecSQL('INSERT INTO audit_events (actor_id, company_id, establishment_id, action, outcome, ' +
    'request_id, origin, occurred_at, resource_id) VALUES (NULL, NULLIF(CAST(:c AS VARCHAR(36)), ''''), ' +
    'NULLIF(CAST(:e AS VARCHAR(36)), ''''), :a, :o, :r, :origin, :at, NULLIF(CAST(:t AS VARCHAR(400)), ''''))',
    [ACompanyId, AEstablishmentId, AAction, AOutcome, ARequestId, AOrigin, AAt, ATerminalId]);
end;

function TTableTerminalRepository.ReadLogo(const ACompanyId: string; out AMediaType: string;
  out AContent: TBytes): Boolean;
var
  Q: TFDQuery;
begin
  AContent := nil;
  AMediaType := '';
  Q := NewQuery('SELECT media_type, content FROM company_logos WHERE company_id = :c');
  try
    Q.ParamByName('c').AsString := ACompanyId;
    Q.Open;
    Result := not Q.Eof;
    if Result then
    begin
      AMediaType := Q.FieldByName('media_type').AsString;
      AContent := Q.FieldByName('content').AsBytes;
    end;
  finally
    Q.Free;
  end;
end;

{ Fase 9.5: chamados da mesa }

function TTableTerminalRepository.ListRequests(const AEstablishmentId, ATableId: string;
  const AOpenOnly: Boolean): TArray<TServiceRequest>;
var
  Q: TFDQuery;
  Sql: string;
begin
  Sql := RequestSelect + 'WHERE r.establishment_id = :e';
  if ATableId <> '' then
    Sql := Sql + ' AND r.table_id = :t';
  // Abertos: o mais antigo primeiro (fila de atendimento); todos: os mais recentes.
  if AOpenOnly then
    Sql := Sql + ' AND r.status IN (''pending'', ''acknowledged'') ORDER BY r.seq'
  else
    Sql := Sql + ' ORDER BY r.seq DESC FETCH FIRST 200 ROWS ONLY';
  Q := NewQuery(Sql);
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    if ATableId <> '' then
      Q.ParamByName('t').AsString := ATableId;
    Result := ReadRequests(Q);
  finally
    Q.Free;
  end;
end;

function TTableTerminalRepository.FindRequest(const AEstablishmentId, AId: string; out ARequest: TServiceRequest): Boolean;
var
  Q: TFDQuery;
  Rows: TArray<TServiceRequest>;
begin
  ARequest := Default(TServiceRequest);
  Q := NewQuery(RequestSelect + 'WHERE r.establishment_id = :e AND r.id = :id');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('id').AsString := AId;
    Rows := ReadRequests(Q);
  finally
    Q.Free;
  end;
  Result := Length(Rows) > 0;
  if Result then
    ARequest := Rows[0];
end;

function TTableTerminalRepository.LockRequest(const AEstablishmentId, AId: string): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewQuery('SELECT id FROM service_requests WHERE id = :id AND establishment_id = :e WITH LOCK');
  try
    Q.ParamByName('id').AsString := AId;
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.Open;
    Result := not Q.Eof;
  finally
    Q.Free;
  end;
end;

function TTableTerminalRepository.FindOpenRequest(const AEstablishmentId, ATableId, AKind: string;
  out ARequest: TServiceRequest): Boolean;
var
  Q: TFDQuery;
  Rows: TArray<TServiceRequest>;
begin
  ARequest := Default(TServiceRequest);
  Q := NewQuery(RequestSelect + 'WHERE r.establishment_id = :e AND r.table_id = :t AND r.kind = :k AND ' +
    'r.status IN (''pending'', ''acknowledged'')');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('t').AsString := ATableId;
    Q.ParamByName('k').AsString := AKind;
    Rows := ReadRequests(Q);
  finally
    Q.Free;
  end;
  Result := Length(Rows) > 0;
  if Result then
    ARequest := Rows[0];
end;

procedure TTableTerminalRepository.InsertRequest(const ARequest: TServiceRequest);
begin
  FConnection.ExecSQL('INSERT INTO service_requests (id, company_id, establishment_id, table_id, terminal_id, ' +
    'order_id, kind, status, created_at) VALUES (:id, :c, :e, :t, :term, :o, :k, :s, :at)',
    [ARequest.Id, ARequest.CompanyId, ARequest.EstablishmentId, ARequest.TableId, ARequest.TerminalId,
    Nullable(ARequest.OrderId), ARequest.Kind, ARequest.Status, ARequest.CreatedAt]);
end;

procedure TTableTerminalRepository.SaveRequestStatus(const AId, AStatus, AUserId, AAt: string);
begin
  // Quem e quando: visto e resolvido pelo funcionário; cancelado pelo tablet (sem usuário).
  if AStatus = 'acknowledged' then
    FConnection.ExecSQL('UPDATE service_requests SET status = :s, acknowledged_at = :at, acknowledged_by = :u, ' +
      'version = version + 1 WHERE id = :id', [AStatus, AAt, Nullable(AUserId), AId])
  else if AStatus = 'resolved' then
    FConnection.ExecSQL('UPDATE service_requests SET status = :s, resolved_at = :at, resolved_by = :u, ' +
      'version = version + 1 WHERE id = :id', [AStatus, AAt, Nullable(AUserId), AId])
  else
    FConnection.ExecSQL('UPDATE service_requests SET status = :s, cancelled_at = :at, version = version + 1 ' +
      'WHERE id = :id', [AStatus, AAt, AId]);
end;

end.
