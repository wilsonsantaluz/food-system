unit RhemAliceFood.Application.Roles.Ports;

interface

uses
  RhemAliceFood.Application.Core.Access,
  RhemAliceFood.Application.Roles.Types;

type
  IRoleRepository = interface
    ['{2F7B9D14-6C05-4A8E-B3D1-58E4A0C79F62}']
    function UserExists(const AUserId: string): Boolean;
    function ListPermissions: TArray<TPermissionView>;
    function ListRoles(const ACompanyId: string): TArray<TRoleView>;
    function FindRole(const AId: string; out ARole: TRoleView): Boolean;
    procedure InsertRole(const ARole: TRoleView);
    function UpdateRole(const ARole: TRoleView; const AExpectedVersion: Integer): Boolean;
    procedure ReplaceRolePermissions(const ARoleId: string; const APermissions: TArray<string>);
    function ListBindings(const AUserId: string): TArray<TBindingView>;
    function FindBinding(const AId: string; out ABinding: TBindingView): Boolean;
    procedure InsertBinding(const ABinding: TBindingView);
    procedure DeleteBinding(const AId: string);
    function InitialRoleId: string;
    function CountInitialRoleBindings: Integer;
    function EstablishmentCompany(const AEstablishmentId: string; out ACompanyId: string): Boolean;
    function CompanyExists(const ACompanyId: string): Boolean;
    procedure Audit(const AAction, AResourceId: string; const AContext: TAccessContext);
  end;

implementation

end.
