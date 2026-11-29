unit RhemAliceFood.Infrastructure.Identity;

interface

uses
  FireDAC.Comp.Client, RhemAliceFood.Application.Security, RhemAliceFood.Infrastructure.Database;

type
  TSystemClock = class(TInterfacedObject, IClock)
  public
    function UnixSeconds: Int64;
  end;

  TIdentityRepository = class(TInterfacedObject, IIdentityRepository)
  private
    FConnection: TFDConnection; // Borrowed from the request's unit of work.
    function ReadUser(const ASql, AValue: string; out AUser: TSecurityUser): Boolean;
  public
    constructor Create(const AConnection: TFDConnection);
    procedure AcquireWriteLock;
    function BootstrapExists: Boolean;
    function UserCount: Integer;
    procedure InsertUser(const AUser: TSecurityUser; const ANow: Int64);
    function FindUserByLogin(const ALogin: string; out AUser: TSecurityUser): Boolean;
    function FindUserById(const AId: string; out AUser: TSecurityUser): Boolean;
    procedure InitializeBootstrap(const AUserId: string; const ANow: Int64);
    function InitialAdministratorId: string;
    procedure ReplacePassword(const AUserId, AHash: string; const ANow: Int64);
    function ReadAttempt(const AKey, AOrigin: string): TLoginAttempt;
    procedure SaveAttempt(const AKey, AOrigin: string; const AAttempt: TLoginAttempt);
    procedure ClearAttempt(const AKey, AOrigin: string);
    procedure InsertSession(const ASession: TStoredSession);
    function FindSession(const AHash: string; out ASession: TStoredSession): Boolean;
    procedure TouchSession(const AHash: string; const ANow: Int64);
    procedure RevokeSession(const AHash: string; const ANow: Int64);
    procedure RevokeUserSessions(const AUserId: string; const ANow: Int64);
    procedure Audit(const AAction, AOutcome, AActorId, ARequestId, AOrigin: string;
      const ANow: Int64; const AResourceId: string = '');
  end;

  TIdentityServiceFactory = class(TInterfacedObject, ISecurityServiceFactory)
  private
    FConfig: TDatabaseConfig;
    FHasher: IPasswordHasher;
    FTokens: ITokenGenerator;
    FClock: IClock;
    FPolicy: TSessionPolicy;
    FDummyHash: string;
  public
    constructor Create(const AConfig: TDatabaseConfig; const ALibraryPath: string);
    function CreateService: TSecurityService;
    function PasswordHasher: IPasswordHasher;
  end;

implementation

uses
  System.SysUtils, System.DateUtils, Data.DB,
  RhemAliceFood.Application.Persistence, RhemAliceFood.Infrastructure.Sodium;

const InitialRoleId = '00000000-0000-4000-8000-000000000001';

function TSystemClock.UnixSeconds: Int64;
begin
  Result := DateTimeToUnix(TTimeZone.Local.ToUniversalTime(Now), True);
end;

constructor TIdentityRepository.Create(const AConnection: TFDConnection);
begin inherited Create; FConnection := AConnection; end;

procedure TIdentityRepository.AcquireWriteLock;
begin
  if not FConnection.InTransaction then raise EInvalidOpException.Create('identity_requires_transaction');
  FConnection.ExecSQL('UPDATE identity_lock SET value=value WHERE id=1');
end;

function TIdentityRepository.BootstrapExists: Boolean;
begin Result := Integer(FConnection.ExecSQLScalar('SELECT count(*) FROM bootstrap_state')) <> 0; end;

function TIdentityRepository.UserCount: Integer;
begin Result := FConnection.ExecSQLScalar('SELECT count(*) FROM users'); end;

procedure TIdentityRepository.InsertUser(const AUser: TSecurityUser; const ANow: Int64);
begin
  FConnection.ExecSQL('INSERT INTO users(id,login,display_name,password_hash,active,version,created_at,updated_at) ' +
    'VALUES (:id,:login,:name,:hash,:active,:version,:created,:updated)',
    [AUser.Id, AUser.Login, AUser.DisplayName, AUser.PasswordHash, Ord(AUser.Active), AUser.Version, ANow, ANow]);
end;

function TIdentityRepository.ReadUser(const ASql, AValue: string; out AUser: TSecurityUser): Boolean;
var Query: TFDQuery;
begin
  AUser := Default(TSecurityUser);
  Query := TFDQuery.Create(nil);
  try
    Query.Connection := FConnection; Query.SQL.Text := ASql;
    Query.Open(ASql, [AValue]);
    Result := not Query.Eof;
    if Result then
    begin
      AUser.Id := Query.FieldByName('id').AsString;
      AUser.Login := Query.FieldByName('login').AsString;
      AUser.DisplayName := Query.FieldByName('display_name').AsString;
      AUser.PasswordHash := Query.FieldByName('password_hash').AsString;
      AUser.Active := Query.FieldByName('active').AsInteger = 1;
      AUser.Version := Query.FieldByName('version').AsInteger;
    end;
  finally Query.Free; end;
end;

function TIdentityRepository.FindUserByLogin(const ALogin: string; out AUser: TSecurityUser): Boolean;
begin Result := ReadUser('SELECT * FROM users WHERE login=:value', ALogin, AUser); end;

function TIdentityRepository.FindUserById(const AId: string; out AUser: TSecurityUser): Boolean;
begin Result := ReadUser('SELECT * FROM users WHERE id=:value', AId, AUser); end;

procedure TIdentityRepository.InitializeBootstrap(const AUserId: string; const ANow: Int64);
var BindingId: string;
begin
  FConnection.ExecSQL('INSERT INTO roles(id,name,scope_kind) VALUES (:id,:name,:scope)',
    [InitialRoleId, 'Installation administrator', 'installation']);
  BindingId := LowerCase(Copy(GUIDToString(TGUID.NewGuid), 2, 36));
  FConnection.ExecSQL('INSERT INTO role_bindings(id,user_id,role_id,scope_kind) VALUES (:id,:user,:role,:scope)',
    [BindingId, AUserId, InitialRoleId, 'installation']);
  FConnection.ExecSQL('INSERT INTO bootstrap_state(id,initial_administrator_id,installation_role_id,initialized_at) ' +
    'VALUES (1,:user,:role,:now)', [AUserId, InitialRoleId, ANow]);
  FConnection.ExecSQL('INSERT INTO role_permissions(role_id,permission_code) ' +
    'SELECT :role,code FROM permissions', [InitialRoleId]); // administrador da instalação: todas as permissões
end;

function TIdentityRepository.InitialAdministratorId: string;
begin Result := FConnection.ExecSQLScalar('SELECT initial_administrator_id FROM bootstrap_state WHERE id=1'); end;

procedure TIdentityRepository.ReplacePassword(const AUserId, AHash: string; const ANow: Int64);
begin
  FConnection.ExecSQL('UPDATE users SET password_hash=:hash,active=1,version=version+1,updated_at=:now WHERE id=:id',
    [AHash, ANow, AUserId]);
end;

function TIdentityRepository.ReadAttempt(const AKey, AOrigin: string): TLoginAttempt;
var Query: TFDQuery;
begin
  Result := Default(TLoginAttempt);
  Query := TFDQuery.Create(nil);
  try
    Query.Connection := FConnection;
    Query.Open('SELECT * FROM login_attempts WHERE identity_key=:key AND origin=:origin', [AKey, AOrigin]);
    if not Query.Eof then
    begin
      Result.WindowStart := Query.FieldByName('window_start').AsLargeInt;
      Result.Failures := Query.FieldByName('failures').AsInteger;
      Result.BlockedUntil := Query.FieldByName('blocked_until').AsLargeInt;
    end;
  finally Query.Free; end;
end;

procedure TIdentityRepository.SaveAttempt(const AKey, AOrigin: string; const AAttempt: TLoginAttempt);
begin
  FConnection.ExecSQL('INSERT INTO login_attempts(identity_key,origin,window_start,failures,blocked_until) ' +
    'VALUES (:key,:origin,:start,:failures,:blocked) ON CONFLICT(identity_key,origin) DO UPDATE SET ' +
    'window_start=excluded.window_start, failures=excluded.failures, blocked_until=excluded.blocked_until',
    [AKey, AOrigin, AAttempt.WindowStart, AAttempt.Failures, AAttempt.BlockedUntil]);
end;

procedure TIdentityRepository.ClearAttempt(const AKey, AOrigin: string);
begin FConnection.ExecSQL('DELETE FROM login_attempts WHERE identity_key=:key AND origin=:origin', [AKey, AOrigin]); end;

procedure TIdentityRepository.InsertSession(const ASession: TStoredSession);
begin
  FConnection.ExecSQL('INSERT INTO sessions(token_hash,user_id,issued_at,expires_at,last_used_at) ' +
    'VALUES (:hash,:user,:issued,:expires,:used)',
    [ASession.TokenHash, ASession.UserId, ASession.IssuedAt, ASession.ExpiresAt, ASession.LastUsedAt]);
end;

function TIdentityRepository.FindSession(const AHash: string; out ASession: TStoredSession): Boolean;
var Query: TFDQuery;
begin
  ASession := Default(TStoredSession);
  Query := TFDQuery.Create(nil);
  try
    Query.Connection := FConnection;
    Query.Open('SELECT * FROM sessions WHERE token_hash=:hash', [AHash]);
    Result := not Query.Eof;
    if Result then
    begin
      ASession.TokenHash := Query.FieldByName('token_hash').AsString;
      ASession.UserId := Query.FieldByName('user_id').AsString;
      ASession.IssuedAt := Query.FieldByName('issued_at').AsLargeInt;
      ASession.ExpiresAt := Query.FieldByName('expires_at').AsLargeInt;
      ASession.LastUsedAt := Query.FieldByName('last_used_at').AsLargeInt;
      ASession.RevokedAt := Query.FieldByName('revoked_at').AsLargeInt;
    end;
  finally Query.Free; end;
end;

procedure TIdentityRepository.TouchSession(const AHash: string; const ANow: Int64);
begin FConnection.ExecSQL('UPDATE sessions SET last_used_at=:now WHERE token_hash=:hash', [ANow, AHash]); end;

procedure TIdentityRepository.RevokeSession(const AHash: string; const ANow: Int64);
begin FConnection.ExecSQL('UPDATE sessions SET revoked_at=:now WHERE token_hash=:hash AND revoked_at IS NULL', [ANow, AHash]); end;

procedure TIdentityRepository.RevokeUserSessions(const AUserId: string; const ANow: Int64);
begin FConnection.ExecSQL('UPDATE sessions SET revoked_at=:now WHERE user_id=:user AND revoked_at IS NULL', [ANow, AUserId]); end;

procedure TIdentityRepository.Audit(const AAction, AOutcome, AActorId, ARequestId, AOrigin: string;
  const ANow: Int64; const AResourceId: string);
begin
  FConnection.ExecSQL('INSERT INTO audit_events(actor_id,action,outcome,request_id,origin,occurred_at,resource_id) ' +
    'VALUES (NULLIF(:actor,''''),:action,:outcome,:request,:origin,:now,NULLIF(:resource,''''))',
    [AActorId, AAction, AOutcome, ARequestId, AOrigin, ANow, AResourceId]);
end;

constructor TIdentityServiceFactory.Create(const AConfig: TDatabaseConfig; const ALibraryPath: string);
var Crypto: TSodiumCrypto;
begin
  inherited Create;
  FConfig := AConfig;
  FPolicy := TSessionPolicy.FromEnvironment;
  Crypto := TSodiumCrypto.Create(ALibraryPath);
  FHasher := Crypto; FTokens := Crypto;
  FClock := TSystemClock.Create;
  FDummyHash := FHasher.HashPassword(FTokens.NewToken);
end;

function TIdentityServiceFactory.CreateService: TSecurityService;
var Database: TSqliteUnitOfWork; Work: IUnitOfWork; Repository: IIdentityRepository;
begin
  Database := TSqliteUnitOfWork.Create(FConfig);
  Work := Database;
  Repository := TIdentityRepository.Create(Database.Connection);
  Result := TSecurityService.Create(Work, Repository, FHasher, FTokens, FClock, FPolicy, FDummyHash);
end;

function TIdentityServiceFactory.PasswordHasher: IPasswordHasher;
begin
  Result := FHasher;
end;

end.
