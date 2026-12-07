unit RhemAliceFood.Application.Users.InviteUser;

interface

uses
  System.SysUtils,
  RhemAliceFood.Application.Core.Access,
  RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Users.Ports,
  RhemAliceFood.Application.Users.Types,
  RhemAliceFood.Application.Users.UseCase,
  RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Random;

type
  TInviteUser = class(TUserUseCase)
  private
    FHasher: IPasswordHasher;
    FClock: IClock;
    FRandom: ISecureRandom;
    FRecovery: IAccountRecovery;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IUserRepository;
      const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator;
      const AHasher: IPasswordHasher;
      const AClock: IClock;
      const ARandom: ISecureRandom;
      const ARecovery: IAccountRecovery);
    function Execute(const AToken, ALogin, ADisplayName, AEmail, ARequestId, AOrigin: string): TUserView;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors,
  RhemAliceFood.Application.Identity.Types,
  RhemAliceFood.Application.Identity.Credentials;

constructor TInviteUser.Create(const AWork: IUnitOfWork; const ARepository: IUserRepository;
      const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator;
      const AHasher: IPasswordHasher;
      const AClock: IClock;
      const ARandom: ISecureRandom;
      const ARecovery: IAccountRecovery);
begin
  inherited Create(AWork, ARepository, AAuthorizer, ASessions);
  FHasher := AHasher;
  FClock := AClock;
  FRandom := ARandom;
  FRecovery := ARecovery;
end;

function TInviteUser.Execute(const AToken, ALogin, ADisplayName, AEmail, ARequestId, AOrigin: string): TUserView;
var
  User, Created: TUserView;
  Hash, InviteToken: string;
begin
  User := Default(TUserView);
  User.Login := TCredentials.NormalizeLogin(ALogin);
  User.DisplayName := CleanName(ADisplayName, 160);
  User.Email := Trim(AEmail);
  if (User.Email = '') or (Pos('@', User.Email) = 0) or (Length(User.Email) > 160) then
    raise ESecurityValidation.Create('invalid_email');
  // Senha interna aleatória: nunca é exibida nem enviada; o convite define a senha real.
  Hash := FHasher.HashPassword('invite-' + FRandom.Digits(32));
  User.Id := NewId;
  User.Active := True;
  User.Version := 1;
  Run(AToken, 'users.write', ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      FRepository.InsertUser(User, Hash, FClock.UnixSeconds);
      FRepository.Audit('users.invite', User.Id, AContext);
      if not FRepository.FindUser(User.Id, Created) then
        raise ERecordNotFound.Create('created_row_not_readable');
    end);
  Result := Created;
  // O envio é fora da transação; falha de SMTP deixa o convite reenviável.
  InviteToken := FRecovery.IssueInvite(User.Id);
  FRecovery.SendInvite(User.Email, User.DisplayName, User.Login, InviteToken);
end;

end.
