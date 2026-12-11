unit RhemAliceFood.Application.People.StaffRoleService;

// Funções da equipe (por empresa). Consulta com staff_roles.read; gravação com staff_roles.write.

interface

uses
  RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.RecordService,
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.People.StaffRole;

type
  TStaffRoleService = class(TRecordService<TStaffRoleData, TStaffRole>)
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TStaffRole>;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
  end;

  TStaffAssignmentService = class(TRecordService<TStaffAssignmentData, TStaffAssignment>)
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TStaffAssignment>;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
  end;

implementation

constructor TStaffRoleService.Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TStaffRole>;
  const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
var
  Policy: TRecordPolicy;
begin
  Policy := Default(TRecordPolicy);
  Policy.ReadPermission := 'staff_roles.read';
  Policy.WritePermission := 'staff_roles.write';
  Policy.Audit := 'staff_roles';
  Policy.BranchRead := True;
  Policy.SortFields := ['code', 'name', 'commissioned'];
  inherited Create(AWork, ARepository, Policy, ADirectory, AAuthorizer, ASessions);
end;

constructor TStaffAssignmentService.Create(const AWork: IUnitOfWork;
  const ARepository: IScopedRepository<TStaffAssignment>; const ADirectory: IScopeDirectory;
  const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
var
  Policy: TRecordPolicy;
begin
  Policy := Default(TRecordPolicy);
  Policy.ReadPermission := 'staff_roles.read';
  Policy.WritePermission := 'staff_roles.write';
  Policy.Audit := 'staff_assignments';
  Policy.BranchRead := True;
  Policy.SortFields := ['user_id', 'staff_role_id'];
  inherited Create(AWork, ARepository, Policy, ADirectory, AAuthorizer, ASessions);
end;

end.
