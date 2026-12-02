unit RhemAliceFood.Application.Services.Access;

// Casos de uso da etapa 3.1: usuários, perfis (RBAC configurável por permissões
// atômicas), vínculos usuário-perfil-escopo e contextos acessíveis do usuário.
// Gestão exige permissões de instalação (users.* / roles.*). Negar por padrão.

interface

uses
  System.SysUtils, RhemAliceFood.Application.Interfaces.UnitOfWork, RhemAliceFood.Application.Services.Security,
  RhemAliceFood.Application.Services.Records;

type
  TUserView = record
    Id, Login, DisplayName: string;
    Active, HasPin: Boolean;
    Version: Integer;
  end;

  TUserPage = record
    Items: TArray<TUserView>;
    Page, PageSize: Integer;
    Total: Int64;
  end;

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

  TNamedRef = record
    Id, Name: string;
  end;

  TCompanyContext = record
    Id, Name: string;
    Establishments: TArray<TNamedRef>;
  end;

  TUserContexts = record
    UserId, Login, DisplayName: string;
    Installation: Boolean;
    Permissions: TArray<string>;
    Companies: TArray<TCompanyContext>;
  end;

  IAccessRepository = interface
    ['{8C2D41F0-3B6E-4E58-9D1A-27C5B9E0F4A6}']
    function ListUsers(const ASearch: string; const AActive, APage, APageSize: Integer): TUserPage;
    function FindUser(const AId: string; out AUser: TUserView): Boolean;
    procedure InsertUser(const AUser: TUserView; const AHash: string; const ANow: Int64);
    function UpdateUser(const AUser: TUserView; const AExpectedVersion: Integer; const ANow: Int64): Boolean;
    procedure ReplacePassword(const AUserId, AHash: string; const ANow: Int64);
    // Fase 9.9: PIN individual do funcionário (lookup HMAC + hash Argon2id).
    procedure ReplacePin(const AUserId, AHmac, AHash: string; const ANow: Int64);
    procedure ClearPin(const AUserId: string; const ANow: Int64);
    procedure RevokeSessions(const AUserId: string; const ANow: Int64);
    function UserHasHistory(const AUserId: string): Boolean;
    function IsLastAdministrator(const AUserId: string): Boolean;
    procedure DeleteUserAccount(const AUserId: string);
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
    function Contexts(const AUserId: string): TUserContexts;
    procedure Audit(const AAction, AResourceId: string; const AContext: TAccessContext);
  end;

  TAccessService = class
  private
    FWork: IUnitOfWork;
    FRepository: IAccessRepository;
    FAuthorizer: IAuthorizer;
    FSecurity: TSecurityService;
    FHasher: IPasswordHasher;
    FClock: IClock;
    FPinKey: IPinLookupKey;
    function Start(const AToken, APermission, ARequestId, AOrigin: string): TAccessContext;
    procedure Fail(const E: Exception);
    procedure ValidateRole(var ARole: TRoleView);
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IAccessRepository;
      const AAuthorizer: IAuthorizer; ASecurity: TSecurityService; const AHasher: IPasswordHasher;
      const AClock: IClock; const APinKey: IPinLookupKey = nil);
    destructor Destroy; override;
    function ListUsers(const AToken, ASearch: string; const AActive, APage, APageSize: Integer;
      const ARequestId, AOrigin: string): TUserPage;
    function ReadUser(const AToken, AId, ARequestId, AOrigin: string): TUserView;
    function CreateUser(const AToken, ALogin, ADisplayName, APassword, ARequestId, AOrigin: string): TUserView;
    function UpdateUser(const AToken, AId, ADisplayName: string; const AActive: Boolean;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TUserView;
    procedure ResetPassword(const AToken, AId, APassword, ARequestId, AOrigin: string);
    // Fase 9.9: gera um PIN aleatório de seis dígitos (CSPRNG) e o devolve uma única vez;
    // SetPin mantém a compatibilidade administrativa, ClearPin revoga.
    function GeneratePin(const AToken, AId, ARequestId, AOrigin: string): string;
    procedure SetPin(const AToken, AId, APin, ARequestId, AOrigin: string);
    procedure ClearPin(const AToken, AId, ARequestId, AOrigin: string);
    // Exclusão definitiva: bloqueada para usuário com histórico ou último administrador.
    procedure DeleteUser(const AToken, AId, ARequestId, AOrigin: string);
    function ListPermissions(const AToken, ARequestId, AOrigin: string): TArray<TPermissionView>;
    function ListRoles(const AToken, ACompanyId, ARequestId, AOrigin: string): TArray<TRoleView>;
    function ReadRole(const AToken, AId, ARequestId, AOrigin: string): TRoleView;
    function CreateRole(const AToken: string; const ARole: TRoleView; const ARequestId, AOrigin: string): TRoleView;
    function UpdateRole(const AToken: string; const ARole: TRoleView; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string): TRoleView;
    function ListBindings(const AToken, AUserId, ARequestId, AOrigin: string): TArray<TBindingView>;
    function CreateBinding(const AToken, AUserId, ARoleId, AEstablishmentId, ARequestId, AOrigin: string): TBindingView;
    procedure DeleteBinding(const AToken, AId, ARequestId, AOrigin: string);
    function Contexts(const AToken, ARequestId, AOrigin: string): TUserContexts;
  end;

  IAccessServiceFactory = interface
    ['{5A9E0C37-61D2-4B8F-A4E3-90C7D21F6B58}']
    function CreateAccessService: TAccessService;
  end;

function NewId: string;

implementation

uses
  System.StrUtils, System.Hash, RhemAliceFood.Domain.Exceptions, RhemAliceFood.Domain.Rules.Resources,
  RhemAliceFood.Domain.Rules.Terminals, RhemAliceFood.Infrastructure.Security.Random;

function NewId: string;
begin
  Result := LowerCase(Copy(GUIDToString(TGUID.NewGuid), 2, 36));
end;

function CleanName(const AText: string; const AMax: Integer): string;
var C: Char;
begin
  Result := Trim(AText);
  if (Result = '') or (Length(Result) > AMax) then raise ESecurityValidation.Create('invalid_name');
  for C in Result do
    if Ord(C) < 32 then raise ESecurityValidation.Create('invalid_name');
end;

function RequireId(const AText: string): string;
begin
  Result := LowerCase(AText);
  if not IsCanonicalId(Result) then raise ERecordNotFound.Create('not_found');
end;

constructor TAccessService.Create(const AWork: IUnitOfWork; const ARepository: IAccessRepository;
  const AAuthorizer: IAuthorizer; ASecurity: TSecurityService; const AHasher: IPasswordHasher;
  const AClock: IClock; const APinKey: IPinLookupKey);
begin
  inherited Create;
  FWork := AWork; FRepository := ARepository; FAuthorizer := AAuthorizer;
  FSecurity := ASecurity; FHasher := AHasher; FClock := AClock; FPinKey := APinKey;
end;

destructor TAccessService.Destroy;
begin
  FSecurity.Free;
  inherited;
end;

procedure TAccessService.Fail(const E: Exception);
begin
  if not FWork.IsActive then Exit;
  if (E is EAccessForbidden) or (E is ESessionDenied) then FWork.Commit
  else FWork.Rollback;
end;

function TAccessService.Start(const AToken, APermission, ARequestId, AOrigin: string): TAccessContext;
var Identity: TSessionIdentity; Scope: TRecordScope;
begin
  Identity := FSecurity.Authenticate(AToken, AOrigin, ARequestId);
  FWork.BeginTransaction;
  try
    Scope := Default(TRecordScope); // gestão de acesso: somente vínculos de instalação
    Result := FAuthorizer.Demand(Identity, APermission, Scope, False, ARequestId, AOrigin);
  except
    on E: Exception do begin Fail(E); raise; end;
  end;
end;

function TAccessService.ListUsers(const AToken, ASearch: string; const AActive, APage, APageSize: Integer;
  const ARequestId, AOrigin: string): TUserPage;
begin
  if (APage < 1) or (APageSize < 1) or (APageSize > 100) or (AActive < -1) or (AActive > 1) or
    (Length(ASearch) > 120) then raise EResourceValidation.Create('invalid_filter');
  Start(AToken, 'users.read', ARequestId, AOrigin);
  try
    Result := FRepository.ListUsers(ASearch, AActive, APage, APageSize);
    FWork.Commit;
  except on E: Exception do begin Fail(E); raise; end; end;
end;

function TAccessService.ReadUser(const AToken, AId, ARequestId, AOrigin: string): TUserView;
begin
  Start(AToken, 'users.read', ARequestId, AOrigin);
  try
    if not FRepository.FindUser(RequireId(AId), Result) then raise ERecordNotFound.Create('not_found');
    FWork.Commit;
  except on E: Exception do begin Fail(E); raise; end; end;
end;

function TAccessService.CreateUser(const AToken, ALogin, ADisplayName, APassword, ARequestId,
  AOrigin: string): TUserView;
var Context: TAccessContext; User: TUserView; Hash: string;
begin
  User.Login := TSecurityService.NormalizeLogin(ALogin);
  User.DisplayName := CleanName(ADisplayName, 160);
  TSecurityService.ValidatePassword(APassword);
  User.Id := NewId; User.Active := True; User.Version := 1;
  // Hash Argon2id antes de abrir a transação (operação lenta por projeto).
  Hash := FHasher.HashPassword(APassword);
  Context := Start(AToken, 'users.write', ARequestId, AOrigin);
  try
    FRepository.InsertUser(User, Hash, FClock.UnixSeconds);
    FRepository.Audit('users.create', User.Id, Context);
    if not FRepository.FindUser(User.Id, Result) then raise ERecordNotFound.Create('created_row_not_readable');
    FWork.Commit;
  except on E: Exception do begin Fail(E); raise; end; end;
end;

function TAccessService.UpdateUser(const AToken, AId, ADisplayName: string; const AActive: Boolean;
  const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TUserView;
var Context: TAccessContext; User: TUserView; Now: Int64;
begin
  Context := Start(AToken, 'users.write', ARequestId, AOrigin);
  try
    if not FRepository.FindUser(RequireId(AId), User) then raise ERecordNotFound.Create('not_found');
    if User.Version <> AExpectedVersion then raise ERecordConflict.Create('version_conflict');
    if not AActive and (User.Id = Context.Identity.UserId) then
      raise ESecurityValidation.Create('cannot_deactivate_self');
    User.DisplayName := CleanName(ADisplayName, 160);
    User.Active := AActive;
    Now := FClock.UnixSeconds;
    if not FRepository.UpdateUser(User, AExpectedVersion, Now) then raise ERecordConflict.Create('version_conflict');
    // Usuário inativado perde as sessões imediatamente.
    if not AActive then FRepository.RevokeSessions(User.Id, Now);
    FRepository.Audit('users.update', User.Id, Context);
    if not FRepository.FindUser(User.Id, Result) then raise ERecordNotFound.Create('updated_row_not_readable');
    FWork.Commit;
  except on E: Exception do begin Fail(E); raise; end; end;
end;

procedure TAccessService.ResetPassword(const AToken, AId, APassword, ARequestId, AOrigin: string);
var Context: TAccessContext; User: TUserView; Hash: string; Now: Int64;
begin
  TSecurityService.ValidatePassword(APassword);
  Hash := FHasher.HashPassword(APassword);
  Context := Start(AToken, 'users.write', ARequestId, AOrigin);
  try
    if not FRepository.FindUser(RequireId(AId), User) then raise ERecordNotFound.Create('not_found');
    Now := FClock.UnixSeconds;
    FRepository.ReplacePassword(User.Id, Hash, Now);
    FRepository.RevokeSessions(User.Id, Now);
    FRepository.Audit('users.password_reset', User.Id, Context);
    FWork.Commit;
  except on E: Exception do begin Fail(E); raise; end; end;
end;

function TAccessService.GeneratePin(const AToken, AId, ARequestId, AOrigin: string): string;
var
  Context: TAccessContext;
  User: TUserView;
  Hash: string;
  Attempt: Integer;
begin
  if (FPinKey = nil) or not FPinKey.Available then
    raise ESecurityValidation.Create('pin_key_unavailable');
  Context := Start(AToken, 'users.write', ARequestId, AOrigin);
  try
    if not FRepository.FindUser(RequireId(AId), User) then raise ERecordNotFound.Create('not_found');
    Result := '';
    Hash := '';
    for Attempt := 1 to 25 do
    begin
      Result := TSecureRandom.Digits(6);
      if Hash = '' then Hash := FHasher.HashPassword(Result);
      try
        // Unicidade no escopo do lookup (instalação); colisão repete a geração.
        FRepository.ReplacePin(User.Id, FPinKey.Hmac(Result), Hash, FClock.UnixSeconds);
        Break;
      except
        on E: ERecordDuplicate do
          if Attempt = 25 then raise ESecurityValidation.Create('pin_generation_failed');
      end;
    end;
    FRepository.Audit('users.pin_generated', User.Id, Context);
    FWork.Commit;
  except on E: Exception do begin Fail(E); raise; end; end;
end;

procedure TAccessService.SetPin(const AToken, AId, APin, ARequestId, AOrigin: string);
var
  Context: TAccessContext;
  User: TUserView;
  Hash: string;
begin
  // PIN do garçom: 6 dígitos; o lookup HMAC acha o funcionário e o Argon2id confirma.
  if not TTerminalRules.ValidPin(APin) then
    raise ESecurityValidation.Create('invalid_field:pin');
  if (FPinKey = nil) or not FPinKey.Available then
    raise ESecurityValidation.Create('pin_key_unavailable');
  Hash := FHasher.HashPassword(APin);
  Context := Start(AToken, 'users.write', ARequestId, AOrigin);
  try
    if not FRepository.FindUser(RequireId(AId), User) then raise ERecordNotFound.Create('not_found');
    try
      FRepository.ReplacePin(User.Id, FPinKey.Hmac(APin), Hash, FClock.UnixSeconds);
    except
      // ux_users_pin_hmac: PIN individual na instalação (não revela de quem é).
      on E: ERecordDuplicate do raise ESecurityValidation.Create('pin_in_use');
    end;
    FRepository.Audit('users.pin_set', User.Id, Context);
    FWork.Commit;
  except on E: Exception do begin Fail(E); raise; end; end;
end;

procedure TAccessService.DeleteUser(const AToken, AId, ARequestId, AOrigin: string);
var
  Context: TAccessContext;
  User: TUserView;
begin
  Context := Start(AToken, 'users.write', ARequestId, AOrigin);
  try
    if not FRepository.FindUser(RequireId(AId), User) then raise ERecordNotFound.Create('not_found');
    if SameText(User.Id, Context.Identity.UserId) then
      raise ERecordInUse.Create('own_user');
    if FRepository.IsLastAdministrator(User.Id) then
      raise ERecordInUse.Create('last_administrator');
    if FRepository.UserHasHistory(User.Id) then
      raise ERecordInUse.Create('record_in_use');
    FRepository.DeleteUserAccount(User.Id);
    FRepository.Audit('users.delete', User.Id, Context);
    FWork.Commit;
  except on E: Exception do begin Fail(E); raise; end; end;
end;

procedure TAccessService.ClearPin(const AToken, AId, ARequestId, AOrigin: string);
var Context: TAccessContext; User: TUserView;
begin
  Context := Start(AToken, 'users.write', ARequestId, AOrigin);
  try
    if not FRepository.FindUser(RequireId(AId), User) then raise ERecordNotFound.Create('not_found');
    FRepository.ClearPin(User.Id, FClock.UnixSeconds);
    FRepository.Audit('users.pin_clear', User.Id, Context);
    FWork.Commit;
  except on E: Exception do begin Fail(E); raise; end; end;
end;

function TAccessService.ListPermissions(const AToken, ARequestId, AOrigin: string): TArray<TPermissionView>;
begin
  Start(AToken, 'roles.read', ARequestId, AOrigin);
  try
    Result := FRepository.ListPermissions;
    FWork.Commit;
  except on E: Exception do begin Fail(E); raise; end; end;
end;

function TAccessService.ListRoles(const AToken, ACompanyId, ARequestId, AOrigin: string): TArray<TRoleView>;
begin
  Start(AToken, 'roles.read', ARequestId, AOrigin);
  try
    if ACompanyId <> '' then RequireId(ACompanyId);
    Result := FRepository.ListRoles(LowerCase(ACompanyId));
    FWork.Commit;
  except on E: Exception do begin Fail(E); raise; end; end;
end;

function TAccessService.ReadRole(const AToken, AId, ARequestId, AOrigin: string): TRoleView;
begin
  Start(AToken, 'roles.read', ARequestId, AOrigin);
  try
    if not FRepository.FindRole(RequireId(AId), Result) then raise ERecordNotFound.Create('not_found');
    FWork.Commit;
  except on E: Exception do begin Fail(E); raise; end; end;
end;

procedure TAccessService.ValidateRole(var ARole: TRoleView);
var
  Available: TArray<TPermissionView>; Code: string; Permission: TPermissionView;
  Found: Boolean; Seen: TArray<string>;
begin
  ARole.Name := CleanName(ARole.Name, 80);
  Available := FRepository.ListPermissions;
  Seen := nil;
  for Code in ARole.Permissions do
  begin
    if MatchStr(Code, Seen) then raise ESecurityValidation.Create('duplicate_permission');
    Seen := Seen + [Code];
    Found := False;
    for Permission in Available do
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

function TAccessService.CreateRole(const AToken: string; const ARole: TRoleView;
  const ARequestId, AOrigin: string): TRoleView;
var Context: TAccessContext; Role: TRoleView;
begin
  Context := Start(AToken, 'roles.write', ARequestId, AOrigin);
  try
    Role := ARole;
    if not MatchStr(Role.ScopeKind, ['installation', 'company', 'establishment']) then
      raise ESecurityValidation.Create('invalid_scope_kind');
    if Role.ScopeKind = 'installation' then
    begin
      if Role.CompanyId <> '' then raise ESecurityValidation.Create('installation_role_has_no_company');
    end
    else
    begin
      Role.CompanyId := LowerCase(Role.CompanyId);
      if not IsCanonicalId(Role.CompanyId) or not FRepository.CompanyExists(Role.CompanyId) then
        raise ESecurityValidation.Create('invalid_company');
    end;
    ValidateRole(Role);
    Role.Id := NewId; Role.Active := True; Role.Version := 1;
    FRepository.InsertRole(Role);
    FRepository.ReplaceRolePermissions(Role.Id, Role.Permissions);
    FRepository.Audit('roles.create', Role.Id, Context);
    if not FRepository.FindRole(Role.Id, Result) then raise ERecordNotFound.Create('created_row_not_readable');
    FWork.Commit;
  except on E: Exception do begin Fail(E); raise; end; end;
end;

function TAccessService.UpdateRole(const AToken: string; const ARole: TRoleView;
  const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TRoleView;
var Context: TAccessContext; Role: TRoleView;
begin
  Context := Start(AToken, 'roles.write', ARequestId, AOrigin);
  try
    if not FRepository.FindRole(RequireId(ARole.Id), Role) then raise ERecordNotFound.Create('not_found');
    // O perfil do administrador inicial é protegido para evitar perda total de acesso.
    if Role.Protected_ then raise ESecurityValidation.Create('protected_role');
    if Role.Version <> AExpectedVersion then raise ERecordConflict.Create('version_conflict');
    Role.Name := ARole.Name; Role.Active := ARole.Active; Role.Permissions := ARole.Permissions;
    ValidateRole(Role);
    if not FRepository.UpdateRole(Role, AExpectedVersion) then raise ERecordConflict.Create('version_conflict');
    FRepository.ReplaceRolePermissions(Role.Id, Role.Permissions);
    FRepository.Audit('roles.update', Role.Id, Context);
    if not FRepository.FindRole(Role.Id, Result) then raise ERecordNotFound.Create('updated_row_not_readable');
    FWork.Commit;
  except on E: Exception do begin Fail(E); raise; end; end;
end;

function TAccessService.ListBindings(const AToken, AUserId, ARequestId, AOrigin: string): TArray<TBindingView>;
var User: TUserView;
begin
  Start(AToken, 'users.read', ARequestId, AOrigin);
  try
    if not FRepository.FindUser(RequireId(AUserId), User) then raise ERecordNotFound.Create('not_found');
    Result := FRepository.ListBindings(User.Id);
    FWork.Commit;
  except on E: Exception do begin Fail(E); raise; end; end;
end;

function TAccessService.CreateBinding(const AToken, AUserId, ARoleId, AEstablishmentId, ARequestId,
  AOrigin: string): TBindingView;
var Context: TAccessContext; User: TUserView; Role: TRoleView; Binding: TBindingView; CompanyId: string;
begin
  Context := Start(AToken, 'users.write', ARequestId, AOrigin);
  try
    if not FRepository.FindUser(RequireId(AUserId), User) then raise ESecurityValidation.Create('invalid_user');
    if not FRepository.FindRole(LowerCase(ARoleId), Role) then raise ESecurityValidation.Create('invalid_role');
    if not Role.Active then raise ESecurityValidation.Create('inactive_role');
    Binding := Default(TBindingView);
    Binding.Id := NewId; Binding.UserId := User.Id; Binding.RoleId := Role.Id;
    Binding.ScopeKind := Role.ScopeKind; Binding.CompanyId := Role.CompanyId;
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
    FRepository.Audit('users.binding_create', Binding.Id, Context);
    if not FRepository.FindBinding(Binding.Id, Result) then raise ERecordNotFound.Create('created_row_not_readable');
    FWork.Commit;
  except on E: Exception do begin Fail(E); raise; end; end;
end;

procedure TAccessService.DeleteBinding(const AToken, AId, ARequestId, AOrigin: string);
var Context: TAccessContext; Binding: TBindingView;
begin
  Context := Start(AToken, 'users.write', ARequestId, AOrigin);
  try
    if not FRepository.FindBinding(RequireId(AId), Binding) then raise ERecordNotFound.Create('not_found');
    // Nunca remover o último vínculo ao perfil do administrador inicial.
    if (Binding.RoleId = FRepository.InitialRoleId) and (FRepository.CountInitialRoleBindings <= 1) then
      raise ESecurityValidation.Create('last_administrator_binding');
    FRepository.DeleteBinding(Binding.Id);
    FRepository.Audit('users.binding_delete', Binding.Id, Context);
    FWork.Commit;
  except on E: Exception do begin Fail(E); raise; end; end;
end;

function TAccessService.Contexts(const AToken, ARequestId, AOrigin: string): TUserContexts;
var Identity: TSessionIdentity;
begin
  // Qualquer usuário autenticado pode consultar os próprios contextos.
  Identity := FSecurity.Authenticate(AToken, AOrigin, ARequestId);
  FWork.BeginTransaction;
  try
    Result := FRepository.Contexts(Identity.UserId);
    Result.UserId := Identity.UserId; Result.Login := Identity.Login;
    Result.DisplayName := Identity.DisplayName;
    FWork.Commit;
  except on E: Exception do begin Fail(E); raise; end; end;
end;

end.
