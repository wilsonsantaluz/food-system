unit RhemAliceFood.Api.Users.Controller;

// Rotas HTTP da gestão de acesso (etapa 3.1):
//   GET  /v1/me/contexts                       empresas/filiais e permissões do usuário logado
//   GET  /v1/permissions                       catálogo de permissões atômicas
//   GET|POST /v1/users, GET|PUT /v1/users/{id}, PUT /v1/users/{id}/password
//   PUT|DELETE /v1/users/{id}/pin              PIN individual do garçom (Fase 9.7)
//   GET  /v1/users/{id}/bindings, POST /v1/role-bindings, DELETE /v1/role-bindings/{id}
//   GET|POST /v1/roles, GET|PUT /v1/roles/{id}
// Autenticação, autorização e auditoria são do TAccessService (token recebido da rota).

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TAccessController = class(TApiController)
  private
    procedure Contexts(Req: THorseRequest; Res: THorseResponse);
    procedure Permissions(Req: THorseRequest; Res: THorseResponse);
    procedure ListUsers(Req: THorseRequest; Res: THorseResponse);
    procedure CreateUser(Req: THorseRequest; Res: THorseResponse);
    procedure InviteUser(Req: THorseRequest; Res: THorseResponse);
    procedure ReadUser(Req: THorseRequest; Res: THorseResponse);
    procedure UpdateUser(Req: THorseRequest; Res: THorseResponse);
    procedure DeleteUser(Req: THorseRequest; Res: THorseResponse);
    procedure ResetPassword(Req: THorseRequest; Res: THorseResponse);
    procedure GeneratePin(Req: THorseRequest; Res: THorseResponse);
    procedure SetPin(Req: THorseRequest; Res: THorseResponse);
    procedure ClearPin(Req: THorseRequest; Res: THorseResponse);
    procedure ListBindings(Req: THorseRequest; Res: THorseResponse);
    procedure CreateBinding(Req: THorseRequest; Res: THorseResponse);
    procedure DeleteBinding(Req: THorseRequest; Res: THorseResponse);
    procedure ListRoles(Req: THorseRequest; Res: THorseResponse);
    procedure CreateRole(Req: THorseRequest; Res: THorseResponse);
    procedure ReadRole(Req: THorseRequest; Res: THorseResponse);
    procedure UpdateRole(Req: THorseRequest; Res: THorseResponse);
    procedure ForgotPassword(Req: THorseRequest; Res: THorseResponse);
    procedure ResetPasswordWithToken(Req: THorseRequest; Res: THorseResponse);
  public
    procedure RegisterRoutes; override;
  end;

implementation

uses
  System.SysUtils, System.JSON, RhemAliceFood.Domain.Rules.Resources,
  RhemAliceFood.Application.Services.Access, RhemAliceFood.Api.Common,
  RhemAliceFood.Api.Core.RequestContext;

function UserJson(const AUser: TUserView): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AUser.Id);
  Result.AddPair('login', AUser.Login);
  Result.AddPair('display_name', AUser.DisplayName);
  Result.AddPair('email', AUser.Email);
  Result.AddPair('active', TJSONBool.Create(AUser.Active));
  Result.AddPair('has_pin', TJSONBool.Create(AUser.HasPin));
  Result.AddPair('version', TJSONNumber.Create(AUser.Version));
end;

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

function Service(const ARequest: THorseRequest): TAccessService;
begin
  Result := TApiScope.Resolve<TAccessService>(ARequest);
end;

procedure TAccessController.RegisterRoutes;
begin
  THorse.Get('/v1/me/contexts', Contexts);
  THorse.Get('/v1/permissions', Permissions);
  THorse.Get('/v1/users', ListUsers);
  THorse.Post('/v1/users', CreateUser);
  THorse.Post('/v1/users/invite', InviteUser);
  THorse.Get('/v1/users/:id', ReadUser);
  THorse.Put('/v1/users/:id', UpdateUser);
  THorse.Delete('/v1/users/:id', DeleteUser);
  THorse.Put('/v1/users/:id/password', ResetPassword);
  // Fase 9.9: POST gera o PIN aleatório e devolve o valor uma única vez.
  THorse.Post('/v1/users/:id/pin', GeneratePin);
  THorse.Put('/v1/users/:id/pin', SetPin);
  THorse.Delete('/v1/users/:id/pin', ClearPin);
  THorse.Get('/v1/users/:id/bindings', ListBindings);
  THorse.Post('/v1/role-bindings', CreateBinding);
  THorse.Delete('/v1/role-bindings/:id', DeleteBinding);
  THorse.Get('/v1/roles', ListRoles);
  THorse.Post('/v1/roles', CreateRole);
  THorse.Get('/v1/roles/:id', ReadRole);
  THorse.Put('/v1/roles/:id', UpdateRole);
  // Recuperação pública: resposta genérica e token de uso único.
  THorse.Post('/v1/password/forgot', ForgotPassword);
  THorse.Post('/v1/password/reset', ResetPasswordWithToken);
end;

procedure TAccessController.ForgotPassword(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
  Login: string;
  Response: TJSONObject;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['login']);
    Login := TextField(Body, 'login');
  finally
    Body.Free;
  end;
  Service(Req).RequestPasswordReset(Login, Context.RequestId, Context.RemoteIp);
  Response := TJSONObject.Create;
  Response.AddPair('message', 'Se o usuário existir, enviaremos as instruções para o e-mail cadastrado.');
  WriteJson(Res, 202, Response);
end;

procedure TAccessController.ResetPasswordWithToken(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
  Token, Password: string;
  Response: TJSONObject;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['token', 'new_password']);
    Token := TextField(Body, 'token');
    Password := TextField(Body, 'new_password');
  finally
    Body.Free;
  end;
  Service(Req).CompletePasswordReset(Token, Password, Context.RequestId, Context.RemoteIp);
  Response := TJSONObject.Create;
  Response.AddPair('message', 'Senha alterada. Entre novamente com a nova senha.');
  WriteJson(Res, 200, Response);
end;

procedure TAccessController.Contexts(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Contexts_: TUserContexts;
  Company: TCompanyContext;
  Ref: TNamedRef;
  Body, Item: TJSONObject;
  Items, Establishments: TJSONArray;
  Code: string;
begin
  Context := TApiRequestContext.Current(Req);
  Contexts_ := Service(Req).Contexts(BearerToken(Req), Context.RequestId, Context.RemoteIp);
  Body := TJSONObject.Create;
  Body.AddPair('user_id', Contexts_.UserId);
  Body.AddPair('login', Contexts_.Login);
  Body.AddPair('display_name', Contexts_.DisplayName);
  Body.AddPair('installation', TJSONBool.Create(Contexts_.Installation));
  Items := TJSONArray.Create;
  for Code in Contexts_.Permissions do
    Items.Add(Code);
  Body.AddPair('permissions', Items);
  Items := TJSONArray.Create;
  for Company in Contexts_.Companies do
  begin
    Item := TJSONObject.Create;
    Item.AddPair('id', Company.Id);
    Item.AddPair('name', Company.Name);
    Establishments := TJSONArray.Create;
    for Ref in Company.Establishments do
      Establishments.AddElement(TJSONObject.Create.AddPair('id', Ref.Id).AddPair('name', Ref.Name));
    Item.AddPair('establishments', Establishments);
    Items.AddElement(Item);
  end;
  Body.AddPair('companies', Items);
  WriteJson(Res, 200, Body);
end;

procedure TAccessController.Permissions(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Permission: TPermissionView;
  Items: TJSONArray;
begin
  Context := TApiRequestContext.Current(Req);
  Items := TJSONArray.Create;
  try
    for Permission in Service(Req).ListPermissions(BearerToken(Req), Context.RequestId, Context.RemoteIp) do
      Items.AddElement(TJSONObject.Create.AddPair('code', Permission.Code).AddPair('scope_kind', Permission.ScopeKind));
  except
    Items.Free;
    raise;
  end;
  WriteJson(Res, 200, ListEnvelope(Items, 1, Items.Count, Items.Count));
end;

procedure TAccessController.ListUsers(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Page, PageSize, Active: Integer;
  UserPage: TUserPage;
  User: TUserView;
  Items: TJSONArray;
begin
  Context := TApiRequestContext.Current(Req);
  ReadPaging(Req, Page, PageSize, Active);
  UserPage := Service(Req).ListUsers(BearerToken(Req), QueryValue(Req, 'q'), Active, Page, PageSize,
    Context.RequestId, Context.RemoteIp);
  Items := TJSONArray.Create;
  for User in UserPage.Items do
    Items.AddElement(UserJson(User));
  WriteJson(Res, 200, ListEnvelope(Items, UserPage.Page, UserPage.PageSize, UserPage.Total));
end;

procedure TAccessController.CreateUser(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
  User: TUserView;
  Email: string;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['login', 'display_name', 'password', 'email']);
    Email := '';
    if Body.GetValue('email') is TJSONString then Email := Trim(Body.GetValue('email').Value);
    User := Service(Req).CreateUser(BearerToken(Req), TextField(Body, 'login'), TextField(Body, 'display_name'),
      TextField(Body, 'password'), Context.RequestId, Context.RemoteIp, Email);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', '/v1/users/' + User.Id);
  WriteEtag(Res, User.Version);
  WriteJson(Res, 201, UserJson(User));
end;

procedure TAccessController.InviteUser(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
  User: TUserView;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['login', 'display_name', 'email']);
    User := Service(Req).InviteUser(BearerToken(Req), TextField(Body, 'login'),
      TextField(Body, 'display_name'), Trim(TextField(Body, 'email')),
      Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', '/v1/users/' + User.Id);
  WriteEtag(Res, User.Version);
  WriteJson(Res, 201, UserJson(User));
end;

procedure TAccessController.ReadUser(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  User: TUserView;
begin
  Context := TApiRequestContext.Current(Req);
  User := Service(Req).ReadUser(BearerToken(Req), Req.Params['id'], Context.RequestId, Context.RemoteIp);
  WriteEtag(Res, User.Version);
  WriteJson(Res, 200, UserJson(User));
end;

procedure TAccessController.UpdateUser(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Expected: Integer;
  Body: TJSONObject;
  User: TUserView;
begin
  Context := TApiRequestContext.Current(Req);
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['display_name', 'active']);
    User := Service(Req).UpdateUser(BearerToken(Req), Req.Params['id'], TextField(Body, 'display_name'),
      BoolField(Body, 'active'), Expected, Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteEtag(Res, User.Version);
  WriteJson(Res, 200, UserJson(User));
end;

procedure TAccessController.DeleteUser(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
begin
  Context := TApiRequestContext.Current(Req);
  Service(Req).DeleteUser(BearerToken(Req), Req.Params['id'], Context.RequestId, Context.RemoteIp);
  WriteNoContent(Res);
end;

procedure TAccessController.ResetPassword(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['password']);
    Service(Req).ResetPassword(BearerToken(Req), Req.Params['id'], TextField(Body, 'password'),
      Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteNoContent(Res);
end;

procedure TAccessController.GeneratePin(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Pin: string;
begin
  Context := TApiRequestContext.Current(Req);
  Pin := Service(Req).GeneratePin(BearerToken(Req), Req.Params['id'], Context.RequestId, Context.RemoteIp);
  // O valor só aparece nesta resposta; a listagem expõe apenas has_pin.
  WriteJson(Res, 201, TJSONObject.Create.AddPair('pin', Pin));
end;

procedure TAccessController.SetPin(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['pin']);
    Service(Req).SetPin(BearerToken(Req), Req.Params['id'], TextField(Body, 'pin'),
      Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteNoContent(Res);
end;

procedure TAccessController.ClearPin(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
begin
  Context := TApiRequestContext.Current(Req);
  Service(Req).ClearPin(BearerToken(Req), Req.Params['id'], Context.RequestId, Context.RemoteIp);
  WriteNoContent(Res);
end;

procedure TAccessController.ListBindings(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Binding: TBindingView;
  Items: TJSONArray;
begin
  Context := TApiRequestContext.Current(Req);
  Items := TJSONArray.Create;
  try
    for Binding in Service(Req).ListBindings(BearerToken(Req), Req.Params['id'], Context.RequestId,
      Context.RemoteIp) do
      Items.AddElement(BindingJson(Binding));
  except
    Items.Free;
    raise;
  end;
  WriteJson(Res, 200, ListEnvelope(Items, 1, Items.Count, Items.Count));
end;

procedure TAccessController.CreateBinding(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
  Binding: TBindingView;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['user_id', 'role_id', 'establishment_id']);
    Binding := Service(Req).CreateBinding(BearerToken(Req), TextField(Body, 'user_id'), TextField(Body, 'role_id'),
      TextField(Body, 'establishment_id', True), Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', '/v1/role-bindings/' + Binding.Id);
  WriteJson(Res, 201, BindingJson(Binding));
end;

procedure TAccessController.DeleteBinding(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
begin
  Context := TApiRequestContext.Current(Req);
  Service(Req).DeleteBinding(BearerToken(Req), Req.Params['id'], Context.RequestId, Context.RemoteIp);
  WriteNoContent(Res);
end;

procedure TAccessController.ListRoles(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Roles: TArray<TRoleView>;
  Role: TRoleView;
  Items: TJSONArray;
begin
  Context := TApiRequestContext.Current(Req);
  Roles := Service(Req).ListRoles(BearerToken(Req), QueryValue(Req, 'company_id'), Context.RequestId,
    Context.RemoteIp);
  Items := TJSONArray.Create;
  for Role in Roles do
    Items.AddElement(RoleJson(Role));
  WriteJson(Res, 200, ListEnvelope(Items, 1, Length(Roles), Length(Roles)));
end;

procedure TAccessController.CreateRole(Req: THorseRequest; Res: THorseResponse);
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
    Role := Service(Req).CreateRole(BearerToken(Req), Role, Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', '/v1/roles/' + Role.Id);
  WriteEtag(Res, Role.Version);
  WriteJson(Res, 201, RoleJson(Role));
end;

procedure TAccessController.ReadRole(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Role: TRoleView;
begin
  Context := TApiRequestContext.Current(Req);
  Role := Service(Req).ReadRole(BearerToken(Req), Req.Params['id'], Context.RequestId, Context.RemoteIp);
  WriteEtag(Res, Role.Version);
  WriteJson(Res, 200, RoleJson(Role));
end;

procedure TAccessController.UpdateRole(Req: THorseRequest; Res: THorseResponse);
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
    Role := Service(Req).UpdateRole(BearerToken(Req), Role, Expected, Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteEtag(Res, Role.Version);
  WriteJson(Res, 200, RoleJson(Role));
end;

end.
