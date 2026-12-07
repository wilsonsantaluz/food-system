unit RhemAliceFood.Api.Roles.Controller;

// Rotas de perfis (RBAC):
//   GET  /v1/permissions                       catálogo de permissões atômicas
//   GET|POST /v1/roles, GET|PUT /v1/roles/{id}
//   GET  /v1/users/{id}/bindings, POST /v1/role-bindings, DELETE /v1/role-bindings/{id}

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TRolesController = class(TApiController)
  private
    procedure Permissions(Req: THorseRequest; Res: THorseResponse);
    procedure ListBindings(Req: THorseRequest; Res: THorseResponse);
    procedure CreateBinding(Req: THorseRequest; Res: THorseResponse);
    procedure DeleteBinding(Req: THorseRequest; Res: THorseResponse);
    procedure ListRoles(Req: THorseRequest; Res: THorseResponse);
    procedure CreateRole(Req: THorseRequest; Res: THorseResponse);
    procedure ReadRole(Req: THorseRequest; Res: THorseResponse);
    procedure UpdateRole(Req: THorseRequest; Res: THorseResponse);
  public
    procedure RegisterRoutes; override;
  end;

implementation

uses
  System.SysUtils, System.JSON,
  RhemAliceFood.Domain.Rules.Resources,
  RhemAliceFood.Api.Common,
  RhemAliceFood.Api.Core.RequestContext,
  RhemAliceFood.Application.Roles.Types,
  RhemAliceFood.Application.Roles.ListPermissions,
  RhemAliceFood.Application.Roles.ListRoles,
  RhemAliceFood.Application.Roles.GetRole,
  RhemAliceFood.Application.Roles.CreateRole,
  RhemAliceFood.Application.Roles.UpdateRole,
  RhemAliceFood.Application.Roles.ListRoleBindings,
  RhemAliceFood.Application.Roles.CreateRoleBinding,
  RhemAliceFood.Application.Roles.DeleteRoleBinding;

function RoleJson(const ARole: TRoleView): TJSONObject;
var
  Codes: TJSONArray;
  Code: string;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', ARole.Id);
  Result.AddPair('name', ARole.Name);
  Result.AddPair('scope_kind', ARole.ScopeKind);
  if ARole.CompanyId = '' then
    Result.AddPair('company_id', TJSONNull.Create)
  else
    Result.AddPair('company_id', ARole.CompanyId);
  Result.AddPair('active', TJSONBool.Create(ARole.Active));
  Result.AddPair('protected', TJSONBool.Create(ARole.Protected_));
  Result.AddPair('version', TJSONNumber.Create(ARole.Version));
  Codes := TJSONArray.Create;
  for Code in ARole.Permissions do
    Codes.Add(Code);
  Result.AddPair('permissions', Codes);
end;

function BindingJson(const ABinding: TBindingView): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', ABinding.Id);
  Result.AddPair('user_id', ABinding.UserId);
  Result.AddPair('role_id', ABinding.RoleId);
  Result.AddPair('role_name', ABinding.RoleName);
  Result.AddPair('scope_kind', ABinding.ScopeKind);
  if ABinding.CompanyId = '' then
    Result.AddPair('company_id', TJSONNull.Create)
  else
    Result.AddPair('company_id', ABinding.CompanyId);
  if ABinding.EstablishmentId = '' then
    Result.AddPair('establishment_id', TJSONNull.Create)
  else
    Result.AddPair('establishment_id', ABinding.EstablishmentId);
end;

function ReadPermissions(const ABody: TJSONObject): TArray<string>;
var
  Value, Item: TJSONValue;
begin
  Value := ABody.GetValue('permissions');
  if not (Value is TJSONArray) then
    raise EResourceValidation.Create('invalid_field:permissions');
  Result := nil;
  for Item in TJSONArray(Value) do
  begin
    if not (Item is TJSONString) then
      raise EResourceValidation.Create('invalid_field:permissions');
    Result := Result + [Item.Value];
  end;
end;

procedure TRolesController.RegisterRoutes;
begin
  THorse.Get('/v1/permissions', Permissions);
  THorse.Get('/v1/users/:id/bindings', ListBindings);
  THorse.Post('/v1/role-bindings', CreateBinding);
  THorse.Delete('/v1/role-bindings/:id', DeleteBinding);
  THorse.Get('/v1/roles', ListRoles);
  THorse.Post('/v1/roles', CreateRole);
  THorse.Get('/v1/roles/:id', ReadRole);
  THorse.Put('/v1/roles/:id', UpdateRole);
end;

procedure TRolesController.Permissions(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Permission: TPermissionView;
  Items: TJSONArray;
begin
  Context := TApiRequestContext.Current(Req);
  Items := TJSONArray.Create;
  try
    for Permission in TApiScope.Resolve<TListPermissions>(Req).Execute(BearerToken(Req), Context.RequestId, Context.RemoteIp) do
      Items.AddElement(TJSONObject.Create.AddPair('code', Permission.Code).AddPair('scope_kind', Permission.ScopeKind));
  except
    Items.Free;
    raise;
  end;
  WriteJson(Res, 200, ListEnvelope(Items, 1, Items.Count, Items.Count));
end;

procedure TRolesController.ListBindings(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Binding: TBindingView;
  Items: TJSONArray;
begin
  Context := TApiRequestContext.Current(Req);
  Items := TJSONArray.Create;
  try
    for Binding in TApiScope.Resolve<TListRoleBindings>(Req).Execute(BearerToken(Req), Req.Params['id'], Context.RequestId,
      Context.RemoteIp) do
      Items.AddElement(BindingJson(Binding));
  except
    Items.Free;
    raise;
  end;
  WriteJson(Res, 200, ListEnvelope(Items, 1, Items.Count, Items.Count));
end;

procedure TRolesController.CreateBinding(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
  Binding: TBindingView;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['user_id', 'role_id', 'establishment_id']);
    Binding := TApiScope.Resolve<TCreateRoleBinding>(Req).Execute(BearerToken(Req), TextField(Body, 'user_id'), TextField(Body, 'role_id'),
      TextField(Body, 'establishment_id', True), Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', '/v1/role-bindings/' + Binding.Id);
  WriteJson(Res, 201, BindingJson(Binding));
end;

procedure TRolesController.DeleteBinding(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
begin
  Context := TApiRequestContext.Current(Req);
  TApiScope.Resolve<TDeleteRoleBinding>(Req).Execute(BearerToken(Req), Req.Params['id'], Context.RequestId, Context.RemoteIp);
  WriteNoContent(Res);
end;

procedure TRolesController.ListRoles(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Roles: TArray<TRoleView>;
  Role: TRoleView;
  Items: TJSONArray;
begin
  Context := TApiRequestContext.Current(Req);
  Roles := TApiScope.Resolve<TListRoles>(Req).Execute(BearerToken(Req), QueryValue(Req, 'company_id'), Context.RequestId,
    Context.RemoteIp);
  Items := TJSONArray.Create;
  for Role in Roles do
    Items.AddElement(RoleJson(Role));
  WriteJson(Res, 200, ListEnvelope(Items, 1, Length(Roles), Length(Roles)));
end;

procedure TRolesController.CreateRole(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
  Role: TRoleView;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['name', 'scope_kind', 'company_id', 'permissions']);
    Role := Default(TRoleView);
    Role.Name := TextField(Body, 'name');
    Role.ScopeKind := TextField(Body, 'scope_kind');
    Role.CompanyId := TextField(Body, 'company_id', True);
    Role.Permissions := ReadPermissions(Body);
    Role := TApiScope.Resolve<TCreateRole>(Req).Execute(BearerToken(Req), Role, Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', '/v1/roles/' + Role.Id);
  WriteEtag(Res, Role.Version);
  WriteJson(Res, 201, RoleJson(Role));
end;

procedure TRolesController.ReadRole(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Role: TRoleView;
begin
  Context := TApiRequestContext.Current(Req);
  Role := TApiScope.Resolve<TGetRole>(Req).Execute(BearerToken(Req), Req.Params['id'], Context.RequestId, Context.RemoteIp);
  WriteEtag(Res, Role.Version);
  WriteJson(Res, 200, RoleJson(Role));
end;

procedure TRolesController.UpdateRole(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Expected: Integer;
  Body: TJSONObject;
  Role: TRoleView;
begin
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['name', 'active', 'permissions']);
    Role := Default(TRoleView);
    Role.Id := Req.Params['id'];
    Role.Name := TextField(Body, 'name');
    Role.Active := BoolField(Body, 'active');
    Role.Permissions := ReadPermissions(Body);
    Role := TApiScope.Resolve<TUpdateRole>(Req).Execute(BearerToken(Req), Role, Expected, Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteEtag(Res, Role.Version);
  WriteJson(Res, 200, RoleJson(Role));
end;

end.
