unit RhemAliceFood.Application.Identity.SignIn;

interface

uses
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Identity.Types,
  RhemAliceFood.Application.Identity.Ports;

type
  TSignIn = class
  private
    FWork: IUnitOfWork;
    FRepository: IIdentityRepository;
    FHasher: IPasswordHasher;
    FTokens: ITokenGenerator;
    FClock: IClock;
    FPolicy: TSessionPolicy;
    FDummyHash: string;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IIdentityRepository;
      const AHasher: IPasswordHasher; const ATokens: ITokenGenerator; const AClock: IClock;
      const APolicy: TSessionPolicy; const ADummyHash: string);
    destructor Destroy; override;
    function Execute(const ALogin, APassword, AOrigin, ARequestId: string): TIssuedSession;
  end;

implementation

uses
  System.SysUtils, System.Hash, RhemAliceFood.Application.Identity.Credentials;

constructor TSignIn.Create(const AWork: IUnitOfWork; const ARepository: IIdentityRepository;
  const AHasher: IPasswordHasher; const ATokens: ITokenGenerator; const AClock: IClock;
  const APolicy: TSessionPolicy; const ADummyHash: string);
begin
  inherited Create;
  FWork := AWork;
  FRepository := ARepository;
  FHasher := AHasher;
  FTokens := ATokens;
  FClock := AClock;
  FPolicy := APolicy;
  FDummyHash := ADummyHash;
end;

destructor TSignIn.Destroy;
begin
  FRepository := nil;
  FWork := nil;
  inherited;
end;

function TSignIn.Execute(const ALogin, APassword, AOrigin, ARequestId: string): TIssuedSession;
var
  Login, Key, Hash: string;
  Attempt: TLoginAttempt;
  User: TSecurityUser;
  Session: TStoredSession;
  Now: Int64;
  Valid, Found, Limited: Boolean;
  Retry: Integer;
begin
  Login := TCredentials.NormalizeLogin(ALogin);
  if TEncoding.UTF8.GetByteCount(APassword) > 1024 then
    raise ESecurityValidation.Create('password_too_long');
  Key := LowerCase(THashSHA2.GetHashString(Login));
  Valid := False;
  Limited := False;
  Retry := 0;
  FWork.BeginTransaction;
  try
    FRepository.AcquireWriteLock;
    // Clock read only after the writer lock: a concurrent request may have used the
    // session (or attempt window) while this one waited for the lock.
    Now := FClock.UnixSeconds;
    Attempt := FRepository.ReadAttempt(Key, AOrigin);
    if Attempt.BlockedUntil > Now then
    begin
      Limited := True;
      Retry := Attempt.BlockedUntil - Now;
      FRepository.Audit('security.login', 'limited', '', ARequestId, AOrigin, Now);
    end
    else
    begin
      if (Attempt.WindowStart = 0) or (Now - Attempt.WindowStart >= 900) then
      begin
        Attempt.WindowStart := Now;
        Attempt.Failures := 0;
        Attempt.BlockedUntil := 0;
      end;
      Found := FRepository.FindUserByLogin(Login, User);
      Hash := FDummyHash;
      if Found then
        Hash := User.PasswordHash;
      Valid := FHasher.VerifyPassword(Hash, APassword);
      Valid := Valid and Found and User.Active;
      if Valid then
      begin
        FRepository.ClearAttempt(Key, AOrigin);
        Result.Token := FTokens.NewToken;
        Result.UserId := User.Id;
        Result.DisplayName := User.DisplayName;
        Result.ExpiresAt := Now + FPolicy.AbsoluteSeconds;
        Result.IdleSeconds := FPolicy.IdleSeconds;
        Session.TokenHash := LowerCase(THashSHA2.GetHashString(Result.Token));
        Session.UserId := User.Id;
        Session.IssuedAt := Now;
        Session.ExpiresAt := Result.ExpiresAt;
        Session.LastUsedAt := Now;
        Session.RevokedAt := 0;
        FRepository.InsertSession(Session);
        FRepository.Audit('security.login', 'success', User.Id, ARequestId, AOrigin, Now);
      end
      else
      begin
        Inc(Attempt.Failures);
        if Attempt.Failures >= 5 then
          Attempt.BlockedUntil := Now + 900;
        FRepository.SaveAttempt(Key, AOrigin, Attempt);
        FRepository.Audit('security.login', 'denied', '', ARequestId, AOrigin, Now);
      end;
    end;
    FWork.Commit;
  except
    if FWork.IsActive then
      FWork.Rollback;
    raise;
  end;
  if Limited then
    raise ESignInThrottled.Create(Retry);
  if not Valid then
    raise ESignInDenied.Create('invalid_credentials');
end;

end.
