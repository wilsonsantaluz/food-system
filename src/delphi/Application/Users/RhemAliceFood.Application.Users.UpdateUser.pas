unit RhemAliceFood.Application.Users.UpdateUser;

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
  TUpdateUser = class(TUserUseCase)
  private
    FClock: IClock;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IUserRepository;
      const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator;
      const AClock: IClock);
    function Execute(const AToken, AId, ADisplayName: string; const AActive: Boolean;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TUserView;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors,
  RhemAliceFood.Application.Identity.Types;

constructor TUpdateUser.Create(const AWork: IUnitOfWork; const ARepository: IUserRepository;
      const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator;
      const AClock: IClock);
begin
  inherited Create(AWork, ARepository, AAuthorizer, ASessions);
  FClock := AClock;
end;

function TUpdateUser.Execute(const AToken, AId, ADisplayName: string; const AActive: Boolean;
  const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TUserView;
var
  Updated: TUserView;
begin
  Run(AToken, 'users.write', ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    var
      User: TUserView;
      Now: Int64;
    begin
      if not FRepository.FindUser(RecordId(AId), User) then
        raise ERecordNotFound.Create('not_found');
      if User.Version <> AExpectedVersion then
        raise ERecordConflict.Create('version_conflict');
      if not AActive and (User.Id = AContext.Identity.UserId) then
        raise ESecurityValidation.Create('cannot_deactivate_self');
      User.DisplayName := CleanName(ADisplayName, 160);
      User.Active := AActive;
      Now := FClock.UnixSeconds;
      if not FRepository.UpdateUser(User, AExpectedVersion, Now) then
        raise ERecordConflict.Create('version_conflict');
      // Usuário inativado perde as sessões imediatamente.
      if not AActive then
        FRepository.RevokeSessions(User.Id, Now);
      FRepository.Audit('users.update', User.Id, AContext);
      if not FRepository.FindUser(User.Id, Updated) then
        raise ERecordNotFound.Create('updated_row_not_readable');
    end);
  Result := Updated;
end;

end.
