unit RhemAliceFood.Application.Users.CreateUser;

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
  TCreateUser = class(TUserUseCase)
  private
    FHasher: IPasswordHasher;
    FClock: IClock;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IUserRepository;
      const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator;
      const AHasher: IPasswordHasher;
      const AClock: IClock);
    function Execute(const AToken, ALogin, ADisplayName, APassword, AEmail, ARequestId, AOrigin: string): TUserView;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors,
  RhemAliceFood.Application.Identity.Types,
  RhemAliceFood.Application.Identity.Credentials;

constructor TCreateUser.Create(const AWork: IUnitOfWork; const ARepository: IUserRepository;
      const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator;
      const AHasher: IPasswordHasher;
      const AClock: IClock);
begin
  inherited Create(AWork, ARepository, AAuthorizer, ASessions);
  FHasher := AHasher;
  FClock := AClock;
end;

function TCreateUser.Execute(const AToken, ALogin, ADisplayName, APassword, AEmail, ARequestId,
  AOrigin: string): TUserView;
var
  User, Created: TUserView;
  Hash: string;
begin
  User := Default(TUserView);
  User.Login := TCredentials.NormalizeLogin(ALogin);
  User.DisplayName := CleanName(ADisplayName, 160);
  User.Email := Trim(AEmail);
  if (User.Email <> '') and ((Pos('@', User.Email) = 0) or (Length(User.Email) > 160)) then
    raise ESecurityValidation.Create('invalid_email');
  TCredentials.ValidatePassword(APassword);
  User.Id := NewId;
  User.Active := True;
  User.Version := 1;
  // Hash Argon2id antes de abrir a transação (operação lenta por projeto).
  Hash := FHasher.HashPassword(APassword);
  Run(AToken, 'users.write', ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      FRepository.InsertUser(User, Hash, FClock.UnixSeconds);
      FRepository.Audit('users.create', User.Id, AContext);
      if not FRepository.FindUser(User.Id, Created) then
        raise ERecordNotFound.Create('created_row_not_readable');
    end);
  Result := Created;
end;

end.
