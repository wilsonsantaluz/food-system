unit RhemAliceFood.Application.Users.ListUsers;

interface

uses
  System.SysUtils,
  RhemAliceFood.Application.Core.Access,
  RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Users.Ports,
  RhemAliceFood.Application.Users.Types,
  RhemAliceFood.Application.Users.UseCase;

type
  TListUsers = class(TUserUseCase)
  public
    function Execute(const AToken, ASearch: string; const AActive, APage, APageSize: Integer;
      const ARequestId, AOrigin: string): TUserPage;
  end;

implementation

uses
  RhemAliceFood.Domain.Rules.Resources;

function TListUsers.Execute(const AToken, ASearch: string; const AActive, APage, APageSize: Integer;
  const ARequestId, AOrigin: string): TUserPage;
var
  Page: TUserPage;
begin
  if (APage < 1) or (APageSize < 1) or (APageSize > 100) or (AActive < -1) or (AActive > 1) or
    (Length(ASearch) > 120) then
    raise EResourceValidation.Create('invalid_filter');
  Run(AToken, 'users.read', ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      Page := FRepository.ListUsers(ASearch, AActive, APage, APageSize);
    end);
  Result := Page;
end;

end.
