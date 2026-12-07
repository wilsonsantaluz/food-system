unit RhemAliceFood.Desktop.Users.Gateway;

// Contrato HTTP/JSON de usuários, perfis, vínculos, PIN, convite e endereços de acesso.

interface

uses
  System.SysUtils, System.JSON, RhemAliceFood.Desktop.Core.Api;

type
  IUsersGateway = interface
    ['{4D7B2E90-1C68-4A3F-95DB-8E02F6A7C514}']
    // permissions, roles, companies e establishments.
    function Lookups: TJSONObject;
    function Bindings(const AUserId: string): TJSONObject;
    procedure AddBinding(const AUserId, ARoleId, AEstablishmentId: string);
    procedure RemoveBinding(const ABindingId: string);
    procedure ResetPassword(const AUserId, APassword: string);
    // Devolve o PIN em claro, uma única vez.
    function GeneratePin(const AUserId: string): string;
    procedure SetPin(const AUserId, APin: string);
    procedure RevokePin(const AUserId: string);
    procedure DeleteUser(const AUserId: string);
    procedure Invite(const ALogin, ADisplayName, AEmail: string);
    function Deployment(const AEstablishmentId: string): TJSONObject;
  end;

  THttpUsersGateway = class(TInterfacedObject, IUsersGateway)
  private
    FClient: TApiClient;
    FToken: string;
    function UserPath(const AUserId, ASuffix: string): string;
  public
    constructor Create(const AClient: TApiClient; const AToken: string);
    function Lookups: TJSONObject;
    function Bindings(const AUserId: string): TJSONObject;
    procedure AddBinding(const AUserId, ARoleId, AEstablishmentId: string);
    procedure RemoveBinding(const ABindingId: string);
    procedure ResetPassword(const AUserId, APassword: string);
    function GeneratePin(const AUserId: string): string;
    procedure SetPin(const AUserId, APin: string);
    procedure RevokePin(const AUserId: string);
    procedure DeleteUser(const AUserId: string);
    procedure Invite(const ALogin, ADisplayName, AEmail: string);
    function Deployment(const AEstablishmentId: string): TJSONObject;
  end;

// Fotografia da sessão; nil sem login.
function NewUsersGateway(const ASession: TDesktopSession): IUsersGateway;

// Rota de um cadastro em grade (escopo da instalação).
function UsersRoute(const AResource: string): string;

implementation

function NewUsersGateway(const ASession: TDesktopSession): IUsersGateway;
begin
  if (ASession = nil) or (ASession.Token = '') then
    Exit(nil);
  Result := THttpUsersGateway.Create(ASession.Client, ASession.Token);
end;

function Take(const ABody: TJSONObject): string;
begin
  try
    Result := ABody.ToJSON;
  finally
    ABody.Free;
  end;
end;

constructor THttpUsersGateway.Create(const AClient: TApiClient; const AToken: string);
begin
  inherited Create;
  FClient := AClient;
  FToken := AToken;
end;

function THttpUsersGateway.UserPath(const AUserId, ASuffix: string): string;
begin
  Result := '/v1/users/' + AUserId + ASuffix;
end;

function THttpUsersGateway.Lookups: TJSONObject;
begin
  Result := TJSONObject.Create;
  try
    Result.AddPair('permissions', FClient.Get(FToken, '/v1/permissions'));
    Result.AddPair('roles', FClient.Get(FToken, '/v1/roles'));
    Result.AddPair('companies', FClient.Get(FToken, '/v1/companies?page_size=100'));
    Result.AddPair('establishments', FClient.Get(FToken, '/v1/establishments?page_size=100'));
  except
    Result.Free;
    raise;
  end;
end;

function THttpUsersGateway.Bindings(const AUserId: string): TJSONObject;
begin
  Result := FClient.Get(FToken, UserPath(AUserId, '/bindings'));
end;

procedure THttpUsersGateway.AddBinding(const AUserId, ARoleId, AEstablishmentId: string);
var
  Body: TJSONObject;
begin
  Body := TJSONObject.Create.AddPair('user_id', AUserId).AddPair('role_id', ARoleId);
  if AEstablishmentId <> '' then
    Body.AddPair('establishment_id', AEstablishmentId);
  FClient.Post(FToken, '/v1/role-bindings', Take(Body)).Free;
end;

procedure THttpUsersGateway.RemoveBinding(const ABindingId: string);
begin
  FClient.Delete(FToken, '/v1/role-bindings/' + ABindingId);
end;

procedure THttpUsersGateway.ResetPassword(const AUserId, APassword: string);
begin
  FClient.PutNoContent(FToken, UserPath(AUserId, '/password'),
    Take(TJSONObject.Create.AddPair('password', APassword)));
end;

function THttpUsersGateway.GeneratePin(const AUserId: string): string;
var
  Data: TJSONObject;
begin
  Data := FClient.Post(FToken, UserPath(AUserId, '/pin'), '{}');
  try
    Result := JsonText(Data, 'pin');
  finally
    Data.Free;
  end;
end;

procedure THttpUsersGateway.SetPin(const AUserId, APin: string);
begin
  FClient.PutNoContent(FToken, UserPath(AUserId, '/pin'), Take(TJSONObject.Create.AddPair('pin', APin)));
end;

procedure THttpUsersGateway.RevokePin(const AUserId: string);
begin
  FClient.Delete(FToken, UserPath(AUserId, '/pin'));
end;

procedure THttpUsersGateway.DeleteUser(const AUserId: string);
begin
  FClient.Delete(FToken, UserPath(AUserId, ''));
end;

procedure THttpUsersGateway.Invite(const ALogin, ADisplayName, AEmail: string);
begin
  FClient.Post(FToken, '/v1/users/invite', Take(TJSONObject.Create.AddPair('login', ALogin)
    .AddPair('display_name', ADisplayName).AddPair('email', AEmail))).Free;
end;

function THttpUsersGateway.Deployment(const AEstablishmentId: string): TJSONObject;
begin
  Result := FClient.Get(FToken, '/v1/establishments/' + AEstablishmentId + '/deployment');
end;

function UsersRoute(const AResource: string): string;
begin
  Result := '/v1/' + AResource;
end;

end.
