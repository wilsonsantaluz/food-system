unit RhemAliceFood.Api.Users.Controller;

// Rotas de usuários:
//   GET  /v1/me/contexts                       empresas/filiais e permissões do usuário logado
//   GET|POST /v1/users, POST /v1/users/invite, GET|PUT|DELETE /v1/users/{id}
//   PUT  /v1/users/{id}/password, POST|PUT|DELETE /v1/users/{id}/pin
//   POST /v1/password/forgot, POST /v1/password/reset
// Autenticação, autorização e auditoria são dos casos de uso (token recebido da rota).

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TUsersController = class(TApiController)
  private
    procedure Contexts(Req: THorseRequest; Res: THorseResponse);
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
    procedure ForgotPassword(Req: THorseRequest; Res: THorseResponse);
    procedure ResetPasswordWithToken(Req: THorseRequest; Res: THorseResponse);
  public
    procedure RegisterRoutes; override;
  end;

implementation

uses
  System.SysUtils, System.JSON,
  RhemAliceFood.Api.Core.Http,
  RhemAliceFood.Api.Core.RequestContext,
  RhemAliceFood.Application.Users.Types,
  RhemAliceFood.Application.Users.ListUsers,
  RhemAliceFood.Application.Users.GetUser,
  RhemAliceFood.Application.Users.CreateUser,
  RhemAliceFood.Application.Users.InviteUser,
  RhemAliceFood.Application.Users.UpdateUser,
  RhemAliceFood.Application.Users.DeleteUser,
  RhemAliceFood.Application.Users.ResetUserPassword,
  RhemAliceFood.Application.Users.RequestPasswordReset,
  RhemAliceFood.Application.Users.CompletePasswordReset,
  RhemAliceFood.Application.Users.GeneratePin,
  RhemAliceFood.Application.Users.SetPin,
  RhemAliceFood.Application.Users.ClearPin,
  RhemAliceFood.Application.Users.GetMyContexts;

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

procedure TUsersController.RegisterRoutes;
begin
  THorse.Get('/v1/me/contexts', Contexts);
  THorse.Get('/v1/users', ListUsers);
  THorse.Post('/v1/users', CreateUser);
  THorse.Post('/v1/users/invite', InviteUser);
  THorse.Get('/v1/users/:id', ReadUser);
  THorse.Put('/v1/users/:id', UpdateUser);
  THorse.Delete('/v1/users/:id', DeleteUser);
  THorse.Put('/v1/users/:id/password', ResetPassword);
  THorse.Post('/v1/users/:id/pin', GeneratePin);
  THorse.Put('/v1/users/:id/pin', SetPin);
  THorse.Delete('/v1/users/:id/pin', ClearPin);
  THorse.Post('/v1/password/forgot', ForgotPassword);
  THorse.Post('/v1/password/reset', ResetPasswordWithToken);
end;

procedure TUsersController.Contexts(Req: THorseRequest; Res: THorseResponse);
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
  Contexts_ := TApiScope.Resolve<TGetMyContexts>(Req).Execute(BearerToken(Req), Context.RequestId, Context.RemoteIp);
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

procedure TUsersController.ListUsers(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Page, PageSize, Active: Integer;
  UserPage: TUserPage;
  User: TUserView;
  Items: TJSONArray;
begin
  Context := TApiRequestContext.Current(Req);
  ReadPaging(Req, Page, PageSize, Active);
  UserPage := TApiScope.Resolve<TListUsers>(Req).Execute(BearerToken(Req), QueryValue(Req, 'q'), Active, Page, PageSize,
    Context.RequestId, Context.RemoteIp);
  Items := TJSONArray.Create;
  for User in UserPage.Items do
    Items.AddElement(UserJson(User));
  WriteJson(Res, 200, ListEnvelope(Items, UserPage.Page, UserPage.PageSize, UserPage.Total));
end;

procedure TUsersController.CreateUser(Req: THorseRequest; Res: THorseResponse);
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
    User := TApiScope.Resolve<TCreateUser>(Req).Execute(BearerToken(Req), TextField(Body, 'login'), TextField(Body, 'display_name'),
      TextField(Body, 'password'), Email, Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', '/v1/users/' + User.Id);
  WriteEtag(Res, User.Version);
  WriteJson(Res, 201, UserJson(User));
end;

procedure TUsersController.InviteUser(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
  User: TUserView;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['login', 'display_name', 'email']);
    User := TApiScope.Resolve<TInviteUser>(Req).Execute(BearerToken(Req), TextField(Body, 'login'),
      TextField(Body, 'display_name'), Trim(TextField(Body, 'email')),
      Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', '/v1/users/' + User.Id);
  WriteEtag(Res, User.Version);
  WriteJson(Res, 201, UserJson(User));
end;

procedure TUsersController.ReadUser(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  User: TUserView;
begin
  Context := TApiRequestContext.Current(Req);
  User := TApiScope.Resolve<TGetUser>(Req).Execute(BearerToken(Req), Req.Params['id'], Context.RequestId, Context.RemoteIp);
  WriteEtag(Res, User.Version);
  WriteJson(Res, 200, UserJson(User));
end;

procedure TUsersController.UpdateUser(Req: THorseRequest; Res: THorseResponse);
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
    User := TApiScope.Resolve<TUpdateUser>(Req).Execute(BearerToken(Req), Req.Params['id'], TextField(Body, 'display_name'),
      BoolField(Body, 'active'), Expected, Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteEtag(Res, User.Version);
  WriteJson(Res, 200, UserJson(User));
end;

procedure TUsersController.DeleteUser(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
begin
  Context := TApiRequestContext.Current(Req);
  TApiScope.Resolve<TDeleteUser>(Req).Execute(BearerToken(Req), Req.Params['id'], Context.RequestId, Context.RemoteIp);
  WriteNoContent(Res);
end;

procedure TUsersController.ResetPassword(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['password']);
    TApiScope.Resolve<TResetUserPassword>(Req).Execute(BearerToken(Req), Req.Params['id'], TextField(Body, 'password'),
      Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteNoContent(Res);
end;

procedure TUsersController.GeneratePin(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Pin: string;
begin
  Context := TApiRequestContext.Current(Req);
  Pin := TApiScope.Resolve<TGeneratePin>(Req).Execute(BearerToken(Req), Req.Params['id'], Context.RequestId, Context.RemoteIp);
  // O valor só aparece nesta resposta; a listagem expõe apenas has_pin.
  WriteJson(Res, 201, TJSONObject.Create.AddPair('pin', Pin));
end;

procedure TUsersController.SetPin(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['pin']);
    TApiScope.Resolve<TSetPin>(Req).Execute(BearerToken(Req), Req.Params['id'], TextField(Body, 'pin'),
      Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteNoContent(Res);
end;

procedure TUsersController.ClearPin(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
begin
  Context := TApiRequestContext.Current(Req);
  TApiScope.Resolve<TClearPin>(Req).Execute(BearerToken(Req), Req.Params['id'], Context.RequestId, Context.RemoteIp);
  WriteNoContent(Res);
end;

procedure TUsersController.ForgotPassword(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Login: string;
  Response: TJSONObject;
begin
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['login']);
    Login := TextField(Body, 'login');
  finally
    Body.Free;
  end;
  TApiScope.Resolve<TRequestPasswordReset>(Req).Execute(Login);
  Response := TJSONObject.Create;
  Response.AddPair('message', 'Se o usuário existir, enviaremos as instruções para o e-mail cadastrado.');
  WriteJson(Res, 202, Response);
end;

procedure TUsersController.ResetPasswordWithToken(Req: THorseRequest; Res: THorseResponse);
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
  TApiScope.Resolve<TCompletePasswordReset>(Req).Execute(Token, Password, Context.RequestId, Context.RemoteIp);
  Response := TJSONObject.Create;
  Response.AddPair('message', 'Senha alterada. Entre novamente com a nova senha.');
  WriteJson(Res, 200, Response);
end;

end.
