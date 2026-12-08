unit RhemAliceFood.Application.Users.SetPin;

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
  TSetPin = class(TUserUseCase)
  private
    FHasher: IPasswordHasher;
    FClock: IClock;
    FPinKey: IPinLookupKey;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IUserRepository;
      const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator;
      const AHasher: IPasswordHasher;
      const AClock: IClock;
      const APinKey: IPinLookupKey);
    procedure Execute(const AToken, AId, APin, ARequestId, AOrigin: string);
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors,
  RhemAliceFood.Application.Identity.Types,
  RhemAliceFood.Domain.SelfService.TerminalRules;

constructor TSetPin.Create(const AWork: IUnitOfWork; const ARepository: IUserRepository;
      const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator;
      const AHasher: IPasswordHasher;
      const AClock: IClock;
      const APinKey: IPinLookupKey);
begin
  inherited Create(AWork, ARepository, AAuthorizer, ASessions);
  FHasher := AHasher;
  FClock := AClock;
  FPinKey := APinKey;
end;

procedure TSetPin.Execute(const AToken, AId, APin, ARequestId, AOrigin: string);
var
  Hash: string;
begin
  // PIN do garçom: 6 dígitos; o lookup HMAC acha o funcionário e o Argon2id confirma.
  if not TTerminalRules.ValidPin(APin) then
    raise ESecurityValidation.Create('invalid_field:pin');
  if (FPinKey = nil) or not FPinKey.Available then
    raise ESecurityValidation.Create('pin_key_unavailable');
  Hash := FHasher.HashPassword(APin);
  Run(AToken, 'users.write', ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    var
      User: TUserView;
    begin
      if not FRepository.FindUser(RecordId(AId), User) then
        raise ERecordNotFound.Create('not_found');
      try
        FRepository.ReplacePin(User.Id, FPinKey.Hmac(APin), Hash, FClock.UnixSeconds);
      except
        // ux_users_pin_hmac: PIN individual na instalação (não revela de quem é).
        on E: ERecordDuplicate do
          raise ESecurityValidation.Create('pin_in_use');
      end;
      FRepository.Audit('users.pin_set', User.Id, AContext);
    end);
end;

end.
