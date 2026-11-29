unit RhemAliceFood.Desktop.Users;

// Tela "Usuários e perfis" (gestão de acesso, etapa 3.1).
//  - Usuários: criar, alterar nome/situação, redefinir senha e vincular perfis.
//  - Perfis: nome, tipo (instalação/empresa/estabelecimento) e permissões atômicas.
// A API decide o que é permitido; a tela só monta os pedidos e mostra a resposta.

interface

uses
  System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.CheckLst, Vcl.Dialogs, RhemAliceFood.Desktop.Api, RhemAliceFood.Desktop.Crud;

type
  TUsersFrame = class(TFrame, IDesktopPage)
    GroupBoxBindings: TGroupBox;
    ListViewBindings: TListView;
    ComboBindingRole: TComboBox;
    ComboBindingEstablishment: TComboBox;
    ButtonBindingAdd: TButton;
    ButtonBindingRemove: TButton;
    LabelBindingRole: TLabel;
    LabelBindingEstablishment: TLabel;
    ButtonUserResetPassword: TButton;
    ButtonUserNew: TButton;
    ButtonUserSave: TButton;
    ButtonUserCancel: TButton;
    ButtonUserRefresh: TButton;
    EditUserSearch: TEdit;
    CheckUserActiveOnly: TCheckBox;
    PanelUserToolbar: TPanel;
    LabelEditUserLogin: TLabel;
    EditUserLogin: TEdit;
    LabelEditUserName: TLabel;
    EditUserName: TEdit;
    LabelEditUserPassword: TLabel;
    EditUserPassword: TEdit;
    CheckUserActive: TCheckBox;
    GroupBoxUserEditor: TGroupBox;
    ListViewUser: TListView;
    TabUser: TTabSheet;
    ButtonRoleNew: TButton;
    ButtonRoleSave: TButton;
    ButtonRoleCancel: TButton;
    ButtonRoleRefresh: TButton;
    PanelRoleToolbar: TPanel;
    LabelEditRoleName: TLabel;
    EditRoleName: TEdit;
    LabelComboRoleScope: TLabel;
    ComboRoleScope: TComboBox;
    LabelComboRoleCompany: TLabel;
    ComboRoleCompany: TComboBox;
    LabelCheckListRolePermissions: TLabel;
    CheckListRolePermissions: TCheckListBox;
    CheckRoleActive: TCheckBox;
    GroupBoxRoleEditor: TGroupBox;
    ListViewRole: TListView;
    TabRole: TTabSheet;
    PanelHeader: TPanel;
    LabelTitle: TLabel;
    LabelDescription: TLabel;
    PageControlMain: TPageControl;
    PanelFooter: TPanel;
    LabelMessage: TLabel;
    procedure ButtonNewClick(Sender: TObject);
    procedure ButtonSaveClick(Sender: TObject);
    procedure ButtonCancelClick(Sender: TObject);
    procedure ButtonRefreshClick(Sender: TObject);
    procedure EditSearchKeyPress(Sender: TObject; var Key: Char);
    procedure ListViewSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
    procedure PageControlMainChange(Sender: TObject);
    procedure ButtonUserResetPasswordClick(Sender: TObject);
    procedure ButtonBindingAddClick(Sender: TObject);
    procedure ButtonBindingRemoveClick(Sender: TObject);
  private
    FSession: TDesktopSession;
    FLookups: TLookups;
    FLookupRunner, FBindingRunner: TApiRunner;
    FUsers, FRoles: TCrudController;
    FPermissionCodes: TStringList;
    FBindingIds: TStringList;
    function Controller(Sender: TObject): TCrudController;
    function ControllerAt(const AIndex: Integer): TCrudController;
    function NewController(const AListView: TListView; const AEditor: TWinControl;
      const ANew, ASave, ACancel: TButton; const ASearch: TEdit; const AActive: TCheckBox;
      const AColumns: TArray<string>): TCrudController;
    procedure ShowStatus(AText: string);
    procedure LoadLookups;
    procedure LoadBindings(const AUserId: string);
    function ScopeCode: string;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure AttachSession(ASession: TDesktopSession);
    procedure SessionChanged;
    // Atalho do dashboard: abre a aba e inicia um novo registro.
    procedure StartNewUser;
  end;

function PermissionCaption(const ACode: string): string;

implementation

{$R *.dfm}

uses
  System.StrUtils;

function PermissionCaption(const ACode: string): string;
const
  Names: array[0..8, 0..1] of string = (
    ('groups', 'Grupos econômicos'), ('companies', 'Empresas'), ('establishments', 'Estabelecimentos'),
    ('users', 'Usuários e vínculos'), ('roles', 'Perfis e permissões'), ('catalog', 'Catálogo'),
    ('availability', 'Disponibilidade na filial'), ('menus', 'Cardápios'), ('prices', 'Preços'));
var I: Integer; Module, Action: string;
begin
  Module := Copy(ACode, 1, Pos('.', ACode) - 1);
  Action := Copy(ACode, Pos('.', ACode) + 1, MaxInt);
  Result := Module;
  for I := Low(Names) to High(Names) do
    if Names[I, 0] = Module then Result := Names[I, 1];
  if Module = 'floor' then Result := 'Salão e mesas';
  if Action = 'read' then Result := Result + ': consultar' else Result := Result + ': alterar';
  Result := Result + '  (' + ACode + ')';
end;

function ScopeCaption(const ACode: string): string;
begin
  if ACode = 'installation' then Result := 'Instalação'
  else if ACode = 'company' then Result := 'Empresa'
  else Result := 'Estabelecimento';
end;

constructor TUsersFrame.Create(AOwner: TComponent);
begin
  inherited;
  FLookups := TLookups.Create(Self);
  FLookupRunner := TApiRunner.Create(Self);
  FBindingRunner := TApiRunner.Create(Self);
  FPermissionCodes := TStringList.Create;
  FBindingIds := TStringList.Create;

  // Aba 0: usuários
  FUsers := NewController(ListViewUser, GroupBoxUserEditor, ButtonUserNew, ButtonUserSave, ButtonUserCancel,
    EditUserSearch, CheckUserActiveOnly, ['login', 'display_name', 'active']);
  FUsers.OnPath := function: string begin Result := '/v1/users'; end;
  FUsers.OnClear := procedure
    begin
      EditUserLogin.Clear; EditUserLogin.Enabled := True;
      EditUserName.Clear; EditUserPassword.Clear; EditUserPassword.Enabled := True;
      CheckUserActive.Checked := True; CheckUserActive.Enabled := False;
      ButtonUserResetPassword.Enabled := False;
      GroupBoxBindings.Enabled := False; ListViewBindings.Items.Clear; FBindingIds.Clear;
    end;
  FUsers.OnLoad := procedure(ARow: TJSONObject)
    begin
      EditUserLogin.Text := JsonText(ARow, 'login'); EditUserLogin.Enabled := False;
      EditUserName.Text := JsonText(ARow, 'display_name');
      EditUserPassword.Clear; EditUserPassword.Enabled := False;
      CheckUserActive.Checked := JsonBool(ARow, 'active'); CheckUserActive.Enabled := True;
      ButtonUserResetPassword.Enabled := True;
      GroupBoxBindings.Enabled := True;
      LoadBindings(JsonText(ARow, 'id'));
    end;
  FUsers.OnBuild := function: TJSONObject
    begin
      if Trim(EditUserName.Text) = '' then raise EInputError.Create('Informe o nome de exibição.');
      if FUsers.IsNew then
      begin
        if Length(EditUserPassword.Text) < 15 then
          raise EInputError.Create('A senha inicial deve ter pelo menos 15 caracteres.');
        Result := TJSONObject.Create.AddPair('login', Trim(EditUserLogin.Text))
          .AddPair('display_name', Trim(EditUserName.Text)).AddPair('password', EditUserPassword.Text);
        EditUserPassword.Clear; // a senha não permanece na tela
      end
      else Result := TJSONObject.Create.AddPair('display_name', Trim(EditUserName.Text))
        .AddPair('active', TJSONBool.Create(CheckUserActive.Checked));
    end;

  // Aba 1: perfis
  FRoles := NewController(ListViewRole, GroupBoxRoleEditor, ButtonRoleNew, ButtonRoleSave, ButtonRoleCancel,
    nil, nil, ['name', 'scope_kind', 'company_id', 'active']);
  FRoles.OnPath := function: string begin Result := '/v1/roles'; end;
  FRoles.OnFormat := function(const AField: string; const ARow: TJSONObject): string
    begin
      Result := '';
      if AField = 'scope_kind' then Result := ScopeCaption(JsonText(ARow, AField))
      else if AField = 'company_id' then Result := FLookups.NameOf(ComboRoleCompany, JsonText(ARow, AField)) + ' ';
    end;
  FRoles.OnClear := procedure
    var I: Integer;
    begin
      EditRoleName.Clear; ComboRoleScope.ItemIndex := 1; ComboRoleScope.Enabled := True;
      ComboRoleCompany.ItemIndex := -1; ComboRoleCompany.Enabled := True;
      for I := 0 to CheckListRolePermissions.Count - 1 do CheckListRolePermissions.Checked[I] := False;
      CheckRoleActive.Checked := True; CheckRoleActive.Enabled := False;
    end;
  FRoles.OnLoad := procedure(ARow: TJSONObject)
    var I: Integer; Codes: TJSONArray; Code: TJSONValue;
    begin
      EditRoleName.Text := JsonText(ARow, 'name');
      ComboRoleScope.ItemIndex := IndexStr(JsonText(ARow, 'scope_kind'), ['installation', 'company', 'establishment']);
      ComboRoleScope.Enabled := False;
      FLookups.Select(ComboRoleCompany, JsonText(ARow, 'company_id')); ComboRoleCompany.Enabled := False;
      for I := 0 to CheckListRolePermissions.Count - 1 do CheckListRolePermissions.Checked[I] := False;
      Codes := ARow.GetValue('permissions') as TJSONArray;
      if Codes <> nil then
        for Code in Codes do
        begin
          I := FPermissionCodes.IndexOf(Code.Value);
          if I >= 0 then CheckListRolePermissions.Checked[I] := True;
        end;
      CheckRoleActive.Checked := JsonBool(ARow, 'active'); CheckRoleActive.Enabled := True;
      if JsonBool(ARow, 'protected') then ShowStatus('Perfil do administrador inicial: protegido contra alterações.');
    end;
  FRoles.OnBuild := function: TJSONObject
    var Codes: TJSONArray; I: Integer;
    begin
      if Trim(EditRoleName.Text) = '' then raise EInputError.Create('Informe o nome do perfil.');
      Codes := TJSONArray.Create;
      for I := 0 to CheckListRolePermissions.Count - 1 do
        if CheckListRolePermissions.Checked[I] then Codes.Add(FPermissionCodes[I]);
      Result := TJSONObject.Create.AddPair('name', Trim(EditRoleName.Text));
      if FRoles.IsNew then
      begin
        Result.AddPair('scope_kind', ScopeCode);
        if ScopeCode = 'installation' then Result.AddPair('company_id', TJSONNull.Create)
        else if FLookups.SelectedId(ComboRoleCompany) = '' then
        begin
          Result.Free; Codes.Free;
          raise EInputError.Create('Perfis de empresa ou estabelecimento exigem a empresa.');
        end
        else Result.AddPair('company_id', FLookups.SelectedId(ComboRoleCompany));
      end
      else Result.AddPair('active', TJSONBool.Create(CheckRoleActive.Checked));
      Result.AddPair('permissions', Codes);
    end;
  FRoles.OnSaved := procedure begin LoadLookups; end;
end;

destructor TUsersFrame.Destroy;
begin
  FPermissionCodes.Free;
  FBindingIds.Free;
  inherited;
end;

function TUsersFrame.ScopeCode: string;
begin
  case ComboRoleScope.ItemIndex of
    0: Result := 'installation';
    2: Result := 'establishment';
  else Result := 'company';
  end;
end;

function TUsersFrame.NewController(const AListView: TListView; const AEditor: TWinControl;
  const ANew, ASave, ACancel: TButton; const ASearch: TEdit; const AActive: TCheckBox;
  const AColumns: TArray<string>): TCrudController;
begin
  Result := TCrudController.Create(Self);
  Result.ListView := AListView; Result.Editor := AEditor;
  Result.NewButton := ANew; Result.SaveButton := ASave; Result.CancelButton := ACancel;
  Result.SearchEdit := ASearch; Result.ActiveOnly := AActive; Result.Columns := AColumns;
  Result.OnStatus := ShowStatus;
end;

function TUsersFrame.Controller(Sender: TObject): TCrudController;
begin
  Result := ControllerAt(TComponent(Sender).Tag); // Tag definido no .dfm = índice da aba
end;

function TUsersFrame.ControllerAt(const AIndex: Integer): TCrudController;
begin
  if AIndex = 1 then Result := FRoles else Result := FUsers;
end;

procedure TUsersFrame.ShowStatus(AText: string);
begin
  LabelMessage.Caption := AText;
end;

procedure TUsersFrame.AttachSession(ASession: TDesktopSession);
begin
  FSession := ASession;
  FUsers.Session := ASession; FRoles.Session := ASession;
end;

procedure TUsersFrame.SessionChanged;
begin
  LoadLookups;
end;

procedure TUsersFrame.LoadLookups;
var Token: string; Client: TApiClient;
begin
  if (FSession = nil) or (FSession.Token = '') then
  begin
    FUsers.Clear; FRoles.Clear;
    ShowStatus('Entre na tela Acesso para consultar os cadastros.');
    Exit;
  end;
  Token := FSession.Token; Client := FSession.Client;
  FLookupRunner.Run(
    function: TJSONValue
    var Data: TJSONObject;
    begin
      Data := TJSONObject.Create;
      try
        Data.AddPair('permissions', Client.Get(Token, '/v1/permissions'));
        Data.AddPair('roles', Client.Get(Token, '/v1/roles'));
        Data.AddPair('companies', Client.Get(Token, '/v1/companies?page_size=100'));
        Data.AddPair('establishments', Client.Get(Token, '/v1/establishments?page_size=100'));
      except
        Data.Free; raise;
      end;
      Result := Data;
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var Data: TJSONObject; Item: TJSONValue;
    begin
      if AError <> '' then begin ShowStatus(AError); Exit; end;
      Data := TJSONObject(AResult);
      FPermissionCodes.Clear; CheckListRolePermissions.Items.Clear;
      for Item in (Data.GetValue('permissions') as TJSONObject).GetValue('data') as TJSONArray do
      begin
        FPermissionCodes.Add(JsonText(Item as TJSONObject, 'code'));
        CheckListRolePermissions.Items.Add(PermissionCaption(JsonText(Item as TJSONObject, 'code')));
      end;
      FLookups.Fill(ComboRoleCompany, (Data.GetValue('companies') as TJSONObject).GetValue('data') as TJSONArray, ['name']);
      FLookups.Fill(ComboBindingRole, (Data.GetValue('roles') as TJSONObject).GetValue('data') as TJSONArray, ['name', 'scope_kind']);
      FLookups.Fill(ComboBindingEstablishment, (Data.GetValue('establishments') as TJSONObject).GetValue('data') as TJSONArray, ['name'], True);
      PageControlMainChange(nil);
    end);
end;

procedure TUsersFrame.LoadBindings(const AUserId: string);
var Token: string; Client: TApiClient;
begin
  ListViewBindings.Items.Clear; FBindingIds.Clear;
  Token := FSession.Token; Client := FSession.Client;
  FBindingRunner.Run(
    function: TJSONValue begin Result := Client.Get(Token, '/v1/users/' + AUserId + '/bindings'); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var Item: TJSONValue; Row: TJSONObject; ListItem: TListItem; Scope: string;
    begin
      if AError <> '' then begin ShowStatus(AError); Exit; end;
      for Item in TJSONObject(AResult).GetValue('data') as TJSONArray do
      begin
        Row := Item as TJSONObject;
        ListItem := ListViewBindings.Items.Add;
        ListItem.Caption := JsonText(Row, 'role_name');
        Scope := ScopeCaption(JsonText(Row, 'scope_kind'));
        if JsonText(Row, 'establishment_id') <> '' then
          Scope := Scope + ': ' + FLookups.NameOf(ComboBindingEstablishment, JsonText(Row, 'establishment_id'))
        else if JsonText(Row, 'company_id') <> '' then
          Scope := Scope + ': ' + FLookups.NameOf(ComboRoleCompany, JsonText(Row, 'company_id'));
        ListItem.SubItems.Add(Scope);
        FBindingIds.Add(JsonText(Row, 'id'));
      end;
    end);
end;

procedure TUsersFrame.ButtonBindingAddClick(Sender: TObject);
var Token, Body, UserId: string; Client: TApiClient; Json: TJSONObject;
begin
  if FUsers.IsNew or (FLookups.SelectedId(ComboBindingRole) = '') then
  begin
    ShowStatus('Selecione um usuário salvo e o perfil a vincular.'); Exit;
  end;
  UserId := FUsers.CurrentId;
  Json := TJSONObject.Create.AddPair('user_id', UserId).AddPair('role_id', FLookups.SelectedId(ComboBindingRole));
  if FLookups.SelectedId(ComboBindingEstablishment) <> '' then
    Json.AddPair('establishment_id', FLookups.SelectedId(ComboBindingEstablishment));
  try Body := Json.ToJSON; finally Json.Free; end;
  Token := FSession.Token; Client := FSession.Client;
  FBindingRunner.Run(
    function: TJSONValue begin Result := Client.Post(Token, '/v1/role-bindings', Body); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then begin ShowStatus('Vínculo não criado: ' + AError); Exit; end;
      ShowStatus('Vínculo criado. Vale a partir da próxima requisição do usuário.');
      LoadBindings(UserId);
    end);
end;

procedure TUsersFrame.ButtonBindingRemoveClick(Sender: TObject);
var Token, BindingId, UserId: string; Client: TApiClient;
begin
  if (ListViewBindings.Selected = nil) or (ListViewBindings.Selected.Index >= FBindingIds.Count) then
  begin
    ShowStatus('Selecione o vínculo a remover.'); Exit;
  end;
  if MessageDlg('Remover o vínculo selecionado?', mtConfirmation, [mbYes, mbNo], 0) <> mrYes then Exit;
  BindingId := FBindingIds[ListViewBindings.Selected.Index]; UserId := FUsers.CurrentId;
  Token := FSession.Token; Client := FSession.Client;
  FBindingRunner.Run(
    function: TJSONValue begin Client.Delete(Token, '/v1/role-bindings/' + BindingId); Result := nil; end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then begin ShowStatus('Vínculo não removido: ' + AError); Exit; end;
      ShowStatus('Vínculo removido.');
      LoadBindings(UserId);
    end);
end;

procedure TUsersFrame.ButtonUserResetPasswordClick(Sender: TObject);
var Password, Body, Token, UserId: string; Client: TApiClient; Json: TJSONObject;
begin
  if FUsers.IsNew then Exit;
  Password := '';
  if not InputQuery('Redefinir senha', #31'Nova senha (mínimo 15 caracteres):', Password) then Exit;
  if Length(Password) < 15 then begin ShowStatus('A senha deve ter pelo menos 15 caracteres.'); Exit; end;
  Json := TJSONObject.Create.AddPair('password', Password);
  try Body := Json.ToJSON; finally Json.Free; end;
  Password := '';
  Token := FSession.Token; Client := FSession.Client; UserId := FUsers.CurrentId;
  FBindingRunner.Run(
    function: TJSONValue begin Client.PutNoContent(Token, '/v1/users/' + UserId + '/password', Body); Result := nil; end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then ShowStatus('Senha não alterada: ' + AError)
      else ShowStatus('Senha redefinida. As sessões abertas desse usuário foram encerradas.');
    end);
end;

procedure TUsersFrame.PageControlMainChange(Sender: TObject);
begin
  ControllerAt(PageControlMain.ActivePageIndex).Refresh;
end;

procedure TUsersFrame.ButtonNewClick(Sender: TObject);
begin
  Controller(Sender).NewRecord;
end;

procedure TUsersFrame.ButtonSaveClick(Sender: TObject);
begin
  Controller(Sender).Save;
end;

procedure TUsersFrame.ButtonCancelClick(Sender: TObject);
begin
  Controller(Sender).Cancel;
end;

procedure TUsersFrame.ButtonRefreshClick(Sender: TObject);
begin
  Controller(Sender).Refresh;
end;

procedure TUsersFrame.EditSearchKeyPress(Sender: TObject; var Key: Char);
begin
  if Key = #13 then
  begin
    Key := #0;
    Controller(Sender).Refresh;
  end;
end;

procedure TUsersFrame.ListViewSelectItem(Sender: TObject; Item: TListItem; Selected: Boolean);
begin
  if Selected then Controller(Sender).SelectionChanged;
end;

procedure TUsersFrame.StartNewUser;
begin
  PageControlMain.ActivePage := TabUser;
  PageControlMainChange(nil);
  FUsers.NewRecord;
end;

end.
