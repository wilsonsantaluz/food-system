unit RhemAliceFood.Application.Users.GetUser;

interface

uses
  System.SysUtils,
  RhemAliceFood.Application.Core.Access,
  RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Users.Ports,
  RhemAliceFood.Application.Users.Types,
  RhemAliceFood.Application.Users.UseCase;

type
  TGetUser = class(TUserUseCase)
  public
    function Execute(const AToken, AId, ARequestId, AOrigin: string): TUserView;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors;

function TGetUser.Execute(const AToken, AId, ARequestId, AOrigin: string): TUserView;
var
  User: TUserView;
begin
  Run(AToken, 'users.read', ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      if not FRepository.FindUser(RecordId(AId), User) then
        raise ERecordNotFound.Create('not_found');
    end);
  Result := User;
end;

end.
