unit RhemAliceFood.Infrastructure.SelfService.TerminalRepository;

// Persistência dos terminais de autoatendimento em SQL parametrizado (Firebird).
// ux_table_terminals_table garante um terminal ativo por mesa mesmo com gravações simultâneas;
// ux_terminal_credentials_active, uma credencial válida por terminal.

interface

uses
  System.SysUtils, FireDAC.Comp.Client, RhemAliceFood.Application.Identity.Types,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Application.SelfService.Ports;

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
    procedure InsertCredential(const AId, ATerminalId, AHash, ANow, AExpiresAt: string);
    function PanelCredentialDays(const ATerminalId: string): Integer;
    function Identify(const ASecretHash, AKind, ANow: string; out AIdentity: TTerminalIdentity): Boolean;
    function PairingBlocker(const ATerminalId, AKind: string): string;
    procedure Touch(const ATerminalId, ANow: string);
    function ReadAttempt(const AKey, AOrigin: string): TLoginAttempt;
    procedure SaveAttempt(const AKey, AOrigin: string; const AAttempt: TLoginAttempt);
    procedure ClearAttempt(const AKey, AOrigin: string);
    procedure AuditTablet(const AAction, AOutcome, ACompanyId, AEstablishmentId, ATerminalId, ARequestId,
      AOrigin: string; const AAt: Int64);
    function ReadLogo(const ACompanyId: string; out AMediaType: string; out AContent: TBytes): Boolean;
    function ListRequests(const AEstablishmentId, ATableId: string; const AOpenOnly: Boolean): TArray<TServiceRequest>;
    function FindRequest(const AEstablishmentId, AId: string; out ARequest: TServiceRequest): Boolean;
    function LockRequest(const AEstablishmentId, AId: string): Boolean;
    function FindOpenRequest(const AEstablishmentId, ATableId, AKind, AOrderId: string;
      out ARequest: TServiceRequest): Boolean;
    function ListTableTabs(const AEstablishmentId, ATableId: string): TArray<TTableTab>;
    procedure InsertRequest(const ARequest: TServiceRequest);
    procedure SaveRequestStatus(const AId, AStatus, AUserId, AAt: string);
    function ReadSelfOpen(const AEstablishmentId: string): Boolean;
    procedure SaveSelfOpen(const AEstablishmentId: string; const AValue: Boolean);
    // Fase 9.7: sessão temporária de mesa, PIN do funcionário e código da mesa.
    function FindActiveSession(const ATerminalId: string; out ASession: TAttendanceSession): Boolean;
    procedure EndSession(const AId, ANow, AReason: string);
    procedure EndStaleSessions(const ATerminalId, ANow: string);
    procedure EndSessionsOfTerminal(const ATerminalId, ANow, AReason: string);
    procedure InsertSession(const ASession: TAttendanceSession);
    function FindEmployeePin(const ACompanyId, AEstablishmentId, AHmac, ALegacyLookup: string;
      out AUserId, AName, AHash: string; out ALegacyMatch: Boolean): Boolean;
    procedure SavePinHmac(const AUserId, AHmac, ANow: string; const AEpoch: Int64);
    procedure SaveDeviceMetadata(const ATerminalId, APlatform, AModel: string);
    function FindCustomerByDocument(const ACompanyId, ADocument: string;
      out AContact: TCustomerContact): Boolean;
    procedure SaveCustomerSkipped(const ASessionId, ANow: string);
    function HasHistory(const ATerminalId: string): Boolean;
    procedure PurgeTerminal(const ATerminalId, ANow: string);
    function FindTableByCode(const AEstablishmentId, ACode: string;
      out ATableId, AIdentification, ARoomName: string; out AActive: Boolean): Boolean;
    function TableDetails(const AEstablishmentId, ATableId: string;
      out AIdentification, ARoomName: string; out AActive: Boolean): Boolean;
    procedure SaveTableCode(const ATableId, AHash, ANow: string);
    procedure AuditAttendance(const AAction, AOutcome, ACompanyId, AEstablishmentId, ATerminalId,
      AEmployeeId, ARequestId, AOrigin: string; const AAt: Int64);
  end;

implementation

uses
  System.Variants, Data.DB, FireDAC.Stan.Param, FireDAC.Stan.Error,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Infrastructure.Core.Database;

const
  PairingKey = 'tablet.pair';
  AttendanceKey = 'tablet.attendance';
  TerminalColumns = 't.id, t.company_id, t.establishment_id, t.table_id, d.identification AS table_identification, ' +
    'd.active AS table_active, r.id AS room_id, r.name AS room_name, r.active AS room_active, t.name, t.active, ' +
    't.kind, t.nickname, t.auto_name, t.device_platform, t.device_model, ' +
    't.last_seen_at, t.created_at, t.updated_at, t.version, ' +
    '(SELECT FIRST 1 c.created_at FROM table_terminal_credentials c WHERE c.terminal_id = t.id ' +
    'AND c.revoked_at IS NULL) AS paired_at, ' +
    '(SELECT MAX(p.expires_at) FROM table_terminal_pairing_codes p WHERE p.terminal_id = t.id ' +
    'AND p.consumed_at IS NULL AND p.cancelled_at IS NULL AND p.expires_at > :now) AS code_expires_at';
  // Fase 9.7: a mesa fixa é opcional; sem ela o terminal pertence só à filial.
  TerminalFrom = ' FROM table_terminals t LEFT JOIN dining_tables d ON d.id = t.table_id ' +
    'LEFT JOIN rooms r ON r.id = d.room_id';

const
  RequestSelect = 'SELECT r.id, r.company_id, r.establishment_id, r.table_id, d.identification, rm.name AS room_name, ' +
    'r.terminal_id, t.name AS terminal_name, r.order_id, o.order_number, o.tab_name, r.kind, r.status, r.created_at, ' +
    'r.acknowledged_at, r.resolved_at, r.cancelled_at, r.version, ' +
    'COALESCE(ua.display_name, '''') AS acknowledged_by_name, ' +
    'COALESCE(ur.display_name, '''') AS resolved_by_name FROM service_requests r ' +
    'JOIN dining_tables d ON d.id = r.table_id JOIN rooms rm ON rm.id = d.room_id ' +
    'JOIN table_terminals t ON t.id = r.terminal_id LEFT JOIN orders o ON o.id = r.order_id ' +
    'LEFT JOIN users ua ON ua.id = r.acknowledged_by LEFT JOIN users ur ON ur.id = r.resolved_by ';
  // Fase 9.7: sessão temporária de mesa, com a comanda (aberta ou em fechamento) e o garçom.
  SessionSelect = 'SELECT s.id, s.company_id, s.establishment_id, s.terminal_id, s.table_id, ' +
    'd.identification AS table_identification, rm.name AS room_name, s.employee_id, ' +
    'u.display_name AS employee_name, s.order_id, o.order_number, o.status, s.opened_at, ' +
    'CASE WHEN o.customer_id IS NULL THEN 0 ELSE 1 END AS customer_identified, ' +
    'CASE WHEN s.customer_skipped_at IS NULL THEN 0 ELSE 1 END AS customer_skipped ' +
    'FROM table_attendance_sessions s JOIN dining_tables d ON d.id = s.table_id ' +
    'JOIN rooms rm ON rm.id = d.room_id LEFT JOIN users u ON u.id = s.employee_id ' +
    'JOIN orders o ON o.id = s.order_id ';

function ReadSessionRow(const AQuery: TFDQuery): TAttendanceSession;
begin
  Result := Default(TAttendanceSession);
  Result.Id := AQuery.FieldByName('id').AsString;
  Result.CompanyId := AQuery.FieldByName('company_id').AsString;
  Result.EstablishmentId := AQuery.FieldByName('establishment_id').AsString;
  Result.TerminalId := AQuery.FieldByName('terminal_id').AsString;
  Result.TableId := AQuery.FieldByName('table_id').AsString;
  Result.TableIdentification := AQuery.FieldByName('table_identification').AsString;
  Result.RoomName := AQuery.FieldByName('room_name').AsString;
  Result.EmployeeId := AQuery.FieldByName('employee_id').AsString;
  Result.EmployeeName := AQuery.FieldByName('employee_name').AsString;
  Result.OrderId := AQuery.FieldByName('order_id').AsString;
  Result.OrderNumber := AQuery.FieldByName('order_number').AsInteger;
  Result.Status := AQuery.FieldByName('status').AsString;
  Result.OpenedAt := AQuery.FieldByName('opened_at').AsString;
  Result.CustomerIdentified := AQuery.FieldByName('customer_identified').AsInteger = 1;
  Result.CustomerSkipped := AQuery.FieldByName('customer_skipped').AsInteger = 1;
end;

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
    Row.TabName := AQuery.FieldByName('tab_name').AsString;
    Row.Kind := AQuery.FieldByName('kind').AsString;
    Row.Status := AQuery.FieldByName('status').AsString;
    Row.CreatedAt := AQuery.FieldByName('created_at').AsString;
    Row.AcknowledgedAt := AQuery.FieldByName('acknowledged_at').AsString;
    Row.ResolvedAt := AQuery.FieldByName('resolved_at').AsString;
    Row.CancelledAt := AQuery.FieldByName('cancelled_at').AsString;
    Row.AcknowledgedByName := AQuery.FieldByName('acknowledged_by_name').AsString;
    Row.ResolvedByName := AQuery.FieldByName('resolved_by_name').AsString;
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
  // Sem mesa fixa (Fase 9.7) não há mesa para estar inativa.
  ATerminal.TableActive := (ATerminal.TableId = '') or
    ((AQuery.FieldByName('table_active').AsInteger = 1) and (AQuery.FieldByName('room_active').AsInteger = 1));
  ATerminal.RoomId := AQuery.FieldByName('room_id').AsString;
  ATerminal.RoomName := AQuery.FieldByName('room_name').AsString;
  ATerminal.Name := AQuery.FieldByName('name').AsString;
  ATerminal.Kind := AQuery.FieldByName('kind').AsString;
  ATerminal.Nickname := AQuery.FieldByName('nickname').AsString;
  ATerminal.AutoName := AQuery.FieldByName('auto_name').AsInteger = 1;
  ATerminal.DevicePlatform := AQuery.FieldByName('device_platform').AsString;
  ATerminal.DeviceModel := AQuery.FieldByName('device_model').AsString;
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
  Q := NewQuery('INSERT INTO table_terminals (id, company_id, establishment_id, table_id, kind, name, nickname, ' +
    'auto_name, device_platform, device_model, active, version) ' +
    'VALUES (:id, :company, :e, :t, :kind, :name, :nick, :auto, :platform, :model, :active, 1)');
  try
    Q.ParamByName('id').AsString := ATerminal.Id;
    Q.ParamByName('company').AsString := ATerminal.CompanyId;
    Q.ParamByName('e').AsString := ATerminal.EstablishmentId;
    Q.ParamByName('t').Value := Nullable(ATerminal.TableId);
    Q.ParamByName('kind').AsString := ATerminal.Kind;
    Q.ParamByName('name').AsString := ATerminal.Name;
    Q.ParamByName('nick').Value := Nullable(ATerminal.Nickname);
    Q.ParamByName('auto').AsInteger := Ord(ATerminal.AutoName);
    Q.ParamByName('platform').Value := Nullable(ATerminal.DevicePlatform);
    Q.ParamByName('model').Value := Nullable(ATerminal.DeviceModel);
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
  Q := NewQuery('UPDATE table_terminals SET name = :name, nickname = :nick, auto_name = :auto, ' +
    'table_id = :t, active = :active, version = :v, updated_at = :u WHERE id = :id');
  try
    Q.ParamByName('name').AsString := ATerminal.Name;
    Q.ParamByName('nick').Value := Nullable(ATerminal.Nickname);
    Q.ParamByName('auto').AsInteger := Ord(ATerminal.AutoName);
    Q.ParamByName('t').Value := Nullable(ATerminal.TableId);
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

procedure TTableTerminalRepository.InsertCredential(const AId, ATerminalId, AHash, ANow, AExpiresAt: string);
begin
  FConnection.ExecSQL('INSERT INTO table_terminal_credentials (id, terminal_id, secret_hash, created_at, expires_at) ' +
    'VALUES (:id, :t, :h, :now, :expires)',
    [AId, ATerminalId, AHash, ANow, Nullable(AExpiresAt)]);
end;

function TTableTerminalRepository.PanelCredentialDays(const ATerminalId: string): Integer;
begin
  Result := FConnection.ExecSQLScalar(
    'SELECT COALESCE(s.credential_days, 90) FROM table_terminals t ' +
    'LEFT JOIN public_panel_settings s ON s.establishment_id = t.establishment_id WHERE t.id = :id',
    [ATerminalId]);
  if Result < 1 then Result := 90;
end;

function TTableTerminalRepository.Identify(const ASecretHash, AKind, ANow: string;
  out AIdentity: TTerminalIdentity): Boolean;
var
  Q: TFDQuery;
  TableId, TableIdentification, RoomName, LastSeenAt: string;
  HasLogo: Boolean;
  Session: TAttendanceSession;
begin
  AIdentity := Default(TTerminalIdentity);
  TableId := '';
  TableIdentification := '';
  RoomName := '';
  LastSeenAt := '';
  HasLogo := False;
  Q := NewQuery('SELECT t.id, t.name, t.company_id, co.name AS company_name, t.establishment_id, ' +
    'e.name AS establishment_name, t.table_id, d.identification, r.name AS room_name, t.last_seen_at, ' +
    'c.expires_at, ' +
    '(SELECT COUNT(*) FROM company_logos l WHERE l.company_id = t.company_id) AS logos ' +
    'FROM table_terminal_credentials c JOIN table_terminals t ON t.id = c.terminal_id ' +
    'LEFT JOIN dining_tables d ON d.id = t.table_id LEFT JOIN rooms r ON r.id = d.room_id ' +
    'JOIN establishments e ON e.id = t.establishment_id JOIN companies co ON co.id = t.company_id ' +
    'WHERE c.secret_hash = :h AND c.revoked_at IS NULL AND t.active = 1 AND e.active = 1 AND co.active = 1 ' +
    'AND (c.expires_at IS NULL OR c.expires_at > :now) ' +
    'AND t.kind = :kind AND (t.table_id IS NULL OR (d.active = 1 AND r.active = 1))');
  try
    Q.ParamByName('h').AsString := ASecretHash;
    Q.ParamByName('kind').AsString := AKind;
    Q.ParamByName('now').AsString := ANow;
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
      AIdentity.CredentialExpiresAt := Q.FieldByName('expires_at').AsString;
      // Fase 9.9: a mesa fixa legada não autoriza mais nenhuma operação; a mesa efetiva vem
      // exclusivamente da sessão iniciada pelo garçom (bloco abaixo).
      AIdentity.FixedTableId := Q.FieldByName('table_id').AsString;
      TableId := '';
      TableIdentification := '';
      RoomName := '';
      LastSeenAt := Q.FieldByName('last_seen_at').AsString;
      HasLogo := Q.FieldByName('logos').AsInteger > 0;
    end;
  finally
    Q.Free;
  end;
  if not Result then
    Exit;
  AIdentity.LastSeenAt := LastSeenAt;
  AIdentity.HasLogo := HasLogo;
  // A sessão ativa do garçom manda na mesa; sem ela vale a mesa fixa (legado) ou nenhuma.
  if FindActiveSession(AIdentity.TerminalId, Session) then
  begin
    TableId := Session.TableId;
    TableIdentification := Session.TableIdentification;
    RoomName := Session.RoomName;
    AIdentity.SessionId := Session.Id;
    AIdentity.EmployeeId := Session.EmployeeId;
    AIdentity.EmployeeName := Session.EmployeeName;
    AIdentity.AttendanceId := Session.OrderId;
  end;
  AIdentity.TableId := TableId;
  AIdentity.TableIdentification := TableIdentification;
  AIdentity.RoomName := RoomName;
end;

function TTableTerminalRepository.PairingBlocker(const ATerminalId, AKind: string): string;
var
  Q: TFDQuery;
  TableId: string;
begin
  Q := NewQuery('SELECT t.active, t.kind, t.table_id, d.active AS table_active, r.active AS room_active ' +
    'FROM table_terminals t LEFT JOIN dining_tables d ON d.id = t.table_id ' +
    'LEFT JOIN rooms r ON r.id = d.room_id WHERE t.id = :t');
  try
    Q.ParamByName('t').AsString := ATerminalId;
    Q.Open;
    if Q.Eof or (Q.FieldByName('active').AsInteger <> 1) or
      (Q.FieldByName('kind').AsString <> AKind) then
      Result := 'terminal_inactive'
    else
    begin
      TableId := Q.FieldByName('table_id').AsString;
      // Sem mesa fixa (Fase 9.7) o aparelho pode parear: a mesa vem da sessão do garçom.
      if (TableId <> '') and
        ((Q.FieldByName('table_active').AsInteger <> 1) or (Q.FieldByName('room_active').AsInteger <> 1)) then
        Result := 'table_inactive'
      else
        Result := '';
    end;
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

function TTableTerminalRepository.ReadAttempt(const AKey, AOrigin: string): TLoginAttempt;
var
  Q: TFDQuery;
begin
  Result := Default(TLoginAttempt);
  Q := NewQuery('SELECT window_start, failures, blocked_until FROM login_attempts ' +
    'WHERE identity_key = :k AND origin = :o');
  try
    Q.ParamByName('k').AsString := AKey;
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

procedure TTableTerminalRepository.SaveAttempt(const AKey, AOrigin: string; const AAttempt: TLoginAttempt);
begin
  FConnection.ExecSQL('UPDATE OR INSERT INTO login_attempts (identity_key, origin, window_start, failures, ' +
    'blocked_until) VALUES (:k, :o, :w, :f, :b) MATCHING (identity_key, origin)',
    [AKey, AOrigin, AAttempt.WindowStart, AAttempt.Failures, AAttempt.BlockedUntil]);
end;

procedure TTableTerminalRepository.ClearAttempt(const AKey, AOrigin: string);
begin
  FConnection.ExecSQL('DELETE FROM login_attempts WHERE identity_key = :k AND origin = :o', [AKey, AOrigin]);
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

function TTableTerminalRepository.ListTableTabs(const AEstablishmentId, ATableId: string): TArray<TTableTab>;
var
  Q: TFDQuery;
  Tab: TTableTab;
begin
  Result := nil;
  Q := NewQuery('SELECT id, order_number, tab_name FROM orders WHERE establishment_id = :e AND table_id = :t ' +
    'AND status IN (''open'', ''closing'') ORDER BY opened_at, order_number');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('t').AsString := ATableId;
    Q.Open;
    while not Q.Eof do
    begin
      Tab := Default(TTableTab);
      Tab.OrderId := Q.FieldByName('id').AsString;
      Tab.OrderNumber := Q.FieldByName('order_number').AsInteger;
      Tab.Name := Q.FieldByName('tab_name').AsString;
      Result := Result + [Tab];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TTableTerminalRepository.FindOpenRequest(const AEstablishmentId, ATableId, AKind, AOrderId: string;
  out ARequest: TServiceRequest): Boolean;
var
  Q: TFDQuery;
  Rows: TArray<TServiceRequest>;
begin
  ARequest := Default(TServiceRequest);
  Q := NewQuery(RequestSelect + 'WHERE r.establishment_id = :e AND r.table_id = :t AND r.kind = :k AND ' +
    'r.status IN (''pending'', ''acknowledged'') AND (r.kind <> ''bill'' OR r.order_id = :o)');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('t').AsString := ATableId;
    Q.ParamByName('k').AsString := AKind;
    Q.ParamByName('o').AsString := AOrderId;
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

{ Fase 9.7: sessão temporária de mesa, PIN do funcionário e código da mesa }

function TTableTerminalRepository.FindActiveSession(const ATerminalId: string;
  out ASession: TAttendanceSession): Boolean;
var
  Q: TFDQuery;
begin
  ASession := Default(TAttendanceSession);
  // Só vale a sessão cuja comanda continua aberta ou em fechamento e cuja mesa/ambiente estão ativos.
  Q := NewQuery(SessionSelect + 'WHERE s.terminal_id = :t AND s.ended_at IS NULL ' +
    'AND o.status IN (''open'', ''closing'') AND d.active = 1 AND rm.active = 1 ORDER BY s.opened_at DESC');
  try
    Q.ParamByName('t').AsString := ATerminalId;
    Q.Open;
    Result := not Q.Eof;
    if Result then
      ASession := ReadSessionRow(Q);
  finally
    Q.Free;
  end;
end;

procedure TTableTerminalRepository.EndSession(const AId, ANow, AReason: string);
begin
  FConnection.ExecSQL('UPDATE table_attendance_sessions SET ended_at = :now, end_reason = :r, ' +
    'version = version + 1 WHERE id = :id AND ended_at IS NULL', [ANow, AReason, AId]);
end;

procedure TTableTerminalRepository.EndStaleSessions(const ATerminalId, ANow: string);
begin
  // A comanda paga/encerrada ou a mesa/ambiente inativado liberam o aparelho sem depender de quem
  // fechou o caixa ou de quem inativou a mesa.
  FConnection.ExecSQL('UPDATE table_attendance_sessions SET ended_at = :now, end_reason = ''order_closed'', ' +
    'version = version + 1 WHERE terminal_id = :t AND ended_at IS NULL AND (order_id IN ' +
    '(SELECT id FROM orders WHERE status NOT IN (''open'', ''closing'')) OR table_id IN ' +
    '(SELECT d.id FROM dining_tables d JOIN rooms r ON r.id = d.room_id WHERE d.active = 0 OR r.active = 0))',
    [ANow, ATerminalId]);
end;

procedure TTableTerminalRepository.EndSessionsOfTerminal(const ATerminalId, ANow, AReason: string);
begin
  FConnection.ExecSQL('UPDATE table_attendance_sessions SET ended_at = :now, end_reason = :r, ' +
    'version = version + 1 WHERE terminal_id = :t AND ended_at IS NULL', [ANow, AReason, ATerminalId]);
end;

procedure TTableTerminalRepository.InsertSession(const ASession: TAttendanceSession);
begin
  FConnection.ExecSQL('INSERT INTO table_attendance_sessions (id, company_id, establishment_id, terminal_id, ' +
    'order_id, table_id, employee_id, opened_at, version) ' +
    'VALUES (:id, :c, :e, :terminal, :o, :t, NULLIF(CAST(:u AS VARCHAR(36)), ''''), :at, 1)',
    [ASession.Id, ASession.CompanyId, ASession.EstablishmentId, ASession.TerminalId, ASession.OrderId,
    ASession.TableId, ASession.EmployeeId, ASession.OpenedAt]);
end;

function TTableTerminalRepository.FindEmployeePin(const ACompanyId, AEstablishmentId, AHmac,
  ALegacyLookup: string; out AUserId, AName, AHash: string; out ALegacyMatch: Boolean): Boolean;
var
  Q: TFDQuery;
begin
  AUserId := '';
  AName := '';
  AHash := '';
  ALegacyMatch := False;
  // Funcionário ativo com vínculo ativo nesta filial (instalação, empresa ou estabelecimento).
  // HMAC (Fase 9.9) ou lookup SHA-256 legado; o serviço migra o legado após o Argon2id.
  Q := NewQuery('SELECT FIRST 1 u.id, u.display_name, u.pin_hash, ' +
    'CASE WHEN u.pin_hmac = :hm THEN 0 ELSE 1 END AS legacy FROM users u ' +
    'WHERE (u.pin_hmac = :hm OR u.pin_lookup = :lk) ' +
    'AND u.active = 1 AND EXISTS (SELECT 1 FROM role_bindings b JOIN roles r ON r.id = b.role_id AND r.active = 1 ' +
    'WHERE b.user_id = u.id AND (b.scope_kind = ''installation'' OR ' +
    '(b.scope_kind = ''company'' AND b.company_id = :c) OR ' +
    '(b.scope_kind = ''establishment'' AND b.establishment_id = :e)))');
  try
    Q.ParamByName('hm').AsString := AHmac;
    Q.ParamByName('lk').AsString := ALegacyLookup;
    Q.ParamByName('c').AsString := ACompanyId;
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.Open;
    Result := not Q.Eof;
    if Result then
    begin
      AUserId := Q.FieldByName('id').AsString;
      AName := Q.FieldByName('display_name').AsString;
      AHash := Q.FieldByName('pin_hash').AsString;
      ALegacyMatch := Q.FieldByName('legacy').AsInteger = 1;
    end;
  finally
    Q.Free;
  end;
end;

procedure TTableTerminalRepository.SavePinHmac(const AUserId, AHmac, ANow: string; const AEpoch: Int64);
begin
  // pin_hmac_created_at é VARCHAR(24) (texto ISO); users.updated_at é BIGINT (epoch).
  FConnection.ExecSQL('UPDATE users SET pin_hmac = :hmac, pin_hmac_created_at = :now, pin_lookup = NULL, ' +
    'version = version + 1, updated_at = :epoch WHERE id = :id', [AHmac, ANow, AEpoch, AUserId]);
end;

procedure TTableTerminalRepository.SaveDeviceMetadata(const ATerminalId, APlatform, AModel: string);
begin
  FConnection.ExecSQL('UPDATE table_terminals SET device_platform = NULLIF(:platform, ''''), ' +
    'device_model = NULLIF(:model, ''''), updated_at = utc_now() WHERE id = :id',
    [APlatform, AModel, ATerminalId]);
end;

function TTableTerminalRepository.FindCustomerByDocument(const ACompanyId, ADocument: string;
  out AContact: TCustomerContact): Boolean;
var
  Q: TFDQuery;
begin
  AContact := Default(TCustomerContact);
  Q := NewQuery('SELECT FIRST 1 id, name, COALESCE(phone, '''') AS phone FROM customers ' +
    'WHERE company_id = :c AND document = :d AND active = 1');
  try
    Q.ParamByName('c').AsString := ACompanyId;
    Q.ParamByName('d').AsString := ADocument;
    Q.Open;
    Result := not Q.Eof;
    if Result then
    begin
      AContact.Id := Q.FieldByName('id').AsString;
      AContact.Name := Q.FieldByName('name').AsString;
      AContact.Phone := Q.FieldByName('phone').AsString;
      AContact.Active := True;
    end;
  finally
    Q.Free;
  end;
end;

procedure TTableTerminalRepository.SaveCustomerSkipped(const ASessionId, ANow: string);
begin
  FConnection.ExecSQL('UPDATE table_attendance_sessions SET customer_skipped_at = :now, version = version + 1 ' +
    'WHERE id = :id AND ended_at IS NULL', [ANow, ASessionId]);
end;

function TTableTerminalRepository.HasHistory(const ATerminalId: string): Boolean;
  function Count(const ASql: string): Int64;
  begin
    Result := FConnection.ExecSQLScalar(ASql, [ATerminalId]);
  end;
begin
  // Consultas simples: o Firebird não aceita somar subconsultas escalares sem parênteses externos.
  Result := (Count('SELECT COUNT(*) FROM table_attendance_sessions WHERE terminal_id = :t') +
    Count('SELECT COUNT(*) FROM service_requests WHERE terminal_id = :t') +
    Count('SELECT COUNT(*) FROM tablet_order_submissions WHERE terminal_id = :t') +
    Count('SELECT COUNT(*) FROM print_jobs WHERE terminal_id = :t')) > 0;
end;

procedure TTableTerminalRepository.PurgeTerminal(const ATerminalId, ANow: string);
begin
  // Credenciais e códigos são artefatos de autenticação, não histórico de negócio.
  FConnection.ExecSQL('UPDATE table_terminal_credentials SET revoked_at = :now, revoke_reason = ''deleted'' ' +
    'WHERE terminal_id = :t AND revoked_at IS NULL', [ANow, ATerminalId]);
  FConnection.ExecSQL('DELETE FROM table_terminal_pairing_codes WHERE terminal_id = :t', [ATerminalId]);
  FConnection.ExecSQL('DELETE FROM table_terminal_credentials WHERE terminal_id = :t', [ATerminalId]);
  FConnection.ExecSQL('DELETE FROM table_terminals WHERE id = :t', [ATerminalId]);
end;

function TTableTerminalRepository.FindTableByCode(const AEstablishmentId, ACode: string;
  out ATableId, AIdentification, ARoomName: string; out AActive: Boolean): Boolean;
var
  Q: TFDQuery;
begin
  ATableId := '';
  AIdentification := '';
  ARoomName := '';
  AActive := False;
  Q := NewQuery('SELECT d.id, d.identification, r.name AS room_name, d.active, r.active AS room_active ' +
    'FROM dining_tables d JOIN rooms r ON r.id = d.room_id ' +
    'WHERE d.establishment_id = :e AND UPPER(TRIM(d.identification)) = :code');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('code').AsString := ACode;
    Q.Open;
    Result := not Q.Eof;
    if Result then
    begin
      ATableId := Q.FieldByName('id').AsString;
      AIdentification := Q.FieldByName('identification').AsString;
      ARoomName := Q.FieldByName('room_name').AsString;
      AActive := (Q.FieldByName('active').AsInteger = 1) and (Q.FieldByName('room_active').AsInteger = 1);
      // O identificador passou a ser o código; duplicidade na filial é ambígua e deve ser corrigida
      // no cadastro. Não revela a existência de mais de uma mesa ao tablet.
      Q.Next;
      if not Q.Eof then
      begin
        ATableId := ''; AIdentification := ''; ARoomName := ''; AActive := False;
        Result := False;
      end;
    end;
  finally
    Q.Free;
  end;
end;

function TTableTerminalRepository.TableDetails(const AEstablishmentId, ATableId: string;
  out AIdentification, ARoomName: string; out AActive: Boolean): Boolean;
var
  Q: TFDQuery;
begin
  AIdentification := '';
  ARoomName := '';
  AActive := False;
  Q := NewQuery('SELECT d.identification, r.name AS room_name, d.active, r.active AS room_active ' +
    'FROM dining_tables d JOIN rooms r ON r.id = d.room_id WHERE d.id = :id AND d.establishment_id = :e');
  try
    Q.ParamByName('id').AsString := ATableId;
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.Open;
    Result := not Q.Eof;
    if Result then
    begin
      AIdentification := Q.FieldByName('identification').AsString;
      ARoomName := Q.FieldByName('room_name').AsString;
      AActive := (Q.FieldByName('active').AsInteger = 1) and (Q.FieldByName('room_active').AsInteger = 1);
    end;
  finally
    Q.Free;
  end;
end;

procedure TTableTerminalRepository.SaveTableCode(const ATableId, AHash, ANow: string);
begin
  FConnection.ExecSQL('UPDATE dining_tables SET access_code_hash = :h, access_code_created_at = :now, ' +
    'updated_at = :now WHERE id = :id', [AHash, ANow, ATableId]);
end;

procedure TTableTerminalRepository.AuditAttendance(const AAction, AOutcome, ACompanyId, AEstablishmentId,
  ATerminalId, AEmployeeId, ARequestId, AOrigin: string; const AAt: Int64);
begin
  FConnection.ExecSQL('INSERT INTO audit_events (actor_id, company_id, establishment_id, action, outcome, ' +
    'request_id, origin, occurred_at, resource_id) VALUES (' +
    'NULLIF(CAST(:u AS VARCHAR(36)), ''''), NULLIF(CAST(:c AS VARCHAR(36)), ''''), ' +
    'NULLIF(CAST(:e AS VARCHAR(36)), ''''), :a, :o, :r, :origin, :at, NULLIF(CAST(:t AS VARCHAR(400)), ''''))',
    [AEmployeeId, ACompanyId, AEstablishmentId, AAction, AOutcome, ARequestId, AOrigin, AAt, ATerminalId]);
end;

end.
