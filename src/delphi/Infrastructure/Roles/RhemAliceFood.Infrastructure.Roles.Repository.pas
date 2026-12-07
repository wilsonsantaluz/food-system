unit RhemAliceFood.Infrastructure.Roles.Repository;

// Persistência FireDAC/Firebird. SQL parametrizado; hash de senha nunca vai para auditoria.

interface

uses
  RhemAliceFood.Application.Core.Access,
  FireDAC.Comp.Client,
  RhemAliceFood.Application.Roles.Types,
  RhemAliceFood.Application.Roles.Ports;

type
  TRoleRepository = class(TInterfacedObject, IRoleRepository)
  private
    FConnection: TFDConnection;
    function Open(const ASql: string; const AParams: array of Variant): TFDQuery;
    procedure Execute(const ASql: string; const AParams: array of Variant);
  public
    constructor Create(const AConnection: TFDConnection);
    function UserExists(const AUserId: string): Boolean;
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
    procedure Audit(const AAction, AResourceId: string; const AContext: TAccessContext);
  end;

implementation

uses
  System.SysUtils, System.Variants, FireDAC.Stan.Param, FireDAC.Stan.Error,
  RhemAliceFood.Application.Core.Errors,
  RhemAliceFood.Application.Identity.Types,
  RhemAliceFood.Infrastructure.Context.Database,
  RhemAliceFood.Infrastructure.Repositories.Records;

function TRoleRepository.UserExists(const AUserId: string): Boolean;
var
  Q: TFDQuery;
begin
  Q := Open('SELECT 1 FROM users WHERE id=:id', [AUserId]);
  try
    Result := not Q.Eof;
  finally
    Q.Free;
  end;
end;

constructor TRoleRepository.Create(const AConnection: TFDConnection);
begin
  inherited Create;
  FConnection := AConnection;
end;

function TRoleRepository.Open(const ASql: string; const AParams: array of Variant): TFDQuery;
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

procedure TRoleRepository.Execute(const ASql: string; const AParams: array of Variant);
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

function TRoleRepository.ListPermissions: TArray<TPermissionView>;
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

function TRoleRepository.ListRoles(const ACompanyId: string): TArray<TRoleView>;
var Q: TFDQuery;
begin
  Q := Open(RoleSelect + ' WHERE (CAST(:company AS VARCHAR(400))='''' OR r.company_id=:company) ORDER BY r.scope_kind, r.name', [ACompanyId]);
  try Result := ReadRoles(Q, InitialRoleId); finally Q.Free; end;
end;

function TRoleRepository.FindRole(const AId: string; out ARole: TRoleView): Boolean;
var Q: TFDQuery; Roles: TArray<TRoleView>;
begin
  Q := Open(RoleSelect + ' WHERE r.id=:id', [AId]);
  try Roles := ReadRoles(Q, InitialRoleId); finally Q.Free; end;
  Result := Length(Roles) = 1;
  if Result then ARole := Roles[0];
end;

procedure TRoleRepository.InsertRole(const ARole: TRoleView);
begin
  Execute('INSERT INTO roles(id,name,scope_kind,company_id,active,version) VALUES (:id,:name,:scope,NULLIF(CAST(:company AS VARCHAR(400)),''''),1,1)',
    [ARole.Id, ARole.Name, ARole.ScopeKind, ARole.CompanyId]);
end;

function TRoleRepository.UpdateRole(const ARole: TRoleView; const AExpectedVersion: Integer): Boolean;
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

procedure TRoleRepository.ReplaceRolePermissions(const ARoleId: string; const APermissions: TArray<string>);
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

function TRoleRepository.ListBindings(const AUserId: string): TArray<TBindingView>;
var Q: TFDQuery;
begin
  Q := Open(BindingSelect + ' WHERE b.user_id=:user ORDER BY b.scope_kind, r.name', [AUserId]);
  try Result := ReadBindings(Q); finally Q.Free; end;
end;

function TRoleRepository.FindBinding(const AId: string; out ABinding: TBindingView): Boolean;
var Q: TFDQuery; Items: TArray<TBindingView>;
begin
  Q := Open(BindingSelect + ' WHERE b.id=:id', [AId]);
  try Items := ReadBindings(Q); finally Q.Free; end;
  Result := Length(Items) = 1;
  if Result then ABinding := Items[0];
end;

procedure TRoleRepository.InsertBinding(const ABinding: TBindingView);
begin
  Execute('INSERT INTO role_bindings(id,user_id,role_id,scope_kind,company_id,establishment_id) ' +
    'VALUES (:id,:user,:role,:scope,NULLIF(CAST(:company AS VARCHAR(400)),''''),NULLIF(CAST(:establishment AS VARCHAR(400)),''''))',
    [ABinding.Id, ABinding.UserId, ABinding.RoleId, ABinding.ScopeKind, ABinding.CompanyId, ABinding.EstablishmentId]);
end;

procedure TRoleRepository.DeleteBinding(const AId: string);
begin
  Execute('DELETE FROM role_bindings WHERE id=:id', [AId]);
end;

function TRoleRepository.InitialRoleId: string;
var Q: TFDQuery;
begin
  Q := Open('SELECT installation_role_id FROM bootstrap_state WHERE id=1', []);
  try
    if Q.Eof then Result := '' else Result := Q.Fields[0].AsString;
  finally Q.Free; end;
end;

function TRoleRepository.CountInitialRoleBindings: Integer;
var Q: TFDQuery;
begin
  Q := Open('SELECT count(*) FROM role_bindings b JOIN bootstrap_state s ON s.installation_role_id=b.role_id ' +
    'JOIN users u ON u.id=b.user_id AND u.active=1', []);
  try Result := Q.Fields[0].AsInteger; finally Q.Free; end;
end;

function TRoleRepository.EstablishmentCompany(const AEstablishmentId: string; out ACompanyId: string): Boolean;
var Q: TFDQuery;
begin
  Q := Open('SELECT company_id FROM establishments WHERE id=:id', [AEstablishmentId]);
  try
    Result := not Q.Eof;
    if Result then ACompanyId := Q.Fields[0].AsString;
  finally Q.Free; end;
end;

function TRoleRepository.CompanyExists(const ACompanyId: string): Boolean;
var Q: TFDQuery;
begin
  Q := Open('SELECT 1 FROM companies WHERE id=:id', [ACompanyId]);
  try Result := not Q.Eof; finally Q.Free; end;
end;

procedure TRoleRepository.Audit(const AAction, AResourceId: string; const AContext: TAccessContext);
begin
  FConnection.ExecSQL('INSERT INTO audit_events(actor_id,action,outcome,request_id,origin,occurred_at,resource_id) ' +
    'VALUES (:actor,:action,''success'',:request,:origin,:now,:resource)',
    [AContext.Identity.UserId, AAction, AContext.RequestId, AContext.Origin, AContext.At, AResourceId]);
end;

end.
