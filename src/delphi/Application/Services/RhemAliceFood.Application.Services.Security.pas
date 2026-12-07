unit RhemAliceFood.Application.Services.Security;

interface

uses
  RhemAliceFood.Application.Core.Access,
  System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork;

type
  ESecurityValidation = class(Exception);

const
  // Intervalo mínimo entre gravações de sessions.last_used_at (precisão da inatividade).
  SessionTouchSeconds = 60;

type
  ESignInDenied = class(Exception);
  EBootstrapUnavailable = class(Exception);
  ESecurityBusy = class(Exception);
  ESignInThrottled = class(Exception)
  private FRetryAfter: Integer;
  public
    constructor Create(const ARetryAfter: Integer);
    property RetryAfter: Integer read FRetryAfter;
  end;

  IPasswordHasher = interface
    ['{0958A467-A799-4947-B144-21932A0417C4}']
    function HashPassword(const APassword: string): string;
    function VerifyPassword(const AHash, APassword: string): Boolean;
  end;

  ITokenGenerator = interface
    ['{C8DC1B04-8960-46B3-9537-7D3870C7E9D6}']
    function NewToken: string;
  end;

  // Fase 9.9: busca do PIN por HMAC-SHA256 com segredo local protegido (não derivável do hash
  // Argon2id nem do antigo SHA-256). Disponível = o segredo local pôde ser carregado.
  IPinLookupKey = interface
    ['{5A7C1E63-4B90-4D2A-8F61-3C0D9E5B7A24}']
    function Hmac(const APin: string): string;
    function Available: Boolean;
  end;

  IClock = interface
    ['{014E890B-4D34-415D-891C-C75F714B3871}']
    function UnixSeconds: Int64;
  end;

  TSessionPolicy = record
    AbsoluteSeconds, IdleSeconds: Integer;
    class function FromEnvironment: TSessionPolicy; static;
  end;

  TSecurityUser = record
    Id, Login, DisplayName, PasswordHash: string;
    Active: Boolean;
    Version: Integer;
  end;

  TStoredSession = record
    TokenHash, UserId: string;
    IssuedAt, ExpiresAt, LastUsedAt, RevokedAt: Int64;
  end;

  TLoginAttempt = record
    WindowStart, BlockedUntil: Int64;
    Failures: Integer;
  end;

  TIssuedSession = record
    Token, UserId, DisplayName: string;
    ExpiresAt: Int64;
    IdleSeconds: Integer;
  end;

  IIdentityRepository = interface
    ['{19099922-6ED6-4630-A702-CCBD77CE8A78}']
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

  TSecurityService = class
  private
    FUnitOfWork: IUnitOfWork;
    FRepository: IIdentityRepository;
    FHasher: IPasswordHasher;
    FTokens: ITokenGenerator;
    FClock: IClock;
    FPolicy: TSessionPolicy;
    FDummyHash: string;
  public
    class function NormalizeLogin(const AText: string): string; static;
    class procedure ValidatePassword(const APassword: string); static;
    constructor Create(const AUnitOfWork: IUnitOfWork; const ARepository: IIdentityRepository;
      const AHasher: IPasswordHasher; const ATokens: ITokenGenerator;
      const AClock: IClock; const APolicy: TSessionPolicy; const ADummyHash: string);
    function Bootstrap(const ALogin, ADisplayName, APassword, ARequestId: string): string;
    // True enquanto o sistema não tem usuário nem administrador inicial (primeira execução).
    function BootstrapAvailable: Boolean;
    procedure RecoverInitialAdministrator(const ALogin, APassword, ARequestId: string);
    function SignIn(const ALogin, APassword, AOrigin, ARequestId: string): TIssuedSession;
    function Authenticate(const AToken, AOrigin, ARequestId: string): TSessionIdentity;
    procedure SignOut(const AToken, AOrigin, ARequestId: string);
  end;

  // Autenticação para os casos de uso; passa a ser dono do serviço recebido.
  TSessionAuthenticator = class(TInterfacedObject, ISessionAuthenticator)
  private
    FService: TSecurityService;
  public
    constructor Create(const AService: TSecurityService);
    destructor Destroy; override;
    function Authenticate(const AToken, AOrigin, ARequestId: string): TSessionIdentity;
  end;

  ISecurityServiceFactory = interface
    ['{DC382491-9050-4317-9D46-07048E013F26}']
    // Caller owns the returned request-scoped service.
    function CreateService: TSecurityService;
    function PasswordHasher: IPasswordHasher;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors,
  System.Hash;

constructor ESignInThrottled.Create(const ARetryAfter: Integer);
begin
  inherited Create('login_temporarily_limited');
  FRetryAfter := ARetryAfter;
end;

class function TSessionPolicy.FromEnvironment: TSessionPolicy;
var Text: string;
begin
  Result.AbsoluteSeconds := 28800;
  Result.IdleSeconds := 1800;
  Text := GetEnvironmentVariable('RHEMALICE_FOOD_SESSION_ABSOLUTE_SECONDS');
  if (Text <> '') and not TryStrToInt(Text, Result.AbsoluteSeconds) then
    raise ESecurityValidation.Create('invalid_session_absolute_seconds');
  Text := GetEnvironmentVariable('RHEMALICE_FOOD_SESSION_IDLE_SECONDS');
  if (Text <> '') and not TryStrToInt(Text, Result.IdleSeconds) then
    raise ESecurityValidation.Create('invalid_session_idle_seconds');
  if (Result.AbsoluteSeconds < 60) or (Result.AbsoluteSeconds > 28800) or
    (Result.IdleSeconds < 60) or (Result.IdleSeconds > 1800) or
    (Result.IdleSeconds > Result.AbsoluteSeconds) then
    raise ESecurityValidation.Create('session_policy_out_of_approved_bounds');
end;

constructor TSecurityService.Create(const AUnitOfWork: IUnitOfWork;
  const ARepository: IIdentityRepository; const AHasher: IPasswordHasher;
  const ATokens: ITokenGenerator; const AClock: IClock;
  const APolicy: TSessionPolicy; const ADummyHash: string);
begin
  inherited Create;
  FUnitOfWork := AUnitOfWork; FRepository := ARepository; FHasher := AHasher;
  FTokens := ATokens; FClock := AClock; FPolicy := APolicy; FDummyHash := ADummyHash;
end;

class function TSecurityService.NormalizeLogin(const AText: string): string;
var I: Integer;
begin
  Result := Trim(AText);
  if (Length(Result) < 3) or (Length(Result) > 80) then
    raise ESecurityValidation.Create('login_must_have_3_to_80_ascii_characters');
  for I := 1 to Length(Result) do
  begin
    if CharInSet(Result[I], ['A'..'Z']) then Result[I] := Char(Ord(Result[I]) + 32);
    if not CharInSet(Result[I], ['a'..'z', '0'..'9', '.', '_', '-']) then
      raise ESecurityValidation.Create('invalid_login_character');
  end;
end;

class procedure TSecurityService.ValidatePassword(const APassword: string);
begin
  if (Length(APassword) < 6) or (TEncoding.UTF8.GetByteCount(APassword) > 1024) then
    raise ESecurityValidation.Create('password_must_have_6_characters_and_at_most_1024_utf8_bytes');
end;

function TSecurityService.BootstrapAvailable: Boolean;
begin
  Result := not FRepository.BootstrapExists and (FRepository.UserCount = 0);
end;

function TSecurityService.Bootstrap(const ALogin, ADisplayName, APassword, ARequestId: string): string;
var User: TSecurityUser; Now: Int64; Denied: Boolean;
begin
  User.Login := NormalizeLogin(ALogin);
  User.DisplayName := Trim(ADisplayName);
  if (User.DisplayName = '') or (Length(User.DisplayName) > 160) then
    raise ESecurityValidation.Create('invalid_display_name');
  ValidatePassword(APassword);
  User.Id := LowerCase(Copy(GUIDToString(TGUID.NewGuid), 2, 36));
  User.PasswordHash := FHasher.HashPassword(APassword);
  User.Active := True; User.Version := 1; Now := FClock.UnixSeconds;
  FUnitOfWork.BeginTransaction;
  try
    FRepository.AcquireWriteLock;
    Denied := FRepository.BootstrapExists or (FRepository.UserCount <> 0);
    if Denied then
      FRepository.Audit('security.bootstrap', 'denied', '', ARequestId, 'local-console', Now)
    else
    begin
      FRepository.InsertUser(User, Now);
      FRepository.InitializeBootstrap(User.Id, Now);
      FRepository.Audit('security.bootstrap', 'success', '', ARequestId, 'local-console', Now, User.Id);
    end;
    FUnitOfWork.Commit;
  except
    if FUnitOfWork.IsActive then FUnitOfWork.Rollback;
    raise;
  end;
  if Denied then raise EBootstrapUnavailable.Create('bootstrap_already_consumed');
  Result := User.Id;
end;

procedure TSecurityService.RecoverInitialAdministrator(const ALogin, APassword, ARequestId: string);
var User: TSecurityUser; Hash: string; Now: Int64; Denied: Boolean;
begin
  ValidatePassword(APassword);
  Hash := FHasher.HashPassword(APassword); Now := FClock.UnixSeconds;
  FUnitOfWork.BeginTransaction;
  try
    FRepository.AcquireWriteLock;
    Denied := not FRepository.BootstrapExists or
      not FRepository.FindUserByLogin(NormalizeLogin(ALogin), User) or
      (User.Id <> FRepository.InitialAdministratorId);
    if Denied then
      FRepository.Audit('security.local_recovery', 'denied', '', ARequestId, 'local-console', Now)
    else
    begin
      FRepository.ReplacePassword(User.Id, Hash, Now);
      FRepository.RevokeUserSessions(User.Id, Now);
      FRepository.ClearAttempt(LowerCase(THashSHA2.GetHashString(User.Login)), '127.0.0.1');
      FRepository.Audit('security.local_recovery', 'success', '', ARequestId, 'local-console', Now, User.Id);
    end;
    FUnitOfWork.Commit;
  except
    if FUnitOfWork.IsActive then FUnitOfWork.Rollback;
    raise;
  end;
  if Denied then raise EBootstrapUnavailable.Create('initial_administrator_not_found');
end;

function TSecurityService.SignIn(const ALogin, APassword, AOrigin, ARequestId: string): TIssuedSession;
var
  Login, Key, Hash: string;
  Attempt: TLoginAttempt;
  User: TSecurityUser;
  Session: TStoredSession;
  Now: Int64;
  Valid, Found, Limited: Boolean;
  Retry: Integer;
begin
  Login := NormalizeLogin(ALogin);
  if TEncoding.UTF8.GetByteCount(APassword) > 1024 then raise ESecurityValidation.Create('password_too_long');
  Key := LowerCase(THashSHA2.GetHashString(Login));
  Valid := False; Limited := False; Retry := 0;
  FUnitOfWork.BeginTransaction;
  try
    FRepository.AcquireWriteLock;
    // Clock read only after the writer lock: a concurrent request may have used the
    // session (or attempt window) while this one waited for the lock.
    Now := FClock.UnixSeconds;
    Attempt := FRepository.ReadAttempt(Key, AOrigin);
    if Attempt.BlockedUntil > Now then
    begin
      Limited := True; Retry := Attempt.BlockedUntil - Now;
      FRepository.Audit('security.login', 'limited', '', ARequestId, AOrigin, Now);
    end
    else
    begin
      if (Attempt.WindowStart = 0) or (Now - Attempt.WindowStart >= 900) then
      begin Attempt.WindowStart := Now; Attempt.Failures := 0; Attempt.BlockedUntil := 0; end;
      Found := FRepository.FindUserByLogin(Login, User);
      Hash := FDummyHash;
      if Found then Hash := User.PasswordHash;
      Valid := FHasher.VerifyPassword(Hash, APassword);
      Valid := Valid and Found and User.Active;
      if Valid then
      begin
        FRepository.ClearAttempt(Key, AOrigin);
        Result.Token := FTokens.NewToken;
        Result.UserId := User.Id; Result.DisplayName := User.DisplayName;
        Result.ExpiresAt := Now + FPolicy.AbsoluteSeconds; Result.IdleSeconds := FPolicy.IdleSeconds;
        Session.TokenHash := LowerCase(THashSHA2.GetHashString(Result.Token));
        Session.UserId := User.Id; Session.IssuedAt := Now; Session.ExpiresAt := Result.ExpiresAt;
        Session.LastUsedAt := Now; Session.RevokedAt := 0;
        FRepository.InsertSession(Session);
        FRepository.Audit('security.login', 'success', User.Id, ARequestId, AOrigin, Now);
      end
      else
      begin
        Inc(Attempt.Failures);
        if Attempt.Failures >= 5 then Attempt.BlockedUntil := Now + 900;
        FRepository.SaveAttempt(Key, AOrigin, Attempt);
        FRepository.Audit('security.login', 'denied', '', ARequestId, AOrigin, Now);
      end;
    end;
    FUnitOfWork.Commit;
  except
    if FUnitOfWork.IsActive then FUnitOfWork.Rollback;
    raise;
  end;
  if Limited then raise ESignInThrottled.Create(Retry);
  if not Valid then raise ESignInDenied.Create('invalid_credentials');
end;

function TSecurityService.Authenticate(const AToken, AOrigin, ARequestId: string): TSessionIdentity;
var Session: TStoredSession; User: TSecurityUser; Now: Int64; Valid: Boolean; C: Char;
begin
  // Caminho de leitura sem o lock global de identidade (decisão de 2026-11-29): requisições
  // autenticadas não se enfileiram mais umas atrás das outras. last_used_at é gravado no máximo
  // a cada SessionTouchSeconds; a expiração por inatividade fica com essa precisão.
  Session := Default(TStoredSession);
  Valid := Length(AToken) = 64;
  for C in AToken do Valid := Valid and CharInSet(C, ['0'..'9', 'a'..'f']);
  FUnitOfWork.BeginTransaction;
  try
    if Valid then
      Valid := FRepository.FindSession(LowerCase(THashSHA2.GetHashString(AToken)), Session);
    // Relógio lido depois da sessão: um toque concorrente já confirmado nunca fica no "futuro".
    Now := FClock.UnixSeconds;
    if Valid then
      Valid := (Session.RevokedAt = 0) and (Session.ExpiresAt > Now) and
        (Session.LastUsedAt <= Now) and (Now - Session.LastUsedAt < FPolicy.IdleSeconds);
    if Valid then Valid := FRepository.FindUserById(Session.UserId, User);
    if Valid then Valid := User.Active;
    if Valid then
    begin
      if Now - Session.LastUsedAt >= SessionTouchSeconds then
        FRepository.TouchSession(Session.TokenHash, Now);
      Result.UserId := User.Id; Result.Login := User.Login;
      Result.DisplayName := User.DisplayName; Result.TokenHash := Session.TokenHash;
    end
    else
    begin
      if Session.TokenHash <> '' then FRepository.RevokeSession(Session.TokenHash, Now);
      FRepository.Audit('security.session', 'denied', '', ARequestId, AOrigin, Now, Session.UserId);
    end;
    FUnitOfWork.Commit;
  except
    if FUnitOfWork.IsActive then FUnitOfWork.Rollback;
    raise;
  end;
  if not Valid then raise ESessionDenied.Create('invalid_session');
end;

procedure TSecurityService.SignOut(const AToken, AOrigin, ARequestId: string);
var Identity: TSessionIdentity; Now: Int64;
begin
  Identity := Authenticate(AToken, AOrigin, ARequestId);
  FUnitOfWork.BeginTransaction;
  try
    FRepository.AcquireWriteLock;
    Now := FClock.UnixSeconds;
    FRepository.RevokeSession(Identity.TokenHash, Now);
    FRepository.Audit('security.logout', 'success', Identity.UserId, ARequestId, AOrigin, Now);
    FUnitOfWork.Commit;
  except
    if FUnitOfWork.IsActive then FUnitOfWork.Rollback;
    raise;
  end;
end;

constructor TSessionAuthenticator.Create(const AService: TSecurityService);
begin
  inherited Create;
  FService := AService;
end;

destructor TSessionAuthenticator.Destroy;
begin
  FService.Free;
  inherited;
end;

function TSessionAuthenticator.Authenticate(const AToken, AOrigin, ARequestId: string): TSessionIdentity;
begin
  Result := FService.Authenticate(AToken, AOrigin, ARequestId);
end;

end.
