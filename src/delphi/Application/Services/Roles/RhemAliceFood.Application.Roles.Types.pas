unit RhemAliceFood.Application.Roles.Types;

interface

type
  TRoleView = record
    Id, Name, ScopeKind, CompanyId: string;
    Active, Protected_: Boolean;
    Version: Integer;
    Permissions: TArray<string>;
  end;

  TPermissionView = record
    Code, ScopeKind: string;
  end;

  TBindingView = record
    Id, UserId, RoleId, RoleName, ScopeKind, CompanyId, EstablishmentId: string;
  end;

implementation

end.
