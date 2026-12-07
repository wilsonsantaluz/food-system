unit RhemAliceFood.Application.Roles.GetRole;

interface

uses
  System.SysUtils,
  RhemAliceFood.Application.Core.Access,
  RhemAliceFood.Application.Roles.Types,
  RhemAliceFood.Application.Roles.UseCase;

type
  TGetRole = class(TRoleUseCase)
  public
    function Execute(const AToken, AId, ARequestId, AOrigin: string): TRoleView;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors,
  RhemAliceFood.Application.Roles.Ports;

function TGetRole.Execute(const AToken, AId, ARequestId, AOrigin: string): TRoleView;
var
  Role: TRoleView;
begin
  Run(AToken, 'roles.read', ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      if not FRepository.FindRole(RecordId(AId), Role) then
        raise ERecordNotFound.Create('not_found');
    end);
  Result := Role;
end;

end.
