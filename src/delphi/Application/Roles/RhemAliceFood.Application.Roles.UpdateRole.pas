unit RhemAliceFood.Application.Roles.UpdateRole;

interface

uses
  System.SysUtils,
  RhemAliceFood.Application.Core.Access,
  RhemAliceFood.Application.Roles.Types,
  RhemAliceFood.Application.Roles.UseCase;

type
  TUpdateRole = class(TRoleUseCase)
  public
    function Execute(const AToken: string; const ARole: TRoleView; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string): TRoleView;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors,
  RhemAliceFood.Application.Identity.Types,
  RhemAliceFood.Application.Roles.Ports,
  RhemAliceFood.Application.Roles.PermissionRules;

function TUpdateRole.Execute(const AToken: string; const ARole: TRoleView; const AExpectedVersion: Integer;
  const ARequestId, AOrigin: string): TRoleView;
var
  Updated: TRoleView;
begin
  Run(AToken, 'roles.write', ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    var
      Role: TRoleView;
    begin
      if not FRepository.FindRole(RecordId(ARole.Id), Role) then
        raise ERecordNotFound.Create('not_found');
      // O perfil do administrador inicial é protegido para evitar perda total de acesso.
      if Role.Protected_ then
        raise ESecurityValidation.Create('protected_role');
      if Role.Version <> AExpectedVersion then
        raise ERecordConflict.Create('version_conflict');
      Role.Name := CleanName(ARole.Name, 80);
      Role.Active := ARole.Active;
      Role.Permissions := ARole.Permissions;
      ValidateRolePermissions(Role, FRepository.ListPermissions);
      if not FRepository.UpdateRole(Role, AExpectedVersion) then
        raise ERecordConflict.Create('version_conflict');
      FRepository.ReplaceRolePermissions(Role.Id, Role.Permissions);
      FRepository.Audit('roles.update', Role.Id, AContext);
      if not FRepository.FindRole(Role.Id, Updated) then
        raise ERecordNotFound.Create('updated_row_not_readable');
    end);
  Result := Updated;
end;

end.
