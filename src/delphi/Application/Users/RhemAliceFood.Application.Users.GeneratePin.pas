unit RhemAliceFood.Application.Users.GeneratePin;

// Fase 9.9: PIN aleatório de seis dígitos (CSPRNG), devolvido uma única vez.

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
  TGeneratePin = class(TUserUseCase)
  private
    FHasher: IPasswordHasher;
    FClock: IClock;
    FPinKey: IPinLookupKey;
    FRandom: ISecureRandom;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IUserRepository;
      const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator;
      const AHasher: IPasswordHasher;
      const AClock: IClock;
      const APinKey: IPinLookupKey;
      const ARandom: ISecureRandom);
    function Execute(const AToken, AId, ARequestId, AOrigin: string): string;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors,
  RhemAliceFood.Application.Identity.Types;

constructor TGeneratePin.Create(const AWork: IUnitOfWork; const ARepository: IUserRepository;
      const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator;
      const AHasher: IPasswordHasher;
      const AClock: IClock;
      const APinKey: IPinLookupKey;
      const ARandom: ISecureRandom);
begin
  inherited Create(AWork, ARepository, AAuthorizer, ASessions);
  FHasher := AHasher;
  FClock := AClock;
  FPinKey := APinKey;
  FRandom := ARandom;
end;

function TGeneratePin.Execute(const AToken, AId, ARequestId, AOrigin: string): string;
var
  Pin: string;
begin
  if (FPinKey = nil) or not FPinKey.Available then
    raise ESecurityValidation.Create('pin_key_unavailable');
  Run(AToken, 'users.write', ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    var
      User: TUserView;
      Hash: string;
      Attempt: Integer;
    begin
      if not FRepository.FindUser(RecordId(AId), User) then
        raise ERecordNotFound.Create('not_found');
      Hash := '';
      for Attempt := 1 to 25 do
      begin
        Pin := FRandom.Digits(6);
        if Hash = '' then
          Hash := FHasher.HashPassword(Pin);
        try
          // Unicidade no escopo do lookup (instalação); colisão repete a geração.
          FRepository.ReplacePin(User.Id, FPinKey.Hmac(Pin), Hash, FClock.UnixSeconds);
          Break;
        except
          on E: ERecordDuplicate do
            if Attempt = 25 then
              raise ESecurityValidation.Create('pin_generation_failed');
        end;
      end;
      FRepository.Audit('users.pin_generated', User.Id, AContext);
    end);
  Result := Pin;
end;

end.
