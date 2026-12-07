unit RhemAliceFood.Application.Roles.ListPermissions;

interface

uses
  System.SysUtils,
  RhemAliceFood.Application.Core.Access,
  RhemAliceFood.Application.Roles.Types,
  RhemAliceFood.Application.Roles.UseCase;

type
  TListPermissions = class(TRoleUseCase)
  public
    function Execute(const AToken, ARequestId, AOrigin: string): TArray<TPermissionView>;
  end;

implementation

uses
  RhemAliceFood.Application.Roles.Ports;

function TListPermissions.Execute(const AToken, ARequestId, AOrigin: string): TArray<TPermissionView>;
var
  Items: TArray<TPermissionView>;
begin
  Run(AToken, 'roles.read', ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      Items := FRepository.ListPermissions;
    end);
  Result := Items;
end;

end.
