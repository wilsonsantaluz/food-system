unit RhemAliceFood.Application.Users.ResetUserPassword;

// Redefinição assistida pelo administrador.

interface

uses
  System.SysUtils,
  RhemAliceFood.Application.Core.Access,
  RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Users.Ports,
  RhemAliceFood.Application.Users.Types,
  RhemAliceFood.Application.Users.UseCase,
  RhemAliceFood.Application.Identity.Ports;

type
  TResetUserPassword = class(TUserUseCase)
  private
    FHasher: IPasswordHasher;
    FClock: IClock;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IUserRepository;
      const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator;
      const AHasher: IPasswordHasher;
      const AClock: IClock);
    procedure Execute(const AToken, AId, APassword, ARequestId, AOrigin: string);
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors,
  RhemAliceFood.Application.Identity.Credentials;

constructor TResetUserPassword.Create(const AWork: IUnitOfWork; const ARepository: IUserRepository;
      const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator;
      const AHasher: IPasswordHasher;
      const AClock: IClock);
begin
  inherited Create(AWork, ARepository, AAuthorizer, ASessions);
  FHasher := AHasher;
  FClock := AClock;
end;

procedure TResetUserPassword.Execute(const AToken, AId, APassword, ARequestId, AOrigin: string);
var
  Hash: string;
begin
  TCredentials.ValidatePassword(APassword);
  Hash := FHasher.HashPassword(APassword);
  Run(AToken, 'users.write', ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    var
      User: TUserView;
      Now: Int64;
    begin
      if not FRepository.FindUser(RecordId(AId), User) then
        raise ERecordNotFound.Create('not_found');
      Now := FClock.UnixSeconds;
      FRepository.ReplacePassword(User.Id, Hash, Now);
      FRepository.RevokeSessions(User.Id, Now);
      FRepository.Audit('users.password_reset', User.Id, AContext);
    end);
end;

end.
