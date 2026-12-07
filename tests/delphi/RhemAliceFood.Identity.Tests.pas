unit RhemAliceFood.Identity.Tests;

interface

uses
  DUnitX.TestFramework, RhemAliceFood.Application.Identity.Types,
  RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Identity.AuthenticateSession,
  RhemAliceFood.Application.Identity.SignIn,
  RhemAliceFood.Application.Identity.SignOut,
  RhemAliceFood.Application.Identity.BootstrapAdministrator,
  RhemAliceFood.Application.Identity.RecoverAdministrator,
  RhemAliceFood.Application.Core.Access,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Infrastructure.Context.Database;

type
  TFixtureClock = class(TInterfacedObject, IClock)
  public
    Value: Int64;
    function UnixSeconds: Int64;
  end;

  // Atalho do teste: monta cada caso de uso sobre a mesma conexão.
  TIdentityDriver = class
  public
    Work: IUnitOfWork;
    Repository: IIdentityRepository;
    Hasher: IPasswordHasher;
    Tokens: ITokenGenerator;
    Clock: IClock;
    Policy: TSessionPolicy;
    DummyHash: string;
    function Bootstrap(const ALogin, ADisplayName, APassword, ARequestId: string): string;
    function SignIn(const ALogin, APassword, AOrigin, ARequestId: string): TIssuedSession;
    function Authenticate(const AToken, AOrigin, ARequestId: string): TSessionIdentity;
    procedure SignOut(const AToken, AOrigin, ARequestId: string);
    procedure RecoverInitialAdministrator(const ALogin, APassword, ARequestId: string);
  end;

  {$M+}
  [TestFixture]
  TIdentityTests = class
  private
    FDirectory: string;
    FDatabase: TDbUnitOfWork;
    FWork: IUnitOfWork;
    FHasher: IPasswordHasher;
    FTokens: ITokenGenerator;
    FClock: TFixtureClock;
    FClockOwner: IClock;
    FService: TIdentityDriver;
    function SignIn: TIssuedSession;
    function Count(const ASql: string): Integer;
  public
    [Setup] procedure Setup;
    [TearDown] procedure TearDown;
  published
    [Test] procedure BootstrapCannotBeRepeated;
    [Test] procedure LoginNormalizesIdentityAndStoresOnlyTokenHash;
    [Test] procedure UnknownAndWrongCredentialsAreGeneric;
    [Test] procedure FiveFailuresBlockUntilApprovedBoundary;
    [Test] procedure SuccessfulLoginClearsFailureWindow;
    [Test] procedure IdleExpirationIsStrictAtBoundary;
    [Test] procedure ActivityNeverExtendsAbsoluteExpiration;
    [Test] procedure LogoutRevokesCurrentSession;
    [Test] procedure InactiveUserCannotKeepUsingSession;
    [Test] procedure LocalRecoveryRevokesAllExistingSessions;
    [Test] procedure AuditFailureRollsBackNewSession;
    [Test] procedure ExpiredTokenCannotBeResurrectedByClockRollback;
  end;
  {$M-}

implementation

uses
  RhemAliceFood.Application.Core.Errors,
  System.SysUtils, System.IOUtils, System.Hash,
  RhemAliceFood.Infrastructure.Identity.Repository, RhemAliceFood.Infrastructure.Security.Sodium,
  RhemAliceFood.Infrastructure.Migrations.Runner, RhemAliceFood.Infrastructure.Migrations.Schema;

const FixturePassword = 'Public unit test fixture password';

function TFixtureClock.UnixSeconds: Int64;
begin Result := Value; end;

function TIdentityDriver.Bootstrap(const ALogin, ADisplayName, APassword, ARequestId: string): string;
var
  UseCase: TBootstrapAdministrator;
begin
  UseCase := TBootstrapAdministrator.Create(Work, Repository, Hasher, Clock);
  try
    Result := UseCase.Execute(ALogin, ADisplayName, APassword, ARequestId);
  finally
    UseCase.Free;
  end;
end;

function TIdentityDriver.SignIn(const ALogin, APassword, AOrigin, ARequestId: string): TIssuedSession;
var
  UseCase: TSignIn;
begin
  UseCase := TSignIn.Create(Work, Repository, Hasher, Tokens, Clock, Policy, DummyHash);
  try
    Result := UseCase.Execute(ALogin, APassword, AOrigin, ARequestId);
  finally
    UseCase.Free;
  end;
end;

function TIdentityDriver.Authenticate(const AToken, AOrigin, ARequestId: string): TSessionIdentity;
var
  UseCase: ISessionAuthenticator;
begin
  UseCase := TAuthenticateSession.Create(Work, Repository, Clock, Policy);
  Result := UseCase.Authenticate(AToken, AOrigin, ARequestId);
end;

procedure TIdentityDriver.SignOut(const AToken, AOrigin, ARequestId: string);
var
  UseCase: TSignOut;
begin
  UseCase := TSignOut.Create(Work, Repository, Clock, TAuthenticateSession.Create(Work, Repository, Clock, Policy));
  try
    UseCase.Execute(AToken, AOrigin, ARequestId);
  finally
    UseCase.Free;
  end;
end;

procedure TIdentityDriver.RecoverInitialAdministrator(const ALogin, APassword, ARequestId: string);
var
  UseCase: TRecoverAdministrator;
begin
  UseCase := TRecoverAdministrator.Create(Work, Repository, Hasher, Clock);
  try
    UseCase.Execute(ALogin, APassword, ARequestId);
  finally
    UseCase.Free;
  end;
end;

procedure TIdentityTests.Setup;
var
  Config: TDatabaseConfig;
  Crypto: TSodiumCrypto;
  Policy: TSessionPolicy;
begin
  FDirectory := TPath.Combine(TPath.GetTempPath, 'RhemAliceFood.Identity.Tests.' + GUIDToString(TGUID.NewGuid));
  Config.DatabasePath := TPath.Combine(FDirectory, 'fixture.fdb');
  FDatabase := TDbUnitOfWork.Create(Config); FWork := FDatabase;
  TMigrationRunner.Apply(FDatabase.Connection, TProductionMigrations.All);
  Crypto := TSodiumCrypto.Create(TPath.Combine(ExtractFilePath(ParamStr(0)), 'libsodium.dll'));
  FHasher := Crypto; FTokens := Crypto;
  FClock := TFixtureClock.Create; FClock.Value := 1700000000; FClockOwner := FClock;
  Policy.AbsoluteSeconds := 28800; Policy.IdleSeconds := 1800;
  FService := TIdentityDriver.Create;
  FService.Work := FWork;
  FService.Repository := TIdentityRepository.Create(FDatabase.Connection);
  FService.Hasher := FHasher;
  FService.Tokens := FTokens;
  FService.Clock := FClockOwner;
  FService.Policy := Policy;
  FService.DummyHash := FHasher.HashPassword(FTokens.NewToken);
  FService.Bootstrap('fixture.admin', 'Fixture Administrator', FixturePassword, 'fixture-bootstrap');
end;

procedure TIdentityTests.TearDown;
begin
  FreeAndNil(FService); FWork := nil; FDatabase := nil;
  FHasher := nil; FTokens := nil; FClockOwner := nil; FClock := nil;
  TDirectory.Delete(FDirectory, True);
end;

function TIdentityTests.SignIn: TIssuedSession;
begin Result := FService.SignIn('fixture.admin', FixturePassword, '127.0.0.1', 'fixture-login'); end;

function TIdentityTests.Count(const ASql: string): Integer;
begin Result := FDatabase.Connection.ExecSQLScalar(ASql); end;

procedure TIdentityTests.BootstrapCannotBeRepeated;
begin
  Assert.WillRaise(procedure begin
    FService.Bootstrap('another.admin', 'Another fixture', FixturePassword, 'fixture-repeat');
  end, EBootstrapUnavailable);
  Assert.AreEqual(1, Count('SELECT count(*) FROM users'));
  Assert.AreEqual(1, Count('SELECT count(*) FROM bootstrap_state'));
  Assert.AreEqual(1, Count('SELECT count(*) FROM audit_events WHERE action=''security.bootstrap'' AND outcome=''denied'''));
end;

procedure TIdentityTests.LoginNormalizesIdentityAndStoresOnlyTokenHash;
var Session: TIssuedSession; Identity: TSessionIdentity;
begin
  Session := FService.SignIn(' FIXTURE.ADMIN ', FixturePassword, '127.0.0.1', 'fixture-login');
  Identity := FService.Authenticate(Session.Token, '127.0.0.1', 'fixture-self');
  Assert.AreEqual('fixture.admin', Identity.Login);
  Assert.AreEqual(LowerCase(THashSHA2.GetHashString(Session.Token)),
    string(FDatabase.Connection.ExecSQLScalar('SELECT token_hash FROM sessions')));
  Assert.AreEqual(FClock.Value + 28800, Session.ExpiresAt);
  Assert.AreEqual(1800, Session.IdleSeconds);
end;

procedure TIdentityTests.UnknownAndWrongCredentialsAreGeneric;
begin
  Assert.WillRaise(procedure begin
    FService.SignIn('fixture.admin', 'Incorrect fixture', '127.0.0.1', 'fixture-wrong');
  end, ESignInDenied);
  Assert.WillRaise(procedure begin
    FService.SignIn('fixture.missing', 'Incorrect fixture', '127.0.0.1', 'fixture-missing');
  end, ESignInDenied);
end;

procedure TIdentityTests.FiveFailuresBlockUntilApprovedBoundary;
var I: Integer;
begin
  for I := 1 to 5 do
    Assert.WillRaise(procedure begin
      FService.SignIn('fixture.admin', 'Incorrect fixture', '127.0.0.1', 'fixture-wrong');
    end, ESignInDenied);
  Assert.WillRaise(procedure begin SignIn; end, ESignInThrottled);
  Inc(FClock.Value, 899);
  Assert.WillRaise(procedure begin SignIn; end, ESignInThrottled);
  Inc(FClock.Value);
  Assert.IsTrue(SignIn.Token <> '');
end;

procedure TIdentityTests.SuccessfulLoginClearsFailureWindow;
begin
  Assert.WillRaise(procedure begin
    FService.SignIn('fixture.admin', 'Incorrect fixture', '127.0.0.1', 'fixture-wrong');
  end, ESignInDenied);
  Assert.AreEqual(1, Count('SELECT count(*) FROM login_attempts'));
  SignIn;
  Assert.AreEqual(0, Count('SELECT count(*) FROM login_attempts'));
end;

procedure TIdentityTests.IdleExpirationIsStrictAtBoundary;
var Session: TIssuedSession;
begin
  Session := SignIn;
  Inc(FClock.Value, 1799);
  FService.Authenticate(Session.Token, '127.0.0.1', 'fixture-active');
  Inc(FClock.Value, 1800);
  Assert.WillRaise(procedure begin
    FService.Authenticate(Session.Token, '127.0.0.1', 'fixture-expired');
  end, ESessionDenied);
end;

procedure TIdentityTests.ActivityNeverExtendsAbsoluteExpiration;
var Session: TIssuedSession; I: Integer;
begin
  Session := SignIn;
  for I := 1 to 28 do
  begin
    Inc(FClock.Value, 1000);
    FService.Authenticate(Session.Token, '127.0.0.1', 'fixture-active');
  end;
  Inc(FClock.Value, 800);
  Assert.WillRaise(procedure begin
    FService.Authenticate(Session.Token, '127.0.0.1', 'fixture-absolute-expired');
  end, ESessionDenied);
end;

procedure TIdentityTests.LogoutRevokesCurrentSession;
var Session: TIssuedSession;
begin
  Session := SignIn;
  FService.SignOut(Session.Token, '127.0.0.1', 'fixture-logout');
  Assert.WillRaise(procedure begin
    FService.Authenticate(Session.Token, '127.0.0.1', 'fixture-revoked');
  end, ESessionDenied);
end;

procedure TIdentityTests.InactiveUserCannotKeepUsingSession;
var Session: TIssuedSession;
begin
  Session := SignIn;
  FDatabase.Connection.ExecSQL('UPDATE users SET active=0 WHERE id=:id', [Session.UserId]);
  Assert.WillRaise(procedure begin
    FService.Authenticate(Session.Token, '127.0.0.1', 'fixture-disabled');
  end, ESessionDenied);
end;

procedure TIdentityTests.LocalRecoveryRevokesAllExistingSessions;
var First, Second: TIssuedSession;
begin
  First := SignIn; Second := SignIn;
  FService.RecoverInitialAdministrator('fixture.admin', 'Another public fixture password', 'fixture-recovery');
  Assert.WillRaise(procedure begin FService.Authenticate(First.Token, '127.0.0.1', 'fixture'); end, ESessionDenied);
  Assert.WillRaise(procedure begin FService.Authenticate(Second.Token, '127.0.0.1', 'fixture'); end, ESessionDenied);
  Assert.WillRaise(procedure begin SignIn; end, ESignInDenied);
  Assert.IsTrue(FService.SignIn('fixture.admin', 'Another public fixture password', '127.0.0.1', 'fixture').Token <> '');
end;

procedure TIdentityTests.AuditFailureRollsBackNewSession;
begin
  FDatabase.Connection.ExecSQL('CREATE EXCEPTION fixture_audit_failure ''fixture audit failure''');
  FDatabase.Connection.ExecSQL('CREATE TRIGGER fixture_audit_failure_t FOR audit_events ACTIVE BEFORE INSERT AS ' +
    'BEGIN IF (NEW.action=''security.login'') THEN EXCEPTION fixture_audit_failure; END');
  Assert.WillRaise(procedure begin SignIn; end);
  Assert.AreEqual(0, Count('SELECT count(*) FROM sessions'));
  Assert.IsFalse(FWork.IsActive);
end;

procedure TIdentityTests.ExpiredTokenCannotBeResurrectedByClockRollback;
var Session: TIssuedSession;
begin
  Session := SignIn; Inc(FClock.Value, 1800);
  Assert.WillRaise(procedure begin FService.Authenticate(Session.Token, '127.0.0.1', 'fixture'); end, ESessionDenied);
  Dec(FClock.Value, 1700);
  Assert.WillRaise(procedure begin FService.Authenticate(Session.Token, '127.0.0.1', 'fixture'); end, ESessionDenied);
end;

initialization
  TDUnitX.RegisterTestFixture(TIdentityTests);
end.
