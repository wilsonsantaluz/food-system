unit RhemAliceFood.Application.Roles.ListRoleBindings;

interface

uses
  System.SysUtils,
  RhemAliceFood.Application.Core.Access,
  RhemAliceFood.Application.Roles.Types,
  RhemAliceFood.Application.Roles.UseCase;

type
  TListRoleBindings = class(TRoleUseCase)
  public
    function Execute(const AToken, AUserId, ARequestId, AOrigin: string): TArray<TBindingView>;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors,
  RhemAliceFood.Application.Roles.Ports;

function TListRoleBindings.Execute(const AToken, AUserId, ARequestId, AOrigin: string): TArray<TBindingView>;
var
  Items: TArray<TBindingView>;
begin
  Run(AToken, 'users.read', ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    var
      UserId: string;
    begin
      UserId := RecordId(AUserId);
      if not FRepository.UserExists(UserId) then
        raise ERecordNotFound.Create('not_found');
      Items := FRepository.ListBindings(UserId);
    end);
  Result := Items;
end;

end.
