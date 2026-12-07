unit RhemAliceFood.Infrastructure.Repositories.Access;

// Persistência FireDAC/SQLite de usuários, perfis, permissões e vínculos (3.1).
// SQL parametrizado; hash de senha nunca sai deste repositório nem vai para auditoria.

interface

uses
  RhemAliceFood.Application.Core.Access,
  FireDAC.Comp.Client, RhemAliceFood.Application.Services.Security, RhemAliceFood.Application.Services.Records,
  RhemAliceFood.Application.Services.Access, RhemAliceFood.Infrastructure.Context.Database;

type
  TAccessRepository = class(TInterfacedObject, IAccessRepository)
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
    // Fase 9.9: exclusão definitiva protegida (histórico e último administrador).
    function UserHasHistory(const AUserId: string): Boolean;
    function IsLastAdministrator(const AUserId: string): Boolean;
    procedure DeleteUserAccount(const AUserId: string);
    function ListPermissions: TArray<TPermissionView>;
    function ListRoles(const ACompanyId: string): TArray<TRoleView>;
    function FindRole(const AId: string; out ARole: TRoleView): Boolean;
    procedure InsertRole(const ARole: TRoleView);
    function UpdateRole(const ARole: TRoleView; const AExpectedVersion: Integer): Boolean;
    procedure ReplaceRolePermissions(const ARoleId: string; const APermissions: TArray<string>);
    function ListBindings(const AUserId: string): TArray<TBindingView>;
    function FindBinding(const AId: string; out ABinding: TBindingView): Boolean;
    procedure InsertBinding(const ABinding: TBindingView);
    procedure DeleteBinding(const AId: string);
    function InitialRoleId: string;
    function CountInitialRoleBindings: Integer;
    function EstablishmentCompany(const AEstablishmentId: string; out ACompanyId: string): Boolean;
    function CompanyExists(const ACompanyId: string): Boolean;
    function Contexts(const AUserId: string): TUserContexts;
    procedure Audit(const AAction, AResourceId: string; const AContext: TAccessContext);
  end;


implementation

uses
  RhemAliceFood.Application.Core.Errors,
  System.SysUtils, System.Variants, FireDAC.Stan.Param, FireDAC.Stan.Error,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Infrastructure.Repositories.Identity,
  RhemAliceFood.Infrastructure.Repositories.Records;

const
  ActiveBinding = 'role_bindings b JOIN roles r ON r.id=b.role_id AND r.active=1';

constructor TAccessRepository.Create(const AConnection: TFDConnection);
begin
  inherited Create;
  FConnection := AConnection;
end;

function TAccessRepository.Open(const ASql: string; const AParams: array of Variant): TFDQuery;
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

procedure TAccessRepository.Execute(const ASql: string; const AParams: array of Variant);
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

function TAccessRepository.ReadUser(const AQuery: TFDQuery): TUserView;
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

function TAccessRepository.ListUsers(const ASearch: string; const AActive, APage, APageSize: Integer): TUserPage;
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

function TAccessRepository.FindUser(const AId: string; out AUser: TUserView): Boolean;
var Q: TFDQuery;
begin
  Q := Open('SELECT id,login,display_name,COALESCE(email,'''') AS email,active,version,CASE WHEN pin_hash IS NULL THEN 0 ELSE 1 END AS has_pin' +
    ' FROM users WHERE id=:id', [AId]);
  try
    Result := not Q.Eof;
    if Result then AUser := ReadUser(Q);
  finally Q.Free; end;
end;

function TAccessRepository.FindUserByLogin(const ALogin: string; out AUser: TUserView): Boolean;
var Q: TFDQuery;
begin
  Q := Open('SELECT id,login,display_name,COALESCE(email,'''') AS email,active,version,CASE WHEN pin_hash IS NULL THEN 0 ELSE 1 END AS has_pin' +
    ' FROM users WHERE login=:login', [LowerCase(ALogin)]);
  try
    Result := not Q.Eof;
    if Result then AUser := ReadUser(Q);
  finally Q.Free; end;
end;

procedure TAccessRepository.InsertUser(const AUser: TUserView; const AHash: string; const ANow: Int64);
begin
  Execute('INSERT INTO users(id,login,display_name,email,password_hash,active,version,created_at,updated_at) ' +
    'VALUES (:id,:login,:name,NULLIF(:email,''''),:hash,1,1,:now,:now2)', [AUser.Id, AUser.Login, AUser.DisplayName, AUser.Email, AHash, ANow, ANow]);
end;

function TAccessRepository.UpdateUser(const AUser: TUserView; const AExpectedVersion: Integer; const ANow: Int64): Boolean;
begin
  if not FConnection.InTransaction then raise EInvalidOpException.Create('access_requires_transaction');
  Result := FConnection.ExecSQL('UPDATE users SET display_name=:name,active=:active,version=version+1,updated_at=:now ' +
    'WHERE id=:id AND version=:expected', [AUser.DisplayName, Ord(AUser.Active), ANow, AUser.Id, AExpectedVersion]) = 1;
end;

procedure TAccessRepository.ReplacePassword(const AUserId, AHash: string; const ANow: Int64);
begin
  Execute('UPDATE users SET password_hash=:hash,version=version+1,updated_at=:now WHERE id=:id', [AHash, ANow, AUserId]);
end;

procedure TAccessRepository.ReplacePin(const AUserId, AHmac, AHash: string; const ANow: Int64);
begin
  // pin_hmac é único na instalação: duplicado vira ERecordDuplicate e a API responde 422.
  Execute('UPDATE users SET pin_hmac=NULLIF(:hmac,''''),pin_hmac_created_at=:at,pin_lookup=NULL,pin_hash=:hash,' +
    'pin_created_at=:at,version=version+1,updated_at=:now WHERE id=:id',
    [AHmac, IntToStr(ANow), AHash, ANow, AUserId]);
end;

procedure TAccessRepository.ClearPin(const AUserId: string; const ANow: Int64);
begin
  Execute('UPDATE users SET pin_hmac=NULL,pin_hmac_created_at=NULL,pin_lookup=NULL,pin_hash=NULL,' +
    'pin_created_at=NULL,version=version+1,updated_at=:now WHERE id=:id', [ANow, AUserId]);
end;

procedure TAccessRepository.RevokeSessions(const AUserId: string; const ANow: Int64);
begin
  Execute('UPDATE sessions SET revoked_at=:now WHERE user_id=:user AND revoked_at IS NULL', [ANow, AUserId]);
end;

function TAccessRepository.UserHasHistory(const AUserId: string): Boolean;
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

function TAccessRepository.IsLastAdministrator(const AUserId: string): Boolean;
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

procedure TAccessRepository.DeleteUserAccount(const AUserId: string);
begin
  Execute('DELETE FROM sessions WHERE user_id=:u', [AUserId]);
  Execute('DELETE FROM role_bindings WHERE user_id=:u', [AUserId]);
  Execute('DELETE FROM users WHERE id=:u', [AUserId]);
end;

function TAccessRepository.ListPermissions: TArray<TPermissionView>;
var Q: TFDQuery; Count: Integer;
begin
  Q := Open('SELECT code,scope_kind FROM permissions ORDER BY code', []);
  try
    Count := 0; Result := nil;
    while not Q.Eof do
    begin
      SetLength(Result, Count + 1);
      Result[Count].Code := Q.FieldByName('code').AsString;
      Result[Count].ScopeKind := Q.FieldByName('scope_kind').AsString;
      Inc(Count); Q.Next;
    end;
  finally Q.Free; end;
end;

function ReadRoles(const AQuery: TFDQuery; const AInitialRoleId: string): TArray<TRoleView>;
var Count: Integer; Codes: string;
begin
  Count := 0; Result := nil;
  while not AQuery.Eof do
  begin
    SetLength(Result, Count + 1);
    Result[Count].Id := AQuery.FieldByName('id').AsString;
    Result[Count].Name := AQuery.FieldByName('name').AsString;
    Result[Count].ScopeKind := AQuery.FieldByName('scope_kind').AsString;
    Result[Count].CompanyId := AQuery.FieldByName('company_id').AsString;
    Result[Count].Active := AQuery.FieldByName('active').AsInteger = 1;
    Result[Count].Version := AQuery.FieldByName('version').AsInteger;
    Result[Count].Protected_ := Result[Count].Id = AInitialRoleId;
    Codes := AQuery.FieldByName('codes').AsString;
    if Codes = '' then Result[Count].Permissions := nil
    else Result[Count].Permissions := Codes.Split([',']);
    Inc(Count); AQuery.Next;
  end;
end;

const
  RoleSelect = 'SELECT r.id,r.name,r.scope_kind,coalesce(r.company_id,'''') AS company_id,r.active,r.version,' +
    'coalesce((SELECT LIST(x.code, '','') FROM (SELECT rp.permission_code AS code FROM role_permissions rp ' +
    'WHERE rp.role_id=r.id ORDER BY rp.permission_code) x),'''') AS codes FROM roles r';

function TAccessRepository.ListRoles(const ACompanyId: string): TArray<TRoleView>;
var Q: TFDQuery;
begin
  Q := Open(RoleSelect + ' WHERE (CAST(:company AS VARCHAR(400))='''' OR r.company_id=:company) ORDER BY r.scope_kind, r.name', [ACompanyId]);
  try Result := ReadRoles(Q, InitialRoleId); finally Q.Free; end;
end;

function TAccessRepository.FindRole(const AId: string; out ARole: TRoleView): Boolean;
var Q: TFDQuery; Roles: TArray<TRoleView>;
begin
  Q := Open(RoleSelect + ' WHERE r.id=:id', [AId]);
  try Roles := ReadRoles(Q, InitialRoleId); finally Q.Free; end;
  Result := Length(Roles) = 1;
  if Result then ARole := Roles[0];
end;

procedure TAccessRepository.InsertRole(const ARole: TRoleView);
begin
  Execute('INSERT INTO roles(id,name,scope_kind,company_id,active,version) VALUES (:id,:name,:scope,NULLIF(CAST(:company AS VARCHAR(400)),''''),1,1)',
    [ARole.Id, ARole.Name, ARole.ScopeKind, ARole.CompanyId]);
end;

function TAccessRepository.UpdateRole(const ARole: TRoleView; const AExpectedVersion: Integer): Boolean;
begin
  if not FConnection.InTransaction then raise EInvalidOpException.Create('access_requires_transaction');
  try
    Result := FConnection.ExecSQL('UPDATE roles SET name=:name,active=:active,version=version+1 ' +
      'WHERE id=:id AND version=:expected', [ARole.Name, Ord(ARole.Active), ARole.Id, AExpectedVersion]) = 1;
  except
    on E: EFDDBEngineException do
    begin
      if IsDuplicateKey(E) then raise ERecordDuplicate.Create('duplicate_record');
      raise;
    end;
  end;
end;

procedure TAccessRepository.ReplaceRolePermissions(const ARoleId: string; const APermissions: TArray<string>);
var Code: string;
begin
  Execute('DELETE FROM role_permissions WHERE role_id=:role', [ARoleId]);
  for Code in APermissions do
    Execute('INSERT INTO role_permissions(role_id,permission_code) VALUES (:role,:code)', [ARoleId, Code]);
end;

const
  BindingSelect = 'SELECT b.id,b.user_id,b.role_id,r.name AS role_name,b.scope_kind,' +
    'coalesce(b.company_id,'''') AS company_id,coalesce(b.establishment_id,'''') AS establishment_id ' +
    'FROM role_bindings b JOIN roles r ON r.id=b.role_id';

function ReadBindings(const AQuery: TFDQuery): TArray<TBindingView>;
var Count: Integer;
begin
  Count := 0; Result := nil;
  while not AQuery.Eof do
  begin
    SetLength(Result, Count + 1);
    Result[Count].Id := AQuery.FieldByName('id').AsString;
    Result[Count].UserId := AQuery.FieldByName('user_id').AsString;
    Result[Count].RoleId := AQuery.FieldByName('role_id').AsString;
    Result[Count].RoleName := AQuery.FieldByName('role_name').AsString;
    Result[Count].ScopeKind := AQuery.FieldByName('scope_kind').AsString;
    Result[Count].CompanyId := AQuery.FieldByName('company_id').AsString;
    Result[Count].EstablishmentId := AQuery.FieldByName('establishment_id').AsString;
    Inc(Count); AQuery.Next;
  end;
end;

function TAccessRepository.ListBindings(const AUserId: string): TArray<TBindingView>;
var Q: TFDQuery;
begin
  Q := Open(BindingSelect + ' WHERE b.user_id=:user ORDER BY b.scope_kind, r.name', [AUserId]);
  try Result := ReadBindings(Q); finally Q.Free; end;
end;

function TAccessRepository.FindBinding(const AId: string; out ABinding: TBindingView): Boolean;
var Q: TFDQuery; Items: TArray<TBindingView>;
begin
  Q := Open(BindingSelect + ' WHERE b.id=:id', [AId]);
  try Items := ReadBindings(Q); finally Q.Free; end;
  Result := Length(Items) = 1;
  if Result then ABinding := Items[0];
end;

procedure TAccessRepository.InsertBinding(const ABinding: TBindingView);
begin
  Execute('INSERT INTO role_bindings(id,user_id,role_id,scope_kind,company_id,establishment_id) ' +
    'VALUES (:id,:user,:role,:scope,NULLIF(CAST(:company AS VARCHAR(400)),''''),NULLIF(CAST(:establishment AS VARCHAR(400)),''''))',
    [ABinding.Id, ABinding.UserId, ABinding.RoleId, ABinding.ScopeKind, ABinding.CompanyId, ABinding.EstablishmentId]);
end;

procedure TAccessRepository.DeleteBinding(const AId: string);
begin
  Execute('DELETE FROM role_bindings WHERE id=:id', [AId]);
end;

function TAccessRepository.InitialRoleId: string;
var Q: TFDQuery;
begin
  Q := Open('SELECT installation_role_id FROM bootstrap_state WHERE id=1', []);
  try
    if Q.Eof then Result := '' else Result := Q.Fields[0].AsString;
  finally Q.Free; end;
end;

function TAccessRepository.CountInitialRoleBindings: Integer;
var Q: TFDQuery;
begin
  Q := Open('SELECT count(*) FROM role_bindings b JOIN bootstrap_state s ON s.installation_role_id=b.role_id ' +
    'JOIN users u ON u.id=b.user_id AND u.active=1', []);
  try Result := Q.Fields[0].AsInteger; finally Q.Free; end;
end;

function TAccessRepository.EstablishmentCompany(const AEstablishmentId: string; out ACompanyId: string): Boolean;
var Q: TFDQuery;
begin
  Q := Open('SELECT company_id FROM establishments WHERE id=:id', [AEstablishmentId]);
  try
    Result := not Q.Eof;
    if Result then ACompanyId := Q.Fields[0].AsString;
  finally Q.Free; end;
end;

function TAccessRepository.CompanyExists(const ACompanyId: string): Boolean;
var Q: TFDQuery;
begin
  Q := Open('SELECT 1 FROM companies WHERE id=:id', [ACompanyId]);
  try Result := not Q.Eof; finally Q.Free; end;
end;

function TAccessRepository.Contexts(const AUserId: string): TUserContexts;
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

procedure TAccessRepository.Audit(const AAction, AResourceId: string; const AContext: TAccessContext);
begin
  FConnection.ExecSQL('INSERT INTO audit_events(actor_id,action,outcome,request_id,origin,occurred_at,resource_id) ' +
    'VALUES (:actor,:action,''success'',:request,:origin,:now,:resource)',
    [AContext.Identity.UserId, AAction, AContext.RequestId, AContext.Origin, AContext.At, AResourceId]);
end;

end.
