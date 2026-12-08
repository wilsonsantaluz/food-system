unit RhemAliceFood.Roles.Tests;

// Casos de uso de perfis e vínculos com fakes (sem banco).

interface

uses
  DUnitX.TestFramework, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Roles.Types, RhemAliceFood.Application.Roles.Ports;

type
  TRolesFakeWork = class(TInterfacedObject, IUnitOfWork)
  public
    Active: Boolean;
    Commits, Rollbacks: Integer;
    procedure BeginTransaction;
    procedure Commit;
    procedure Rollback;
    function IsActive: Boolean;
  end;

  TRolesFakeAccess = class(TInterfacedObject, IAuthorizer, ISessionAuthenticator)
  public
    function Demand(const AIdentity: TSessionIdentity; const APermission: string;
      const AScope: TRecordScope; const ABranchRead: Boolean;
      const ARequestId, AOrigin: string): TAccessContext;
    function Authenticate(const AToken, AOrigin, ARequestId: string): TSessionIdentity;
  end;

  TFakeRoleRepository = class(TInterfacedObject, IRoleRepository)
  public
    Binding: TBindingView;
    InitialBindings, Deleted: Integer;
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

  {$M+}
  [TestFixture]
  TRoleUseCaseTests = class
  private
    FWork: TRolesFakeWork;
    FWorkRef: IUnitOfWork;
    FRepository: TFakeRoleRepository;
    FRepositoryRef: IRoleRepository;
    procedure DeleteBinding;
  public
    [Setup] procedure Setup;
    [TearDown] procedure TearDown;
  published
    [Test] procedure KeepsLastAdministratorBinding;
    [Test] procedure DeletesBindingWhenAnotherAdministratorRemains;
    [Test] procedure InstallationPermissionRejectedOnEstablishmentRole;
  end;
  {$M-}

implementation

uses
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Roles.Services, RhemAliceFood.Application.Core.Service,
  RhemAliceFood.Application.Roles.PermissionRules;

const
  BindingId = '11111111-1111-4111-8111-111111111111';

procedure TRolesFakeWork.BeginTransaction;
begin
  Active := True;
end;

procedure TRolesFakeWork.Commit;
begin
  Active := False;
  Inc(Commits);
end;

procedure TRolesFakeWork.Rollback;
begin
  Active := False;
  Inc(Rollbacks);
end;

function TRolesFakeWork.IsActive: Boolean;
begin
  Result := Active;
end;

function TRolesFakeAccess.Demand(const AIdentity: TSessionIdentity; const APermission: string;
  const AScope: TRecordScope; const ABranchRead: Boolean; const ARequestId, AOrigin: string): TAccessContext;
begin
  Result := Default(TAccessContext);
  Result.Identity := AIdentity;
  Result.Permission := APermission;
end;

function TRolesFakeAccess.Authenticate(const AToken, AOrigin, ARequestId: string): TSessionIdentity;
begin
  Result := Default(TSessionIdentity);
end;

function TFakeRoleRepository.UserExists(const AUserId: string): Boolean;
begin
  Result := True;
end;

function TFakeRoleRepository.ListPermissions: TArray<TPermissionView>;
begin
  Result := nil;
end;

function TFakeRoleRepository.ListRoles(const ACompanyId: string): TArray<TRoleView>;
begin
  Result := nil;
end;

function TFakeRoleRepository.FindRole(const AId: string; out ARole: TRoleView): Boolean;
begin
  Result := False;
end;

procedure TFakeRoleRepository.InsertRole(const ARole: TRoleView);
begin
end;

function TFakeRoleRepository.UpdateRole(const ARole: TRoleView; const AExpectedVersion: Integer): Boolean;
begin
  Result := True;
end;

procedure TFakeRoleRepository.ReplaceRolePermissions(const ARoleId: string; const APermissions: TArray<string>);
begin
end;

function TFakeRoleRepository.ListBindings(const AUserId: string): TArray<TBindingView>;
begin
  Result := nil;
end;

function TFakeRoleRepository.FindBinding(const AId: string; out ABinding: TBindingView): Boolean;
begin
  ABinding := Binding;
  Result := True;
end;

procedure TFakeRoleRepository.InsertBinding(const ABinding: TBindingView);
begin
end;

procedure TFakeRoleRepository.DeleteBinding(const AId: string);
begin
  Inc(Deleted);
end;

function TFakeRoleRepository.InitialRoleId: string;
begin
  Result := 'initial';
end;

function TFakeRoleRepository.CountInitialRoleBindings: Integer;
begin
  Result := InitialBindings;
end;

function TFakeRoleRepository.EstablishmentCompany(const AEstablishmentId: string; out ACompanyId: string): Boolean;
begin
  ACompanyId := '';
  Result := False;
end;

function TFakeRoleRepository.CompanyExists(const ACompanyId: string): Boolean;
begin
  Result := True;
end;

procedure TFakeRoleRepository.Audit(const AAction, AResourceId: string; const AContext: TAccessContext);
begin
end;

procedure TRoleUseCaseTests.Setup;
begin
  FWork := TRolesFakeWork.Create;
  FWorkRef := FWork;
  FRepository := TFakeRoleRepository.Create;
  FRepositoryRef := FRepository;
  FRepository.Binding.Id := BindingId;
  FRepository.Binding.RoleId := 'initial';
end;

procedure TRoleUseCaseTests.TearDown;
begin
  FRepositoryRef := nil;
  FWorkRef := nil;
end;

procedure TRoleUseCaseTests.DeleteBinding;
var
  Service: TRoleService;
  Access: TRolesFakeAccess;
begin
  Access := TRolesFakeAccess.Create;
  Service := TRoleService.Create(FWorkRef, FRepositoryRef, Access, Access);
  try
    Service.DeleteRoleBinding(TCaller.Create('token', 'request', 'origin'), BindingId);
  finally
    Service.Free;
  end;
end;

procedure TRoleUseCaseTests.KeepsLastAdministratorBinding;
begin
  FRepository.InitialBindings := 1;
  Assert.WillRaise(procedure begin DeleteBinding; end, ESecurityValidation);
  Assert.AreEqual(0, FRepository.Deleted);
  Assert.AreEqual(1, FWork.Rollbacks);
end;

procedure TRoleUseCaseTests.DeletesBindingWhenAnotherAdministratorRemains;
begin
  FRepository.InitialBindings := 2;
  DeleteBinding;
  Assert.AreEqual(1, FRepository.Deleted);
  Assert.AreEqual(1, FWork.Commits);
end;

procedure TRoleUseCaseTests.InstallationPermissionRejectedOnEstablishmentRole;
begin
  Assert.WillRaise(
    procedure
    var
      Role: TRoleView;
      Permission: TPermissionView;
    begin
      Role := Default(TRoleView);
      Role.ScopeKind := 'establishment';
      Role.Permissions := ['users.write'];
      Permission.Code := 'users.write';
      Permission.ScopeKind := 'installation';
      ValidateRolePermissions(Role, [Permission]);
    end, ESecurityValidation);
end;

initialization
  TDUnitX.RegisterTestFixture(TRoleUseCaseTests);
end.
