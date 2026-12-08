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
  RhemAliceFood.Application.Users.Services,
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
  Contexts_: TUserContexts;
  Company: TCompanyContext;
  Ref: TNamedRef;
  Body, Item: TJSONObject;
  Items, Establishments: TJSONArray;
  Code: string;
begin
  Contexts_ := TApiScope.Resolve<TUserService>(Req).GetMyContexts(RequestCaller(Req));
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
  Page, PageSize, Active: Integer;
  UserPage: TUserPage;
  User: TUserView;
  Items: TJSONArray;
begin
  ReadPaging(Req, Page, PageSize, Active);
  UserPage := TApiScope.Resolve<TUserService>(Req).ListUsers(RequestCaller(Req), QueryValue(Req, 'q'), Active, Page, PageSize);
  Items := TJSONArray.Create;
  for User in UserPage.Items do
    Items.AddElement(UserJson(User));
  WriteJson(Res, 200, ListEnvelope(Items, UserPage.Page, UserPage.PageSize, UserPage.Total));
end;

procedure TUsersController.CreateUser(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  User: TUserView;
  Email: string;
begin
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['login', 'display_name', 'password', 'email']);
    Email := '';
    if Body.GetValue('email') is TJSONString then Email := Trim(Body.GetValue('email').Value);
    User := TApiScope.Resolve<TUserService>(Req).CreateUser(RequestCaller(Req), TextField(Body, 'login'), TextField(Body, 'display_name'), TextField(Body, 'password'), Email);
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', '/v1/users/' + User.Id);
  WriteEtag(Res, User.Version);
  WriteJson(Res, 201, UserJson(User));
end;

procedure TUsersController.InviteUser(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  User: TUserView;
begin
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['login', 'display_name', 'email']);
    User := TApiScope.Resolve<TUserService>(Req).InviteUser(RequestCaller(Req), TextField(Body, 'login'), TextField(Body, 'display_name'), Trim(TextField(Body, 'email')));
  finally
    Body.Free;
  end;
  Res.AddHeader('Location', '/v1/users/' + User.Id);
  WriteEtag(Res, User.Version);
  WriteJson(Res, 201, UserJson(User));
end;

procedure TUsersController.ReadUser(Req: THorseRequest; Res: THorseResponse);
var
  User: TUserView;
begin
  User := TApiScope.Resolve<TUserService>(Req).GetUser(RequestCaller(Req), Req.Params['id']);
  WriteEtag(Res, User.Version);
  WriteJson(Res, 200, UserJson(User));
end;

procedure TUsersController.UpdateUser(Req: THorseRequest; Res: THorseResponse);
var
  Expected: Integer;
  Body: TJSONObject;
  User: TUserView;
begin
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['display_name', 'active']);
    User := TApiScope.Resolve<TUserService>(Req).UpdateUser(RequestCaller(Req), Req.Params['id'], TextField(Body, 'display_name'), BoolField(Body, 'active'), Expected);
  finally
    Body.Free;
  end;
  WriteEtag(Res, User.Version);
  WriteJson(Res, 200, UserJson(User));
end;

procedure TUsersController.DeleteUser(Req: THorseRequest; Res: THorseResponse);
begin
  TApiScope.Resolve<TUserService>(Req).DeleteUser(RequestCaller(Req), Req.Params['id']);
  WriteNoContent(Res);
end;

procedure TUsersController.ResetPassword(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
begin
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['password']);
    TApiScope.Resolve<TUserService>(Req).ResetUserPassword(RequestCaller(Req), Req.Params['id'], TextField(Body, 'password'));
  finally
    Body.Free;
  end;
  WriteNoContent(Res);
end;

procedure TUsersController.GeneratePin(Req: THorseRequest; Res: THorseResponse);
var
  Pin: string;
begin
  Pin := TApiScope.Resolve<TUserService>(Req).GeneratePin(RequestCaller(Req), Req.Params['id']);
  // O valor só aparece nesta resposta; a listagem expõe apenas has_pin.
  WriteJson(Res, 201, TJSONObject.Create.AddPair('pin', Pin));
end;

procedure TUsersController.SetPin(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
begin
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['pin']);
    TApiScope.Resolve<TUserService>(Req).SetPin(RequestCaller(Req), Req.Params['id'], TextField(Body, 'pin'));
  finally
    Body.Free;
  end;
  WriteNoContent(Res);
end;

procedure TUsersController.ClearPin(Req: THorseRequest; Res: THorseResponse);
begin
  TApiScope.Resolve<TUserService>(Req).ClearPin(RequestCaller(Req), Req.Params['id']);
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
  TApiScope.Resolve<TUserService>(Req).RequestPasswordReset(Login);
  Response := TJSONObject.Create;
  Response.AddPair('message', 'Se o usuário existir, enviaremos as instruções para o e-mail cadastrado.');
  WriteJson(Res, 202, Response);
end;

procedure TUsersController.ResetPasswordWithToken(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Token, Password: string;
  Response: TJSONObject;
begin
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['token', 'new_password']);
    Token := TextField(Body, 'token');
    Password := TextField(Body, 'new_password');
  finally
    Body.Free;
  end;
  TApiScope.Resolve<TUserService>(Req).CompletePasswordReset(RequestCaller(Req), Token, Password);
  Response := TJSONObject.Create;
  Response.AddPair('message', 'Senha alterada. Entre novamente com a nova senha.');
  WriteJson(Res, 200, Response);
end;

end.
