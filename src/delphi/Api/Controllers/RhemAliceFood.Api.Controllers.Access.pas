unit RhemAliceFood.Api.Controllers.Access;

// Rotas HTTP da etapa 3.1 (gestão de acesso):
//   GET  /v1/me/contexts                       empresas/filiais e permissões do usuário logado
//   GET  /v1/permissions                       catálogo de permissões atômicas
//   GET|POST /v1/users, GET|PUT /v1/users/{id}, PUT /v1/users/{id}/password
//   GET  /v1/users/{id}/bindings, POST /v1/role-bindings, DELETE /v1/role-bindings/{id}
//   GET|POST /v1/roles, GET|PUT /v1/roles/{id}

interface

uses
  System.SysUtils, IdCustomHTTPServer, RhemAliceFood.Api.Controllers.Base, RhemAliceFood.Application.Services.Access;

type
  TAccessController = class(TApiController)
  private
    FFactory: IAccessServiceFactory;
    FPort: Word;
  public
    constructor Create(const AFactory: IAccessServiceFactory; const APort: Word);
    function Handle(ARequest: TIdHTTPRequestInfo; AResponse: TIdHTTPResponseInfo;
      const ARequestId: string): Boolean; override;
  end;

implementation

uses
  System.JSON, RhemAliceFood.Domain.Rules.Resources, RhemAliceFood.Application.Services.Records,
  RhemAliceFood.Application.Services.Security, RhemAliceFood.Api.Common;

function UserJson(const AUser: TUserView): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AUser.Id); Result.AddPair('login', AUser.Login);
  Result.AddPair('display_name', AUser.DisplayName);
  Result.AddPair('active', TJSONBool.Create(AUser.Active));
  Result.AddPair('version', TJSONNumber.Create(AUser.Version));
end;

function RoleJson(const ARole: TRoleView): TJSONObject;
var Codes: TJSONArray; Code: string;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', ARole.Id); Result.AddPair('name', ARole.Name);
  Result.AddPair('scope_kind', ARole.ScopeKind);
  if ARole.CompanyId = '' then Result.AddPair('company_id', TJSONNull.Create)
  else Result.AddPair('company_id', ARole.CompanyId);
  Result.AddPair('active', TJSONBool.Create(ARole.Active));
  Result.AddPair('protected', TJSONBool.Create(ARole.Protected_));
  Result.AddPair('version', TJSONNumber.Create(ARole.Version));
  Codes := TJSONArray.Create;
  for Code in ARole.Permissions do Codes.Add(Code);
  Result.AddPair('permissions', Codes);
end;

function BindingJson(const ABinding: TBindingView): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', ABinding.Id); Result.AddPair('user_id', ABinding.UserId);
  Result.AddPair('role_id', ABinding.RoleId); Result.AddPair('role_name', ABinding.RoleName);
  Result.AddPair('scope_kind', ABinding.ScopeKind);
  if ABinding.CompanyId = '' then Result.AddPair('company_id', TJSONNull.Create)
  else Result.AddPair('company_id', ABinding.CompanyId);
  if ABinding.EstablishmentId = '' then Result.AddPair('establishment_id', TJSONNull.Create)
  else Result.AddPair('establishment_id', ABinding.EstablishmentId);
end;

function ReadPermissions(const ABody: TJSONObject): TArray<string>;
var Value: TJSONValue; Item: TJSONValue;
begin
  Value := ABody.GetValue('permissions');
  if not (Value is TJSONArray) then raise EResourceValidation.Create('invalid_field:permissions');
  Result := nil;
  for Item in TJSONArray(Value) do
  begin
    if not (Item is TJSONString) then raise EResourceValidation.Create('invalid_field:permissions');
    Result := Result + [Item.Value];
  end;
end;

constructor TAccessController.Create(const AFactory: IAccessServiceFactory; const APort: Word);
begin
  inherited Create;
  FFactory := AFactory; FPort := APort;
end;

function TAccessController.Handle(ARequest: TIdHTTPRequestInfo; AResponse: TIdHTTPResponseInfo;
  const ARequestId: string): Boolean;
var
  Segments: TArray<string>;
  Token, Origin, Method, Resource: string;
  Service: TAccessService;
  Body, Item: TJSONObject;
  Items, Establishments: TJSONArray;
  UserPage: TUserPage;
  User: TUserView;
  Role: TRoleView;
  Roles: TArray<TRoleView>;
  Binding: TBindingView;
  Permission: TPermissionView;
  Contexts: TUserContexts;
  Company: TCompanyContext;
  Ref: TNamedRef;
  Page, PageSize, Active, Expected, I: Integer;
  Code: string;
begin
  Result := False;
  Segments := ARequest.Document.Split(['/']);
  if (Length(Segments) < 3) or (Length(Segments) > 5) or (Segments[0] <> '') or (Segments[1] <> 'v1') then Exit;
  Resource := Segments[2];
  if not ((Resource = 'users') or (Resource = 'roles') or (Resource = 'permissions') or
    (Resource = 'role-bindings') or ((Resource = 'me') and (Length(Segments) = 4) and (Segments[3] = 'contexts'))) then Exit;
  Result := True;
  CheckLocalRequest(ARequest, FPort);
  Token := BearerToken(ARequest); Origin := ARequest.RemoteIP; Method := ARequest.Command;
  Service := FFactory.CreateAccessService;
  try
    if Resource = 'me' then
    begin
      if Method <> 'GET' then MethodNotAllowed(AResponse, 'GET');
      Contexts := Service.Contexts(Token, ARequestId, Origin);
      Body := TJSONObject.Create;
      Body.AddPair('user_id', Contexts.UserId); Body.AddPair('login', Contexts.Login);
      Body.AddPair('display_name', Contexts.DisplayName);
      Body.AddPair('installation', TJSONBool.Create(Contexts.Installation));
      Items := TJSONArray.Create;
      for Code in Contexts.Permissions do Items.Add(Code);
      Body.AddPair('permissions', Items);
      Items := TJSONArray.Create;
      for Company in Contexts.Companies do
      begin
        Item := TJSONObject.Create;
        Item.AddPair('id', Company.Id); Item.AddPair('name', Company.Name);
        Establishments := TJSONArray.Create;
        for Ref in Company.Establishments do
          Establishments.AddElement(TJSONObject.Create.AddPair('id', Ref.Id).AddPair('name', Ref.Name));
        Item.AddPair('establishments', Establishments);
        Items.AddElement(Item);
      end;
      Body.AddPair('companies', Items);
      WriteJson(AResponse, 200, Body); Exit;
    end;
    if Resource = 'permissions' then
    begin
      if (Length(Segments) <> 3) then raise ERecordNotFound.Create('not_found');
      if Method <> 'GET' then MethodNotAllowed(AResponse, 'GET');
      Items := TJSONArray.Create;
      for Permission in Service.ListPermissions(Token, ARequestId, Origin) do
        Items.AddElement(TJSONObject.Create.AddPair('code', Permission.Code).AddPair('scope_kind', Permission.ScopeKind));
      WriteJson(AResponse, 200, ListEnvelope(Items, 1, Items.Count, Items.Count)); Exit;
    end;
    if Resource = 'users' then
    begin
      if Length(Segments) = 3 then
      begin
        if Method = 'GET' then
        begin
          ReadPaging(ARequest, Page, PageSize, Active);
          UserPage := Service.ListUsers(Token, ARequest.Params.Values['q'], Active, Page, PageSize, ARequestId, Origin);
          Items := TJSONArray.Create;
          for User in UserPage.Items do Items.AddElement(UserJson(User));
          WriteJson(AResponse, 200, ListEnvelope(Items, UserPage.Page, UserPage.PageSize, UserPage.Total)); Exit;
        end;
        if Method <> 'POST' then MethodNotAllowed(AResponse, 'GET, POST');
        Body := ReadJsonObject(ARequest);
        try
          RequireOnlyFields(Body, ['login', 'display_name', 'password']);
          User := Service.CreateUser(Token, TextField(Body, 'login'), TextField(Body, 'display_name'),
            TextField(Body, 'password'), ARequestId, Origin);
        finally Body.Free; end;
        AResponse.CustomHeaders.Values['Location'] := '/v1/users/' + User.Id;
        WriteEtag(AResponse, User.Version); WriteJson(AResponse, 201, UserJson(User)); Exit;
      end;
      if Length(Segments) = 5 then
      begin
        if Segments[4] = 'password' then
        begin
          if Method <> 'PUT' then MethodNotAllowed(AResponse, 'PUT');
          Body := ReadJsonObject(ARequest);
          try
            RequireOnlyFields(Body, ['password']);
            Service.ResetPassword(Token, Segments[3], TextField(Body, 'password'), ARequestId, Origin);
          finally Body.Free; end;
          AResponse.ResponseNo := 204; AResponse.ContentText := ''; Exit;
        end;
        if Segments[4] = 'bindings' then
        begin
          if Method <> 'GET' then MethodNotAllowed(AResponse, 'GET');
          Items := TJSONArray.Create;
          for Binding in Service.ListBindings(Token, Segments[3], ARequestId, Origin) do
            Items.AddElement(BindingJson(Binding));
          WriteJson(AResponse, 200, ListEnvelope(Items, 1, Items.Count, Items.Count)); Exit;
        end;
        raise ERecordNotFound.Create('not_found');
      end;
      if Method = 'GET' then User := Service.ReadUser(Token, Segments[3], ARequestId, Origin)
      else if Method = 'PUT' then
      begin
        Expected := ReadIfMatch(ARequest);
        Body := ReadJsonObject(ARequest);
        try
          RequireOnlyFields(Body, ['display_name', 'active']);
          User := Service.UpdateUser(Token, Segments[3], TextField(Body, 'display_name'),
            BoolField(Body, 'active'), Expected, ARequestId, Origin);
        finally Body.Free; end;
      end
      else MethodNotAllowed(AResponse, 'GET, PUT');
      WriteEtag(AResponse, User.Version); WriteJson(AResponse, 200, UserJson(User)); Exit;
    end;
    if Resource = 'role-bindings' then
    begin
      if (Length(Segments) = 3) and (Method = 'POST') then
      begin
        Body := ReadJsonObject(ARequest);
        try
          RequireOnlyFields(Body, ['user_id', 'role_id', 'establishment_id']);
          Binding := Service.CreateBinding(Token, TextField(Body, 'user_id'), TextField(Body, 'role_id'),
            TextField(Body, 'establishment_id', True), ARequestId, Origin);
        finally Body.Free; end;
        AResponse.CustomHeaders.Values['Location'] := '/v1/role-bindings/' + Binding.Id;
        WriteJson(AResponse, 201, BindingJson(Binding)); Exit;
      end;
      if (Length(Segments) = 4) and (Method = 'DELETE') then
      begin
        Service.DeleteBinding(Token, Segments[3], ARequestId, Origin);
        AResponse.ResponseNo := 204; AResponse.ContentText := ''; Exit;
      end;
      if Length(Segments) = 3 then MethodNotAllowed(AResponse, 'POST');
      if Length(Segments) = 4 then MethodNotAllowed(AResponse, 'DELETE');
      raise ERecordNotFound.Create('not_found');
    end;
    // roles
    if Length(Segments) = 5 then raise ERecordNotFound.Create('not_found');
    if Length(Segments) = 3 then
    begin
      if Method = 'GET' then
      begin
        Roles := Service.ListRoles(Token, ARequest.Params.Values['company_id'], ARequestId, Origin);
        Items := TJSONArray.Create;
        for Role in Roles do Items.AddElement(RoleJson(Role));
        WriteJson(AResponse, 200, ListEnvelope(Items, 1, Length(Roles), Length(Roles))); Exit;
      end;
      if Method <> 'POST' then MethodNotAllowed(AResponse, 'GET, POST');
      Body := ReadJsonObject(ARequest);
      try
        RequireOnlyFields(Body, ['name', 'scope_kind', 'company_id', 'permissions']);
        Role := Default(TRoleView);
        Role.Name := TextField(Body, 'name'); Role.ScopeKind := TextField(Body, 'scope_kind');
        Role.CompanyId := TextField(Body, 'company_id', True);
        Role.Permissions := ReadPermissions(Body);
        Role := Service.CreateRole(Token, Role, ARequestId, Origin);
      finally Body.Free; end;
      AResponse.CustomHeaders.Values['Location'] := '/v1/roles/' + Role.Id;
      WriteEtag(AResponse, Role.Version); WriteJson(AResponse, 201, RoleJson(Role)); Exit;
    end;
    if Method = 'GET' then Role := Service.ReadRole(Token, Segments[3], ARequestId, Origin)
    else if Method = 'PUT' then
    begin
      Expected := ReadIfMatch(ARequest);
      Body := ReadJsonObject(ARequest);
      try
        RequireOnlyFields(Body, ['name', 'active', 'permissions']);
        Role := Default(TRoleView);
        Role.Id := Segments[3]; Role.Name := TextField(Body, 'name');
        Role.Active := BoolField(Body, 'active'); Role.Permissions := ReadPermissions(Body);
        Role := Service.UpdateRole(Token, Role, Expected, ARequestId, Origin);
      finally Body.Free; end;
    end
    else MethodNotAllowed(AResponse, 'GET, PUT');
    I := Role.Version;
    WriteEtag(AResponse, I); WriteJson(AResponse, 200, RoleJson(Role));
  finally
    Service.Free;
  end;
end;

end.
