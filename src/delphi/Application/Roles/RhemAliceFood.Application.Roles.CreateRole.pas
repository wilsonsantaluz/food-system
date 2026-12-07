unit RhemAliceFood.Application.Roles.CreateRole;

interface

uses
  System.SysUtils,
  RhemAliceFood.Application.Core.Access,
  RhemAliceFood.Application.Roles.Types,
  RhemAliceFood.Application.Roles.UseCase;

type
  TCreateRole = class(TRoleUseCase)
  public
    function Execute(const AToken: string; const ARole: TRoleView; const ARequestId, AOrigin: string): TRoleView;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors,
  System.StrUtils,
  RhemAliceFood.Application.Identity.Types,
  RhemAliceFood.Application.Roles.Ports,
  RhemAliceFood.Application.Roles.PermissionRules,
  RhemAliceFood.Domain.Rules.Resources;

function TCreateRole.Execute(const AToken: string; const ARole: TRoleView; const ARequestId,
  AOrigin: string): TRoleView;
var
  Created: TRoleView;
begin
  Run(AToken, 'roles.write', ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    var
      Role: TRoleView;
    begin
      Role := ARole;
      if not MatchStr(Role.ScopeKind, ['installation', 'company', 'establishment']) then
        raise ESecurityValidation.Create('invalid_scope_kind');
      if Role.ScopeKind = 'installation' then
      begin
        if Role.CompanyId <> '' then
          raise ESecurityValidation.Create('installation_role_has_no_company');
      end
      else
      begin
        Role.CompanyId := LowerCase(Role.CompanyId);
        if not IsCanonicalId(Role.CompanyId) or not FRepository.CompanyExists(Role.CompanyId) then
          raise ESecurityValidation.Create('invalid_company');
      end;
      Role.Name := CleanName(Role.Name, 80);
      ValidateRolePermissions(Role, FRepository.ListPermissions);
      Role.Id := NewId;
      Role.Active := True;
      Role.Version := 1;
      FRepository.InsertRole(Role);
      FRepository.ReplaceRolePermissions(Role.Id, Role.Permissions);
      FRepository.Audit('roles.create', Role.Id, AContext);
      if not FRepository.FindRole(Role.Id, Created) then
        raise ERecordNotFound.Create('created_row_not_readable');
    end);
  Result := Created;
end;

end.
