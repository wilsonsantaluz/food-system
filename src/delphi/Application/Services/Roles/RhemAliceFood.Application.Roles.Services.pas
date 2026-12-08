unit RhemAliceFood.Application.Roles.Services;

// Fluxo comum: autenticar -> transação -> autorizar (instalação) -> executar -> commit.

interface

uses
  System.SysUtils,
  RhemAliceFood.Application.Core.Access,
  RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Roles.Ports,
  RhemAliceFood.Application.Core.Service,
  RhemAliceFood.Application.Roles.Types;

type
  TRoleService = class
  strict private
    FAuthorizer: IAuthorizer;
    FSessions: ISessionAuthenticator;
    FWork: IUnitOfWork;
    FRepository: IRoleRepository;
    // Gestão de acesso: somente vínculos de instalação.
    procedure Run(const AToken, APermission, ARequestId, AOrigin: string; const AAction: TProc<TAccessContext>);
    // Transação sem sessão (fluxos públicos e consultas do próprio usuário).
    procedure InTransaction(const AAction: TProc);
    function Authenticate(const AToken, AOrigin, ARequestId: string): TSessionIdentity;
    // Id normalizado; ERecordNotFound quando não é um UUID.
    class function RecordId(const AId: string): string; static;
    class function NewId: string; static;
    class function CleanName(const AText: string; const AMax: Integer): string; static;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IRoleRepository;
      const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
    destructor Destroy; override;
    function CreateRole(const ACaller: TCaller; const ARole: TRoleView): TRoleView;
    function CreateRoleBinding(const ACaller: TCaller; const AUserId: string; const ARoleId: string; const AEstablishmentId: string): TBindingView;
    procedure DeleteRoleBinding(const ACaller: TCaller; const AId: string);
    function GetRole(const ACaller: TCaller; const AId: string): TRoleView;
    function ListPermissions(const ACaller: TCaller): TArray<TPermissionView>;
    function ListRoleBindings(const ACaller: TCaller; const AUserId: string): TArray<TBindingView>;
    function ListRoles(const ACaller: TCaller; const ACompanyId: string): TArray<TRoleView>;
    function UpdateRole(const ACaller: TCaller; const ARole: TRoleView; const AExpectedVersion: Integer): TRoleView;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors,
  RhemAliceFood.Application.Core.Transactions,
  RhemAliceFood.Application.Identity.Types,
  RhemAliceFood.Domain.Core.Formats,
  System.StrUtils,
  RhemAliceFood.Application.Roles.PermissionRules;

constructor TRoleService.Create(const AWork: IUnitOfWork; const ARepository: IRoleRepository;
  const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create;
  FWork := AWork;
  FRepository := ARepository;
  FAuthorizer := AAuthorizer;
  FSessions := ASessions;
end;

destructor TRoleService.Destroy;
begin
  FSessions := nil;
  FAuthorizer := nil;
  FRepository := nil;
  FWork := nil;
  inherited;
end;

function TRoleService.Authenticate(const AToken, AOrigin, ARequestId: string): TSessionIdentity;
begin
  Result := FSessions.Authenticate(AToken, AOrigin, ARequestId);
end;

procedure TRoleService.InTransaction(const AAction: TProc);
begin
  FWork.BeginTransaction;
  try
    AAction();
    FWork.Commit;
  except
    on E: Exception do
    begin
      EndFailedTransaction(FWork, E);
      raise;
    end;
  end;
end;

procedure TRoleService.Run(const AToken, APermission, ARequestId, AOrigin: string;
  const AAction: TProc<TAccessContext>);
var
  Identity: TSessionIdentity;
begin
  Identity := Authenticate(AToken, AOrigin, ARequestId);
  InTransaction(
    procedure
    begin
      AAction(FAuthorizer.Demand(Identity, APermission, Default(TRecordScope), False, ARequestId, AOrigin));
    end);
end;

class function TRoleService.RecordId(const AId: string): string;
begin
  Result := LowerCase(AId);
  if not IsCanonicalId(Result) then
    raise ERecordNotFound.Create('not_found');
end;

class function TRoleService.NewId: string;
begin
  Result := LowerCase(Copy(GUIDToString(TGUID.NewGuid), 2, 36));
end;

class function TRoleService.CleanName(const AText: string; const AMax: Integer): string;
var
  C: Char;
begin
  Result := Trim(AText);
  if (Result = '') or (Length(Result) > AMax) then
    raise ESecurityValidation.Create('invalid_name');
  for C in Result do
    if Ord(C) < 32 then
      raise ESecurityValidation.Create('invalid_name');
end;

function TRoleService.CreateRole(const ACaller: TCaller; const ARole: TRoleView): TRoleView;
var
  Created: TRoleView;
begin
  Run(ACaller.Token, 'roles.write', ACaller.RequestId, ACaller.Origin,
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

function TRoleService.CreateRoleBinding(const ACaller: TCaller; const AUserId: string; const ARoleId: string; const AEstablishmentId: string): TBindingView;
var
  Created: TBindingView;
begin
  Run(ACaller.Token, 'users.write', ACaller.RequestId, ACaller.Origin,
    procedure(AContext: TAccessContext)
    var
      Role: TRoleView;
      Binding: TBindingView;
      UserId, CompanyId: string;
    begin
      UserId := RecordId(AUserId);
      if not FRepository.UserExists(UserId) then
        raise ESecurityValidation.Create('invalid_user');
      if not FRepository.FindRole(LowerCase(ARoleId), Role) then
        raise ESecurityValidation.Create('invalid_role');
      if not Role.Active then
        raise ESecurityValidation.Create('inactive_role');
      Binding := Default(TBindingView);
      Binding.Id := NewId;
      Binding.UserId := UserId;
      Binding.RoleId := Role.Id;
      Binding.ScopeKind := Role.ScopeKind;
      Binding.CompanyId := Role.CompanyId;
      // O escopo do vínculo deriva do perfil; filial precisa pertencer à empresa do perfil.
      if Role.ScopeKind = 'establishment' then
      begin
        if not FRepository.EstablishmentCompany(LowerCase(AEstablishmentId), CompanyId) or
          (CompanyId <> Role.CompanyId) then
          raise ESecurityValidation.Create('invalid_establishment');
        Binding.EstablishmentId := LowerCase(AEstablishmentId);
      end
      else if AEstablishmentId <> '' then
        raise ESecurityValidation.Create('establishment_not_allowed_for_role');
      FRepository.InsertBinding(Binding);
      FRepository.Audit('users.binding_create', Binding.Id, AContext);
      if not FRepository.FindBinding(Binding.Id, Created) then
        raise ERecordNotFound.Create('created_row_not_readable');
    end);
  Result := Created;
end;

procedure TRoleService.DeleteRoleBinding(const ACaller: TCaller; const AId: string);
begin
  Run(ACaller.Token, 'users.write', ACaller.RequestId, ACaller.Origin,
    procedure(AContext: TAccessContext)
    var
      Binding: TBindingView;
    begin
      if not FRepository.FindBinding(RecordId(AId), Binding) then
        raise ERecordNotFound.Create('not_found');
      // Nunca remover o último vínculo ao perfil do administrador inicial.
      if (Binding.RoleId = FRepository.InitialRoleId) and (FRepository.CountInitialRoleBindings <= 1) then
        raise ESecurityValidation.Create('last_administrator_binding');
      FRepository.DeleteBinding(Binding.Id);
      FRepository.Audit('users.binding_delete', Binding.Id, AContext);
    end);
end;

function TRoleService.GetRole(const ACaller: TCaller; const AId: string): TRoleView;
var
  Role: TRoleView;
begin
  Run(ACaller.Token, 'roles.read', ACaller.RequestId, ACaller.Origin,
    procedure(AContext: TAccessContext)
    begin
      if not FRepository.FindRole(RecordId(AId), Role) then
        raise ERecordNotFound.Create('not_found');
    end);
  Result := Role;
end;

function TRoleService.ListPermissions(const ACaller: TCaller): TArray<TPermissionView>;
var
  Items: TArray<TPermissionView>;
begin
  Run(ACaller.Token, 'roles.read', ACaller.RequestId, ACaller.Origin,
    procedure(AContext: TAccessContext)
    begin
      Items := FRepository.ListPermissions;
    end);
  Result := Items;
end;

function TRoleService.ListRoleBindings(const ACaller: TCaller; const AUserId: string): TArray<TBindingView>;
var
  Items: TArray<TBindingView>;
begin
  Run(ACaller.Token, 'users.read', ACaller.RequestId, ACaller.Origin,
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

function TRoleService.ListRoles(const ACaller: TCaller; const ACompanyId: string): TArray<TRoleView>;
var
  Items: TArray<TRoleView>;
begin
  Run(ACaller.Token, 'roles.read', ACaller.RequestId, ACaller.Origin,
    procedure(AContext: TAccessContext)
    begin
      if ACompanyId <> '' then
        RecordId(ACompanyId);
      Items := FRepository.ListRoles(LowerCase(ACompanyId));
    end);
  Result := Items;
end;

function TRoleService.UpdateRole(const ACaller: TCaller; const ARole: TRoleView; const AExpectedVersion: Integer): TRoleView;
var
  Updated: TRoleView;
begin
  Run(ACaller.Token, 'roles.write', ACaller.RequestId, ACaller.Origin,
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
