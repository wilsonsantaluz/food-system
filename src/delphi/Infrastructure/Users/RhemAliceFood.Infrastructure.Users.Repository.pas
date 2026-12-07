unit RhemAliceFood.Infrastructure.Users.Repository;

// Persistência FireDAC/Firebird. SQL parametrizado; hash de senha nunca vai para auditoria.

interface

uses
  RhemAliceFood.Application.Core.Access,
  FireDAC.Comp.Client,
  RhemAliceFood.Application.Users.Types,
  RhemAliceFood.Application.Users.Ports;

type
  TUserRepository = class(TInterfacedObject, IUserRepository)
  private
    FConnection: TFDConnection;
    function Open(const ASql: string; const AParams: array of Variant): TFDQuery;
    procedure Execute(const ASql: string; const AParams: array of Variant);
    function ReadUser(const AQuery: TFDQuery): TUserView;
  public
    constructor Create(const AConnection: TFDConnection);
    function ListUsers(const ASearch: string; const AActive, APage, APageSize: Integer): TUserPage;
    function FindUser(const AId: string; out AUser: TUserView): Boolean;
    function FindUserByLogin(const ALogin: string; out AUser: TUserView): Boolean;
    procedure InsertUser(const AUser: TUserView; const AHash: string; const ANow: Int64);
    function UpdateUser(const AUser: TUserView; const AExpectedVersion: Integer; const ANow: Int64): Boolean;
    procedure ReplacePassword(const AUserId, AHash: string; const ANow: Int64);
    procedure ReplacePin(const AUserId, AHmac, AHash: string; const ANow: Int64);
    procedure ClearPin(const AUserId: string; const ANow: Int64);
    procedure RevokeSessions(const AUserId: string; const ANow: Int64);
    function UserHasHistory(const AUserId: string): Boolean;
    function IsLastAdministrator(const AUserId: string): Boolean;
    procedure DeleteUserAccount(const AUserId: string);
    function Contexts(const AUserId: string): TUserContexts;
    procedure Audit(const AAction, AResourceId: string; const AContext: TAccessContext);
  end;

implementation

uses
  System.SysUtils, System.Variants, FireDAC.Stan.Param, FireDAC.Stan.Error,
  RhemAliceFood.Application.Core.Errors,
  RhemAliceFood.Application.Identity.Types,
  RhemAliceFood.Infrastructure.Context.Database,
  RhemAliceFood.Infrastructure.Repositories.Records;

const
  ActiveBinding = 'role_bindings b JOIN roles r ON r.id=b.role_id AND r.active=1';

constructor TUserRepository.Create(const AConnection: TFDConnection);
begin
  inherited Create;
  FConnection := AConnection;
end;

function TUserRepository.Open(const ASql: string; const AParams: array of Variant): TFDQuery;
begin
  if not FConnection.InTransaction then raise EInvalidOpException.Create('access_requires_transaction');
  Result := TFDQuery.Create(nil);
  try
    Result.Connection := FConnection;
    Result.Open(ASql, AParams);
  except
    Result.Free;
    raise;
  end;
end;

procedure TUserRepository.Execute(const ASql: string; const AParams: array of Variant);
begin
  if not FConnection.InTransaction then raise EInvalidOpException.Create('access_requires_transaction');
  try
    FConnection.ExecSQL(ASql, AParams);
  except
    on E: EFDDBEngineException do
    begin
      if IsDuplicateKey(E) then raise ERecordDuplicate.Create('duplicate_record');
      case E.Kind of
        ekFKViolated: raise ESecurityValidation.Create('invalid_reference');
      end;
      raise;
    end;
  end;
end;

function TUserRepository.ReadUser(const AQuery: TFDQuery): TUserView;
begin
  Result.Id := AQuery.FieldByName('id').AsString;
  Result.Login := AQuery.FieldByName('login').AsString;
  Result.DisplayName := AQuery.FieldByName('display_name').AsString;
  if AQuery.FindField('email') <> nil then Result.Email := AQuery.FieldByName('email').AsString
  else Result.Email := '';
  Result.Active := AQuery.FieldByName('active').AsInteger = 1;
  Result.HasPin := AQuery.FieldByName('has_pin').AsInteger = 1;
  Result.Version := AQuery.FieldByName('version').AsInteger;
end;

function TUserRepository.ListUsers(const ASearch: string; const AActive, APage, APageSize: Integer): TUserPage;
const Where = ' FROM users WHERE (CAST(:active AS INTEGER)=-1 OR active=:active) AND ' +
  '(CAST(:q AS VARCHAR(200))='''' OR POSITION(LOWER(CAST(:q AS VARCHAR(200))) IN LOWER(login))>0 OR ' +
  'POSITION(LOWER(CAST(:q AS VARCHAR(200))) IN LOWER(display_name))>0)';
var Q: TFDQuery; Count: Integer;
begin
  Q := Open('SELECT count(*) AS total' + Where, [AActive, ASearch]);
  try Result.Total := Q.FieldByName('total').AsLargeInt; finally Q.Free; end;
  Result.Page := APage; Result.PageSize := APageSize;
  Q := Open('SELECT id,login,display_name,COALESCE(email,'''') AS email,active,version,CASE WHEN pin_hash IS NULL THEN 0 ELSE 1 END AS has_pin' +
    Where + ' ORDER BY login OFFSET :offset ROWS FETCH NEXT :size ROWS ONLY',
    [AActive, ASearch, (APage - 1) * APageSize, APageSize]);
  try
    Count := 0; SetLength(Result.Items, APageSize);
    while not Q.Eof do begin Result.Items[Count] := ReadUser(Q); Inc(Count); Q.Next; end;
    SetLength(Result.Items, Count);
  finally Q.Free; end;
end;

function TUserRepository.FindUser(const AId: string; out AUser: TUserView): Boolean;
var Q: TFDQuery;
begin
  Q := Open('SELECT id,login,display_name,COALESCE(email,'''') AS email,active,version,CASE WHEN pin_hash IS NULL THEN 0 ELSE 1 END AS has_pin' +
    ' FROM users WHERE id=:id', [AId]);
  try
    Result := not Q.Eof;
    if Result then AUser := ReadUser(Q);
  finally Q.Free; end;
end;

function TUserRepository.FindUserByLogin(const ALogin: string; out AUser: TUserView): Boolean;
var Q: TFDQuery;
begin
  Q := Open('SELECT id,login,display_name,COALESCE(email,'''') AS email,active,version,CASE WHEN pin_hash IS NULL THEN 0 ELSE 1 END AS has_pin' +
    ' FROM users WHERE login=:login', [LowerCase(ALogin)]);
  try
    Result := not Q.Eof;
    if Result then AUser := ReadUser(Q);
  finally Q.Free; end;
end;

procedure TUserRepository.InsertUser(const AUser: TUserView; const AHash: string; const ANow: Int64);
begin
  Execute('INSERT INTO users(id,login,display_name,email,password_hash,active,version,created_at,updated_at) ' +
    'VALUES (:id,:login,:name,NULLIF(:email,''''),:hash,1,1,:now,:now2)', [AUser.Id, AUser.Login, AUser.DisplayName, AUser.Email, AHash, ANow, ANow]);
end;

function TUserRepository.UpdateUser(const AUser: TUserView; const AExpectedVersion: Integer; const ANow: Int64): Boolean;
begin
  if not FConnection.InTransaction then raise EInvalidOpException.Create('access_requires_transaction');
  Result := FConnection.ExecSQL('UPDATE users SET display_name=:name,active=:active,version=version+1,updated_at=:now ' +
    'WHERE id=:id AND version=:expected', [AUser.DisplayName, Ord(AUser.Active), ANow, AUser.Id, AExpectedVersion]) = 1;
end;

procedure TUserRepository.ReplacePassword(const AUserId, AHash: string; const ANow: Int64);
begin
  Execute('UPDATE users SET password_hash=:hash,version=version+1,updated_at=:now WHERE id=:id', [AHash, ANow, AUserId]);
end;

procedure TUserRepository.ReplacePin(const AUserId, AHmac, AHash: string; const ANow: Int64);
begin
  // pin_hmac é único na instalação: duplicado vira ERecordDuplicate e a API responde 422.
  Execute('UPDATE users SET pin_hmac=NULLIF(:hmac,''''),pin_hmac_created_at=:at,pin_lookup=NULL,pin_hash=:hash,' +
    'pin_created_at=:at,version=version+1,updated_at=:now WHERE id=:id',
    [AHmac, IntToStr(ANow), AHash, ANow, AUserId]);
end;

procedure TUserRepository.ClearPin(const AUserId: string; const ANow: Int64);
begin
  Execute('UPDATE users SET pin_hmac=NULL,pin_hmac_created_at=NULL,pin_lookup=NULL,pin_hash=NULL,' +
    'pin_created_at=NULL,version=version+1,updated_at=:now WHERE id=:id', [ANow, AUserId]);
end;

procedure TUserRepository.RevokeSessions(const AUserId: string; const ANow: Int64);
begin
  Execute('UPDATE sessions SET revoked_at=:now WHERE user_id=:user AND revoked_at IS NULL', [ANow, AUserId]);
end;

function TUserRepository.UserHasHistory(const AUserId: string): Boolean;
begin
  Result := FConnection.ExecSQLScalar('SELECT ' +
    '(SELECT COUNT(*) FROM orders WHERE opened_by=:u OR closed_by=:u OR attendant_id=:u OR courier_id=:u) + ' +
    '(SELECT COUNT(*) FROM audit_events WHERE actor_id=:u) + ' +
    '(SELECT COUNT(*) FROM cash_sessions WHERE opened_by=:u OR closed_by=:u) + ' +
    '(SELECT COUNT(*) FROM cash_movements WHERE created_by=:u) + ' +
    '(SELECT COUNT(*) FROM customer_ledger WHERE created_by=:u) + ' +
    '(SELECT COUNT(*) FROM print_jobs WHERE created_by=:u OR printed_by=:u) + ' +
    '(SELECT COUNT(*) FROM service_requests WHERE acknowledged_by=:u OR resolved_by=:u) + ' +
    '(SELECT COUNT(*) FROM table_attendance_sessions WHERE employee_id=:u) + ' +
    '(SELECT COUNT(*) FROM table_terminal_pairing_codes WHERE created_by=:u) + ' +
    '(SELECT COUNT(*) FROM installations WHERE initial_administrator_id=:u)',
    [AUserId]) > 0;
end;

function TUserRepository.IsLastAdministrator(const AUserId: string): Boolean;
begin
  Result := FConnection.ExecSQLScalar('SELECT COUNT(DISTINCT u.id) FROM users u ' +
    'JOIN role_bindings b ON b.user_id=u.id AND b.scope_kind=''installation'' ' +
    'JOIN roles r ON r.id=b.role_id AND r.active=1 ' +
    'JOIN role_permissions rp ON rp.role_id=b.role_id AND rp.permission_code=''users.write'' ' +
    'WHERE u.active=1') <= 1;
  if Result then
    Result := FConnection.ExecSQLScalar('SELECT COUNT(*) FROM users u ' +
      'JOIN role_bindings b ON b.user_id=u.id AND b.scope_kind=''installation'' ' +
      'JOIN roles r ON r.id=b.role_id AND r.active=1 ' +
      'JOIN role_permissions rp ON rp.role_id=b.role_id AND rp.permission_code=''users.write'' ' +
      'WHERE u.id=:u AND u.active=1', [AUserId]) > 0;
end;

procedure TUserRepository.DeleteUserAccount(const AUserId: string);
begin
  Execute('DELETE FROM sessions WHERE user_id=:u', [AUserId]);
  Execute('DELETE FROM role_bindings WHERE user_id=:u', [AUserId]);
  Execute('DELETE FROM users WHERE id=:u', [AUserId]);
end;

function TUserRepository.Contexts(const AUserId: string): TUserContexts;
var Q: TFDQuery; Count, CompanyIndex, E: Integer; Installation: Integer;
begin
  Result := Default(TUserContexts);
  Q := Open('SELECT DISTINCT rp.permission_code FROM ' + ActiveBinding +
    ' JOIN role_permissions rp ON rp.role_id=r.id WHERE b.user_id=:user ORDER BY 1', [AUserId]);
  try
    Count := 0;
    while not Q.Eof do
    begin
      SetLength(Result.Permissions, Count + 1); Result.Permissions[Count] := Q.Fields[0].AsString;
      Inc(Count); Q.Next;
    end;
  finally Q.Free; end;
  Q := Open('SELECT count(*) FROM ' + ActiveBinding + ' WHERE b.user_id=:user AND b.scope_kind=''installation''', [AUserId]);
  try Installation := Ord(Q.Fields[0].AsInteger > 0); finally Q.Free; end;
  Result.Installation := Installation = 1;
  // Empresas/filiais ativas alcançadas pelos vínculos (instalação alcança todas).
  Q := Open('SELECT c.id AS cid, c.name AS cname, coalesce(e.id,'''') AS eid, coalesce(e.name,'''') AS ename ' +
    'FROM companies c LEFT JOIN establishments e ON e.company_id=c.id AND e.active=1 AND (:inst=1 OR ' +
    'EXISTS(SELECT 1 FROM ' + ActiveBinding + ' WHERE b.user_id=:user AND b.scope_kind=''company'' AND b.company_id=c.id) OR ' +
    'EXISTS(SELECT 1 FROM ' + ActiveBinding + ' WHERE b.user_id=:user AND b.scope_kind=''establishment'' AND b.establishment_id=e.id)) ' +
    'WHERE c.active=1 AND (:inst=1 OR EXISTS(SELECT 1 FROM ' + ActiveBinding + ' WHERE b.user_id=:user AND b.company_id=c.id)) ' +
    'ORDER BY c.name, c.id, e.name, e.id', [Installation, AUserId]);
  try
    CompanyIndex := -1;
    while not Q.Eof do
    begin
      if (CompanyIndex < 0) or (Result.Companies[CompanyIndex].Id <> Q.FieldByName('cid').AsString) then
      begin
        Inc(CompanyIndex); SetLength(Result.Companies, CompanyIndex + 1);
        Result.Companies[CompanyIndex].Id := Q.FieldByName('cid').AsString;
        Result.Companies[CompanyIndex].Name := Q.FieldByName('cname').AsString;
      end;
      if Q.FieldByName('eid').AsString <> '' then
      begin
        E := Length(Result.Companies[CompanyIndex].Establishments);
        SetLength(Result.Companies[CompanyIndex].Establishments, E + 1);
        Result.Companies[CompanyIndex].Establishments[E].Id := Q.FieldByName('eid').AsString;
        Result.Companies[CompanyIndex].Establishments[E].Name := Q.FieldByName('ename').AsString;
      end;
      Q.Next;
    end;
  finally Q.Free; end;
end;

procedure TUserRepository.Audit(const AAction, AResourceId: string; const AContext: TAccessContext);
begin
  FConnection.ExecSQL('INSERT INTO audit_events(actor_id,action,outcome,request_id,origin,occurred_at,resource_id) ' +
    'VALUES (:actor,:action,''success'',:request,:origin,:now,:resource)',
    [AContext.Identity.UserId, AAction, AContext.RequestId, AContext.Origin, AContext.At, AResourceId]);
end;

end.
