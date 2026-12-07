unit RhemAliceFood.Application.Users.CompletePasswordReset;

// Conclui a recuperação com o token de uso único.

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
  TCompletePasswordReset = class(TUserUseCase)
  private
    FHasher: IPasswordHasher;
    FClock: IClock;
    FRecovery: IAccountRecovery;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IUserRepository;
      const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator;
      const AHasher: IPasswordHasher;
      const AClock: IClock;
      const ARecovery: IAccountRecovery);
    procedure Execute(const AToken, ANewPassword, ARequestId, AOrigin: string);
  end;

implementation

uses
  RhemAliceFood.Application.Identity.Types,
  RhemAliceFood.Application.Identity.Credentials;

constructor TCompletePasswordReset.Create(const AWork: IUnitOfWork; const ARepository: IUserRepository;
      const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator;
      const AHasher: IPasswordHasher;
      const AClock: IClock;
      const ARecovery: IAccountRecovery);
begin
  inherited Create(AWork, ARepository, AAuthorizer, ASessions);
  FHasher := AHasher;
  FClock := AClock;
  FRecovery := ARecovery;
end;

procedure TCompletePasswordReset.Execute(const AToken, ANewPassword, ARequestId, AOrigin: string);
var
  UserId, Hash: string;
begin
  if FRecovery = nil then
    raise ESecurityValidation.Create('recovery_unavailable');
  TCredentials.ValidatePassword(ANewPassword);
  if not FRecovery.ConsumeReset(AToken, UserId) then
    raise ESecurityValidation.Create('invalid_or_expired_token');
  Hash := FHasher.HashPassword(ANewPassword);
  InTransaction(
    procedure
    var
      User: TUserView;
      Context: TAccessContext;
      Now: Int64;
    begin
      if not FRepository.FindUser(UserId, User) or not User.Active then
        raise ESecurityValidation.Create('invalid_or_expired_token');
      Now := FClock.UnixSeconds;
      FRepository.ReplacePassword(User.Id, Hash, Now);
      FRepository.RevokeSessions(User.Id, Now);
      Context := Default(TAccessContext);
      Context.Identity.UserId := User.Id;
      Context.Permission := 'users.password_recovery';
      Context.RequestId := ARequestId;
      Context.Origin := AOrigin;
      Context.At := Now;
      FRepository.Audit('users.password_recovered', User.Id, Context);
    end);
end;

end.
