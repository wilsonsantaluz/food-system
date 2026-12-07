unit RhemAliceFood.Application.Users.ClearPin;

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
  TClearPin = class(TUserUseCase)
  private
    FClock: IClock;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IUserRepository;
      const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator;
      const AClock: IClock);
    procedure Execute(const AToken, AId, ARequestId, AOrigin: string);
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors;

constructor TClearPin.Create(const AWork: IUnitOfWork; const ARepository: IUserRepository;
      const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator;
      const AClock: IClock);
begin
  inherited Create(AWork, ARepository, AAuthorizer, ASessions);
  FClock := AClock;
end;

procedure TClearPin.Execute(const AToken, AId, ARequestId, AOrigin: string);
begin
  Run(AToken, 'users.write', ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    var
      User: TUserView;
    begin
      if not FRepository.FindUser(RecordId(AId), User) then
        raise ERecordNotFound.Create('not_found');
      FRepository.ClearPin(User.Id, FClock.UnixSeconds);
      FRepository.Audit('users.pin_clear', User.Id, AContext);
    end);
end;

end.
