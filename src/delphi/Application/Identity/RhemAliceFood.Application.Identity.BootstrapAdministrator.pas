unit RhemAliceFood.Application.Identity.BootstrapAdministrator;

// Primeiro administrador da instalação (uma única vez).

interface

uses
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Identity.Ports;

type
  TBootstrapAdministrator = class
  private
    FWork: IUnitOfWork;
    FRepository: IIdentityRepository;
    FHasher: IPasswordHasher;
    FClock: IClock;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IIdentityRepository;
      const AHasher: IPasswordHasher; const AClock: IClock);
    destructor Destroy; override;
    // True enquanto o sistema não tem usuário nem administrador inicial (primeira execução).
    function Available: Boolean;
    function Execute(const ALogin, ADisplayName, APassword, ARequestId: string): string;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Credentials;

constructor TBootstrapAdministrator.Create(const AWork: IUnitOfWork; const ARepository: IIdentityRepository;
  const AHasher: IPasswordHasher; const AClock: IClock);
begin
  inherited Create;
  FWork := AWork;
  FRepository := ARepository;
  FHasher := AHasher;
  FClock := AClock;
end;

destructor TBootstrapAdministrator.Destroy;
begin
  FRepository := nil;
  FWork := nil;
  inherited;
end;

function TBootstrapAdministrator.Available: Boolean;
begin
  Result := not FRepository.BootstrapExists and (FRepository.UserCount = 0);
end;

function TBootstrapAdministrator.Execute(const ALogin, ADisplayName, APassword, ARequestId: string): string;
var
  User: TSecurityUser;
  Now: Int64;
  Denied: Boolean;
begin
  User.Login := TCredentials.NormalizeLogin(ALogin);
  User.DisplayName := Trim(ADisplayName);
  if (User.DisplayName = '') or (Length(User.DisplayName) > 160) then
    raise ESecurityValidation.Create('invalid_display_name');
  TCredentials.ValidatePassword(APassword);
  User.Id := LowerCase(Copy(GUIDToString(TGUID.NewGuid), 2, 36));
  User.PasswordHash := FHasher.HashPassword(APassword);
  User.Active := True;
  User.Version := 1;
  Now := FClock.UnixSeconds;
  FWork.BeginTransaction;
  try
    FRepository.AcquireWriteLock;
    Denied := not Available;
    if Denied then
      FRepository.Audit('security.bootstrap', 'denied', '', ARequestId, 'local-console', Now)
    else
    begin
      FRepository.InsertUser(User, Now);
      FRepository.InitializeBootstrap(User.Id, Now);
      FRepository.Audit('security.bootstrap', 'success', '', ARequestId, 'local-console', Now, User.Id);
    end;
    FWork.Commit;
  except
    if FWork.IsActive then
      FWork.Rollback;
    raise;
  end;
  if Denied then
    raise EBootstrapUnavailable.Create('bootstrap_already_consumed');
  Result := User.Id;
end;

end.
