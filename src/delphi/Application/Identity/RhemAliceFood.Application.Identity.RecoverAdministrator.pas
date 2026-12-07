unit RhemAliceFood.Application.Identity.RecoverAdministrator;

// Recuperação local do administrador inicial (AdminTool).

interface

uses
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Identity.Ports;

type
  TRecoverAdministrator = class
  private
    FWork: IUnitOfWork;
    FRepository: IIdentityRepository;
    FHasher: IPasswordHasher;
    FClock: IClock;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IIdentityRepository;
      const AHasher: IPasswordHasher; const AClock: IClock);
    destructor Destroy; override;
    procedure Execute(const ALogin, APassword, ARequestId: string);
  end;

implementation

uses
  System.SysUtils, System.Hash, RhemAliceFood.Application.Identity.Types,
  RhemAliceFood.Application.Identity.Credentials;

constructor TRecoverAdministrator.Create(const AWork: IUnitOfWork; const ARepository: IIdentityRepository;
  const AHasher: IPasswordHasher; const AClock: IClock);
begin
  inherited Create;
  FWork := AWork;
  FRepository := ARepository;
  FHasher := AHasher;
  FClock := AClock;
end;

destructor TRecoverAdministrator.Destroy;
begin
  FRepository := nil;
  FWork := nil;
  inherited;
end;

procedure TRecoverAdministrator.Execute(const ALogin, APassword, ARequestId: string);
var
  User: TSecurityUser;
  Hash: string;
  Now: Int64;
  Denied: Boolean;
begin
  TCredentials.ValidatePassword(APassword);
  Hash := FHasher.HashPassword(APassword);
  Now := FClock.UnixSeconds;
  FWork.BeginTransaction;
  try
    FRepository.AcquireWriteLock;
    Denied := not FRepository.BootstrapExists or
      not FRepository.FindUserByLogin(TCredentials.NormalizeLogin(ALogin), User) or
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
    FWork.Commit;
  except
    if FWork.IsActive then
      FWork.Rollback;
    raise;
  end;
  if Denied then
    raise EBootstrapUnavailable.Create('initial_administrator_not_found');
end;

end.
