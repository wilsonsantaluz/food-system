unit RhemAliceFood.Application.Identity.SignOut;

interface

uses
  RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Ports;

type
  TSignOut = class
  private
    FWork: IUnitOfWork;
    FRepository: IIdentityRepository;
    FClock: IClock;
    FSessions: ISessionAuthenticator;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IIdentityRepository;
      const AClock: IClock; const ASessions: ISessionAuthenticator);
    destructor Destroy; override;
    procedure Execute(const AToken, AOrigin, ARequestId: string);
  end;

implementation

constructor TSignOut.Create(const AWork: IUnitOfWork; const ARepository: IIdentityRepository;
  const AClock: IClock; const ASessions: ISessionAuthenticator);
begin
  inherited Create;
  FWork := AWork;
  FRepository := ARepository;
  FClock := AClock;
  FSessions := ASessions;
end;

destructor TSignOut.Destroy;
begin
  FSessions := nil;
  FRepository := nil;
  FWork := nil;
  inherited;
end;

procedure TSignOut.Execute(const AToken, AOrigin, ARequestId: string);
var
  Identity: TSessionIdentity;
  Now: Int64;
begin
  Identity := FSessions.Authenticate(AToken, AOrigin, ARequestId);
  FWork.BeginTransaction;
  try
    FRepository.AcquireWriteLock;
    Now := FClock.UnixSeconds;
    FRepository.RevokeSession(Identity.TokenHash, Now);
    FRepository.Audit('security.logout', 'success', Identity.UserId, ARequestId, AOrigin, Now);
    FWork.Commit;
  except
    if FWork.IsActive then
      FWork.Rollback;
    raise;
  end;
end;

end.
