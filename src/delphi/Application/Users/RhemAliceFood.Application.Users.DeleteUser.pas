unit RhemAliceFood.Application.Users.DeleteUser;

// Exclusão definitiva: bloqueada para o próprio usuário, com histórico ou último administrador.

interface

uses
  System.SysUtils,
  RhemAliceFood.Application.Core.Access,
  RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Users.Ports,
  RhemAliceFood.Application.Users.Types,
  RhemAliceFood.Application.Users.UseCase;

type
  TDeleteUser = class(TUserUseCase)
  public
    procedure Execute(const AToken, AId, ARequestId, AOrigin: string);
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors,
  RhemAliceFood.Domain.Core.Exceptions;

procedure TDeleteUser.Execute(const AToken, AId, ARequestId, AOrigin: string);
begin
  Run(AToken, 'users.write', ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    var
      User: TUserView;
    begin
      if not FRepository.FindUser(RecordId(AId), User) then
        raise ERecordNotFound.Create('not_found');
      if SameText(User.Id, AContext.Identity.UserId) then
        raise ERecordInUse.Create('own_user');
      if FRepository.IsLastAdministrator(User.Id) then
        raise ERecordInUse.Create('last_administrator');
      if FRepository.UserHasHistory(User.Id) then
        raise ERecordInUse.Create('record_in_use');
      FRepository.DeleteUserAccount(User.Id);
      FRepository.Audit('users.delete', User.Id, AContext);
    end);
end;

end.
