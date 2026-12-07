unit RhemAliceFood.Application.Roles.PermissionRules;

interface

uses
  RhemAliceFood.Application.Roles.Types;

procedure ValidateRolePermissions(const ARole: TRoleView; const AAvailable: TArray<TPermissionView>);

implementation

uses
  System.StrUtils,
  RhemAliceFood.Application.Identity.Types;

procedure ValidateRolePermissions(const ARole: TRoleView; const AAvailable: TArray<TPermissionView>);
var
  Code: string; Permission: TPermissionView;
  Found: Boolean; Seen: TArray<string>;
begin
  Seen := nil;
  for Code in ARole.Permissions do
  begin
    if MatchStr(Code, Seen) then raise ESecurityValidation.Create('duplicate_permission');
    Seen := Seen + [Code];
    Found := False;
    for Permission in AAvailable do
      if Permission.Code = Code then
      begin
        Found := True;
        // Permissão de instalação só em perfil de instalação; de empresa, nunca em perfil de filial.
        if (Permission.ScopeKind = 'installation') and (ARole.ScopeKind <> 'installation') then
          raise ESecurityValidation.Create('permission_scope_mismatch:' + Code);
        if (Permission.ScopeKind = 'company') and (ARole.ScopeKind = 'establishment') then
          raise ESecurityValidation.Create('permission_scope_mismatch:' + Code);
      end;
    if not Found then raise ESecurityValidation.Create('unknown_permission');
  end;
end;

end.
