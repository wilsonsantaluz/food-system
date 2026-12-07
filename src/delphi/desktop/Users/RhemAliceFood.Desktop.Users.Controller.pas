unit RhemAliceFood.Desktop.Users.Controller;

// Usuários e perfis: validação, textos, vínculos, senha e PIN de atendimento.

interface

uses
  System.SysUtils, System.JSON, System.Generics.Collections, RhemAliceFood.Desktop.Core.Tasks,
  RhemAliceFood.Desktop.Users.Gateway;

type
  TUserForm = record
    Login, Name, Password: string;
    Active: Boolean;
  end;

  TRoleForm = record
    Name, Scope, CompanyId: string;
    Permissions: TArray<string>;
    Active: Boolean;
  end;

  TUsersController = class
  private
    FLookupTasks, FActionTasks: ITaskRunner;
    FGateway: TFunc<IUsersGateway>;
    FNames: TDictionary<string, string>;
    FSelectedUser: string;
    procedure Act(const AWork: TProc<IUsersGateway>; const AFailure, ASuccess: string; const AThen: TProc);
  public
    OnStatus: TProc<string>;
    // permissões, empresas, perfis e estabelecimentos.
    OnLookups: TProc<TJSONArray, TJSONArray, TJSONArray, TJSONArray>;
    OnBindingsLoading: TProc;
    OnBindings: TProc<TJSONArray>;
    OnBindingsFailed: TProc<string>;
    // Usuário alterado (PIN ou exclusão): '' = recarregar sem seleção.
    OnUserChanged: TProc<string>;
    // O PIN mudou de situação para o usuário em edição.
    OnPinState: TProc<Boolean>;
    OnPinGenerated: TProc<string, string>;
    constructor Create(const ALookupTasks, AActionTasks: ITaskRunner; const AGateway: TFunc<IUsersGateway>);
    destructor Destroy; override;
    function UserBody(const AForm: TUserForm; const AIsNew: Boolean): TJSONObject;
    function RoleBody(const AForm: TRoleForm; const AIsNew: Boolean): TJSONObject;
    procedure CountPermissions(const ARoles: TArray<TJSONObject>);
    procedure LoadLookups;
    function NameOf(const AId: string): string;
    function BindingText(const ARow: TJSONObject): string;
    // '' quando não há usuário salvo em edição.
    procedure SelectUser(const AUserId: string);
    procedure LoadBindings;
    procedure AddBinding(const ARoleId, AEstablishmentId: string);
    procedure RemoveBinding(const ABindingId: string);
    procedure ResetPassword(const APassword: string);
    procedure GeneratePin(const AUserName: string);
    procedure SetPin(const APin: string);
    procedure RevokePin;
    procedure DeleteUser(const AUserId: string);
  end;

function PermissionCaption(const ACode: string): string;
function ScopeCaption(const ACode: string): string;
function PinStatusText(const ASaved, AHasPin: Boolean): string;

implementation

uses
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Core.Fields;

function PermissionCaption(const ACode: string): string;
const
  Names: array[0..9, 0..1] of string = (
    ('groups', 'Grupos econômicos'), ('companies', 'Empresas'), ('establishments', 'Estabelecimentos'),
    ('users', 'Usuários e vínculos'), ('roles', 'Perfis e permissões'), ('catalog', 'Catálogo'),
    ('availability', 'Disponibilidade na filial'), ('menus', 'Cardápios'), ('prices', 'Preços'),
    ('floor', 'Salão e mesas'));
var
  I: Integer;
  Module, Action: string;
begin
  Module := Copy(ACode, 1, Pos('.', ACode) - 1);
  Action := Copy(ACode, Pos('.', ACode) + 1, MaxInt);
  Result := Module;
  for I := Low(Names) to High(Names) do
    if Names[I, 0] = Module then
      Result := Names[I, 1];
  if Action = 'read' then
    Result := Result + ': consultar'
  else
    Result := Result + ': alterar';
  Result := Result + '  (' + ACode + ')';
end;

function ScopeCaption(const ACode: string): string;
begin
  if ACode = 'installation' then Result := 'Instalação'
  else if ACode = 'company' then Result := 'Empresa'
  else Result := 'Estabelecimento';
end;

function PinStatusText(const ASaved, AHasPin: Boolean): string;
begin
  if not ASaved then
    Result := 'Salve o usuário antes de definir o PIN de atendimento.'
  else if AHasPin then
    Result := 'PIN definido. O valor não pode ser consultado: gere outro ou revogue.'
  else
    Result := 'Sem PIN. O garçom não inicia o atendimento no tablet.';
end;

constructor TUsersController.Create(const ALookupTasks, AActionTasks: ITaskRunner;
  const AGateway: TFunc<IUsersGateway>);
begin
  inherited Create;
  FLookupTasks := ALookupTasks;
  FActionTasks := AActionTasks;
  FGateway := AGateway;
  FNames := TDictionary<string, string>.Create;
end;

destructor TUsersController.Destroy;
begin
  FLookupTasks := nil;
  FActionTasks := nil;
  FNames.Free;
  inherited;
end;

function TUsersController.UserBody(const AForm: TUserForm; const AIsNew: Boolean): TJSONObject;
var
  Check: TFieldCheck;
begin
  Check := Default(TFieldCheck);
  Check.Require(AForm.Name, 'name', 'Informe o nome de exibição.');
  if AIsNew then
  begin
    Check.Require(AForm.Login, 'login', 'Informe o login.');
    if Length(AForm.Password) < 6 then
      Check.Fail('password', 'Mínimo de 6 caracteres.');
  end;
  Check.Done;
  if AIsNew then
    Result := TJSONObject.Create.AddPair('login', Trim(AForm.Login))
      .AddPair('display_name', Trim(AForm.Name)).AddPair('password', AForm.Password)
  else
    Result := TJSONObject.Create.AddPair('display_name', Trim(AForm.Name))
      .AddPair('active', TJSONBool.Create(AForm.Active));
end;

function TUsersController.RoleBody(const AForm: TRoleForm; const AIsNew: Boolean): TJSONObject;
var
  Check: TFieldCheck;
  Codes: TJSONArray;
  Code: string;
begin
  Check := Default(TFieldCheck);
  Check.Require(AForm.Name, 'name', 'Informe o nome do perfil.');
  Check.Done;
  if AIsNew and (AForm.Scope <> 'installation') and (AForm.CompanyId = '') then
  begin
    Check.Fail('company', 'Obrigatória para empresa/estabelecimento.');
    Check.Done('Perfis de empresa ou estabelecimento exigem a empresa.');
  end;
  Result := TJSONObject.Create.AddPair('name', Trim(AForm.Name));
  if AIsNew then
  begin
    Result.AddPair('scope_kind', AForm.Scope);
    if AForm.Scope = 'installation' then
      Result.AddPair('company_id', TJSONNull.Create)
    else
      Result.AddPair('company_id', AForm.CompanyId);
  end
  else
    Result.AddPair('active', TJSONBool.Create(AForm.Active));
  Codes := TJSONArray.Create;
  for Code in AForm.Permissions do
    Codes.Add(Code);
  Result.AddPair('permissions', Codes);
end;

procedure TUsersController.CountPermissions(const ARoles: TArray<TJSONObject>);
var
  Row: TJSONObject;
  Codes: TJSONValue;
  Count: Integer;
begin
  for Row in ARoles do
  begin
    Codes := Row.GetValue('permissions');
    Count := 0;
    if Codes is TJSONArray then
      Count := TJSONArray(Codes).Count;
    Row.RemovePair('permission_count').Free;
    Row.AddPair('permission_count', TJSONNumber.Create(Count));
  end;
end;

procedure TUsersController.LoadLookups;
var
  Gateway: IUsersGateway;
  Data: TJSONObject;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Data := nil;
  FLookupTasks.Run(
    procedure
    begin
      Data := Gateway.Lookups;
    end,
    procedure(AError: string)
    var
      Item: TJSONValue;
      Key: string;

      function Rows(const AName: string): TJSONArray;
      begin
        Result := (Data.GetValue(AName) as TJSONObject).GetValue('data') as TJSONArray;
      end;

    begin
      try
        if AError <> '' then
        begin
          OnStatus(AError);
          Exit;
        end;
        FNames.Clear;
        for Key in ['companies', 'establishments'] do
          for Item in Rows(Key) do
            FNames.AddOrSetValue(JsonText(Item as TJSONObject, 'id'), JsonText(Item as TJSONObject, 'name'));
        OnLookups(Rows('permissions'), Rows('companies'), Rows('roles'), Rows('establishments'));
      finally
        FreeAndNil(Data);
      end;
    end);
end;

function TUsersController.NameOf(const AId: string): string;
begin
  if not FNames.TryGetValue(AId, Result) then
    Result := '';
end;

function TUsersController.BindingText(const ARow: TJSONObject): string;
var
  Name: string;
begin
  Result := ScopeCaption(JsonText(ARow, 'scope_kind'));
  Name := NameOf(JsonText(ARow, 'establishment_id'));
  if Name = '' then
    Name := NameOf(JsonText(ARow, 'company_id'));
  if Name <> '' then
    Result := Result + ': ' + Name;
end;

procedure TUsersController.SelectUser(const AUserId: string);
begin
  FSelectedUser := AUserId;
end;

procedure TUsersController.LoadBindings;
var
  Gateway: IUsersGateway;
  UserId: string;
  Data: TJSONObject;
begin
  Gateway := FGateway();
  UserId := FSelectedUser;
  if (Gateway = nil) or (UserId = '') then
    Exit;
  Data := nil;
  OnBindingsLoading();
  FActionTasks.Run(
    procedure
    begin
      Data := Gateway.Bindings(UserId);
    end,
    procedure(AError: string)
    begin
      try
        if FSelectedUser <> UserId then
          Exit; // outro usuário foi selecionado nesse meio-tempo
        if AError <> '' then
          OnBindingsFailed(AError)
        else
          OnBindings(Data.GetValue('data') as TJSONArray);
      finally
        FreeAndNil(Data);
      end;
    end);
end;

procedure TUsersController.Act(const AWork: TProc<IUsersGateway>; const AFailure, ASuccess: string;
  const AThen: TProc);
var
  Gateway: IUsersGateway;
  Work: TProc<IUsersGateway>;
  Next: TProc;
  Failure, Success: string;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Work := AWork;
  Next := AThen;
  Failure := AFailure;
  Success := ASuccess;
  FActionTasks.Run(
    procedure
    begin
      Work(Gateway);
    end,
    procedure(AError: string)
    begin
      if AError <> '' then
      begin
        OnStatus(Failure + AError);
        Exit;
      end;
      OnStatus(Success);
      if Assigned(Next) then
        Next();
    end);
end;

procedure TUsersController.AddBinding(const ARoleId, AEstablishmentId: string);
var
  UserId, RoleId, EstablishmentId: string;
begin
  if (FSelectedUser = '') or (ARoleId = '') then
  begin
    OnStatus('Selecione um usuário salvo e o perfil a vincular.');
    Exit;
  end;
  UserId := FSelectedUser;
  RoleId := ARoleId;
  EstablishmentId := AEstablishmentId;
  Act(
    procedure(AGateway: IUsersGateway)
    begin
      AGateway.AddBinding(UserId, RoleId, EstablishmentId);
    end, 'Vínculo não criado: ', 'Vínculo criado. Vale a partir da próxima requisição do usuário.',
    procedure
    begin
      LoadBindings;
    end);
end;

procedure TUsersController.RemoveBinding(const ABindingId: string);
var
  BindingId: string;
begin
  BindingId := ABindingId;
  Act(
    procedure(AGateway: IUsersGateway)
    begin
      AGateway.RemoveBinding(BindingId);
    end, 'Vínculo não removido: ', 'Vínculo removido.',
    procedure
    begin
      LoadBindings;
    end);
end;

procedure TUsersController.ResetPassword(const APassword: string);
var
  UserId, Password: string;
begin
  if FSelectedUser = '' then
    Exit;
  if Length(APassword) < 6 then
  begin
    OnStatus('A senha deve ter pelo menos 6 caracteres.');
    Exit;
  end;
  UserId := FSelectedUser;
  Password := APassword;
  Act(
    procedure(AGateway: IUsersGateway)
    begin
      AGateway.ResetPassword(UserId, Password);
    end, 'Senha não alterada: ', 'Senha redefinida. As sessões abertas desse usuário foram encerradas.', nil);
end;

procedure TUsersController.GeneratePin(const AUserName: string);
var
  Gateway: IUsersGateway;
  UserId, UserName, Pin: string;
begin
  Gateway := FGateway();
  UserId := FSelectedUser;
  if (Gateway = nil) or (UserId = '') then
    Exit;
  UserName := AUserName;
  FActionTasks.Run(
    procedure
    begin
      Pin := Gateway.GeneratePin(UserId);
    end,
    procedure(AError: string)
    begin
      if AError <> '' then
      begin
        OnStatus('PIN não gerado: ' + AError);
        Exit;
      end;
      // O servidor devolve o PIN em claro uma única vez; não vai para log nem para a listagem.
      OnPinGenerated(UserName, Pin);
      Pin := '';
      OnStatus('PIN gerado. O funcionário já pode iniciar o atendimento no tablet.');
      OnPinState(True);
      OnUserChanged(UserId);
    end);
end;

procedure TUsersController.SetPin(const APin: string);
var
  UserId, Pin: string;
  C: Char;
begin
  if FSelectedUser = '' then
    Exit;
  Pin := '';
  for C in APin do
    if CharInSet(C, ['0'..'9']) then
      Pin := Pin + C;
  if Length(Pin) <> 6 then
  begin
    OnStatus('O PIN deve ter exatamente 6 dígitos.');
    Exit;
  end;
  UserId := FSelectedUser;
  Act(
    procedure(AGateway: IUsersGateway)
    begin
      AGateway.SetPin(UserId, Pin);
    end, 'PIN não redefinido: ', 'PIN de atendimento redefinido. O PIN anterior deixou de valer.',
    procedure
    begin
      OnPinState(True);
      OnUserChanged(UserId);
    end);
end;

procedure TUsersController.RevokePin;
var
  UserId: string;
begin
  if FSelectedUser = '' then
    Exit;
  UserId := FSelectedUser;
  Act(
    procedure(AGateway: IUsersGateway)
    begin
      AGateway.RevokePin(UserId);
    end, 'PIN não revogado: ', 'PIN revogado. O funcionário não inicia novos atendimentos sem um novo PIN.',
    procedure
    begin
      OnPinState(False);
      OnUserChanged(UserId);
    end);
end;

procedure TUsersController.DeleteUser(const AUserId: string);
var
  UserId: string;
begin
  UserId := AUserId;
  Act(
    procedure(AGateway: IUsersGateway)
    begin
      AGateway.DeleteUser(UserId);
    end, 'Usuário não excluído (use Inativar para preservar o histórico): ', 'Usuário excluído.',
    procedure
    begin
      OnUserChanged('');
    end);
end;

end.
