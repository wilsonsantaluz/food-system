unit RhemAliceFood.Desktop.Users.Frame;

// Tela "Usuários e perfis" (gestão de acesso).
//  - Usuários: criar, alterar nome/situação, redefinir senha e vincular perfis.
//  - Perfis: nome, tipo (instalação/empresa/estabelecimento) e permissões atômicas.
// A API decide o que é permitido; a tela só monta os pedidos e mostra a resposta.
// Layout no .dfm (componentes RhemAlice-Food).

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.Generics.Collections, Vcl.Forms, Vcl.Controls,
  Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.CheckLst, Vcl.Dialogs, Vcl.Menus, Vcl.WinXPanels,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Core.Crud,
  RhemAliceFood.UI.Theme, RhemAliceFood.UI.Controls, RhemAliceFood.UI.DataGrid;

type
  TUsersFrame = class(TFrame, IDesktopPage)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    ButtonHeaderNew: TRhemButton;
    ButtonHeaderInvite: TRhemButton;
    MetricsRow: TRhemCard;
    MetricUsers: TRhemCard;
    MetricActiveUsers: TRhemCard;
    MetricRoles: TRhemCard;
    MetricPermissions: TRhemCard;
    TabsMain: TRhemTabBar;
    CardPanelMain: TCardPanel;
    FooterBar: TRhemCard;
    LabelMessage: TLabel;
    // Usuários
    CardUsers: TCard;
    UsersBody: TRhemCard;
    UserEditor: TRhemCard;
    UserBindingsColumn: TRhemCard;
    LabelBindings: TLabel;
    FieldBindingRole: TRhemFormField;
    ComboBindingRole: TComboBox;
    FieldBindingEstablishment: TRhemFormField;
    ComboBindingEstablishment: TComboBox;
    BindingButtons: TRhemCard;
    ButtonBindingAdd: TRhemButton;
    ButtonBindingRemove: TRhemButton;
    GridBindings: TRhemDataGrid;
    UserLeftColumn: TRhemCard;
    FieldUserLogin: TRhemFormField;
    EditUserLogin: TEdit;
    FieldUserName: TRhemFormField;
    EditUserName: TEdit;
    FieldUserPassword: TRhemFormField;
    EditUserPassword: TEdit;
    CheckUserActive: TCheckBox;
    ButtonUserResetPassword: TRhemButton;
    UserPinCard: TRhemCard;
    LabelPinStatus: TLabel;
    LabelPinHint: TLabel;
    ButtonPinGenerate: TRhemButton;
    ButtonPinSet: TRhemButton;
    ButtonPinRevoke: TRhemButton;
    UserEditorActions: TRhemCard;
    ButtonUserSave: TRhemButton;
    ButtonUserCancel: TRhemButton;
    UserList: TRhemCard;
    UserToolbar: TRhemCard;
    SearchUser: TRhemSearchBox;
    StatusUser: TRhemTabBar;
    ButtonUserRefresh: TRhemButton;
    ButtonUserExport: TRhemButton;
    ButtonUserColumns: TRhemButton;
    ButtonUserFilter: TRhemButton;
    PagerUser: TRhemPagination;
    GridUser: TRhemDataGrid;
    // Perfis
    CardRoles: TCard;
    RolesBody: TRhemCard;
    RoleEditor: TRhemCard;
    RolePermissionsColumn: TRhemCard;
    LabelPermissions: TLabel;
    CheckListRolePermissions: TCheckListBox;
    RoleLeftColumn: TRhemCard;
    FieldRoleName: TRhemFormField;
    EditRoleName: TEdit;
    FieldRoleScope: TRhemFormField;
    ComboRoleScope: TComboBox;
    FieldRoleCompany: TRhemFormField;
    ComboRoleCompany: TComboBox;
    CheckRoleActive: TCheckBox;
    RoleEditorActions: TRhemCard;
    ButtonRoleSave: TRhemButton;
    ButtonRoleCancel: TRhemButton;
    RoleList: TRhemCard;
    RoleToolbar: TRhemCard;
    SearchRole: TRhemSearchBox;
    StatusRole: TRhemTabBar;
    ButtonRoleRefresh: TRhemButton;
    ButtonRoleExport: TRhemButton;
    ButtonRoleColumns: TRhemButton;
    ButtonRoleFilter: TRhemButton;
    PagerRole: TRhemPagination;
    GridRole: TRhemDataGrid;
    PopupUserActions: TPopupMenu;
    MenuUserEdit: TMenuItem;
    MenuUserDeactivate: TMenuItem;
    MenuUserActivate: TMenuItem;
    MenuUserDelete: TMenuItem;
    PopupRoleActions: TPopupMenu;
    MenuRoleEdit: TMenuItem;
    MenuRoleDeactivate: TMenuItem;
    MenuRoleActivate: TMenuItem;
    procedure ButtonHeaderNewClick(Sender: TObject);
    procedure ButtonHeaderInviteClick(Sender: TObject);
    procedure ButtonSaveClick(Sender: TObject);
    procedure ButtonCancelClick(Sender: TObject);
    procedure ButtonRefreshClick(Sender: TObject);
    procedure ButtonExportClick(Sender: TObject);
    procedure ButtonColumnsClick(Sender: TObject);
    procedure ButtonFilterClick(Sender: TObject);
    procedure MenuEditClick(Sender: TObject);
    procedure MenuDeactivateClick(Sender: TObject);
    procedure MenuActivateClick(Sender: TObject);
    procedure MenuUserDeleteClick(Sender: TObject);
    procedure GridRowActivate(Sender: TObject; ARow: TJSONObject);
    procedure GridLookupText(Sender: TObject; ARow: TJSONObject; AColumn: TRhemGridColumn; var AText: string);
    procedure GridBindingsText(Sender: TObject; ARow: TJSONObject; AColumn: TRhemGridColumn; var AText: string);
    procedure TabsMainChange(Sender: TObject);
    procedure ButtonUserResetPasswordClick(Sender: TObject);
    procedure ButtonPinGenerateClick(Sender: TObject);
    procedure ButtonPinSetClick(Sender: TObject);
    procedure ButtonPinRevokeClick(Sender: TObject);
    procedure ButtonBindingAddClick(Sender: TObject);
    procedure ButtonBindingRemoveClick(Sender: TObject);
    procedure EditorChanged(Sender: TObject);
  private
    FSession: TDesktopSession;
    FScreen: TCrudScreen;
    FLookups: TLookups;
    FLookupRunner, FBindingRunner: TApiRunner;
    FUsers, FRoles: TGridCrudController;
    FPermissionCodes: TStringList;
    FNames: TDictionary<string, string>;
    FSelectedUserHasPin: Boolean;
    procedure ShowStatus(AText: string);
    procedure LoadLookups;
    procedure LoadBindings(const AUserId: string);
    procedure UpdateUserMetrics;
    procedure UpdatePinStatus(const AHasPin: Boolean);
    procedure BrowseChrome(const AEditing: Boolean);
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
  System.StrUtils, System.UITypes, RhemAliceFood.Desktop.Users.PinForm, RhemAliceFood.Desktop.Users.InviteForm,
  RhemAliceFood.UI.Dialog;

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

function NewController(AOwner: TComponent; AGrid: TRhemDataGrid; AEditor: TRhemCard; ASave, ACancel: TRhemButton;
  const ANewTitle, AEditTitle: string): TGridCrudController;
begin
  Result := TGridCrudController.Create(AOwner);
  Result.Grid := AGrid; Result.Editor := AEditor; Result.EditorCard := AEditor;
  Result.SaveButton := ASave; Result.CancelButton := ACancel;
  Result.NewTitle := ANewTitle; Result.EditTitle := AEditTitle;
  Result.ServerSort := False; // a API de acesso não ordena por parâmetro: páginas ordenadas localmente
  Result.ReplaceList := True; // o editor ocupa a área da consulta, sem espremer campos
end;

constructor TUsersFrame.Create(AOwner: TComponent);
begin
  inherited;
  FLookups := TLookups.Create(Self);
  FLookupRunner := TApiRunner.Create(Self);
  FBindingRunner := TApiRunner.Create(Self);
  FPermissionCodes := TStringList.Create;
  FNames := TDictionary<string, string>.Create;
  FScreen := TCrudScreen.Create(Self);
  FScreen.Tabs := TabsMain; FScreen.HeaderNew := ButtonHeaderNew; FScreen.OnStatus := ShowStatus;

  // Aba 0: usuários
  FUsers := NewController(Self, GridUser, UserEditor, ButtonUserSave, ButtonUserCancel, 'Novo usuário', 'Dados do usuário');
  FUsers.OnEditorState := function: string
    begin
      if FUsers.IsNew then Result := CaptureEditorState([EditUserLogin, EditUserName, EditUserPassword])
      else Result := CaptureEditorState([EditUserName, CheckUserActive]);
    end;
  FUsers.OnPath := function: string begin Result := '/v1/users'; end;
  FUsers.OnClear := procedure
    begin
      EditUserLogin.Clear; EditUserLogin.Enabled := True;
      EditUserName.Clear; EditUserPassword.Clear; FieldUserPassword.Enabled := True;
      CheckUserActive.Checked := True; CheckUserActive.Enabled := False;
      ButtonUserResetPassword.Enabled := False;
      UpdatePinStatus(False);
      UserBindingsColumn.Enabled := False; GridBindings.ClearRows;
      FieldUserLogin.ErrorText := ''; FieldUserName.ErrorText := ''; FieldUserPassword.ErrorText := '';
    end;
  FUsers.OnLoad := procedure(ARow: TJSONObject)
    begin
      EditUserLogin.Text := JsonText(ARow, 'login'); EditUserLogin.Enabled := False;
      EditUserName.Text := JsonText(ARow, 'display_name');
      EditUserPassword.Clear; FieldUserPassword.Enabled := False;
      CheckUserActive.Checked := JsonBool(ARow, 'active'); CheckUserActive.Enabled := True;
      ButtonUserResetPassword.Enabled := True;
      // Fase 9.7: PIN individual do garçom (o hash nunca volta; só a existência).
      UpdatePinStatus(JsonBool(ARow, 'has_pin'));
      UserBindingsColumn.Enabled := True;
      FieldUserLogin.ErrorText := ''; FieldUserName.ErrorText := ''; FieldUserPassword.ErrorText := '';
      LoadBindings(JsonText(ARow, 'id'));
    end;
  FUsers.OnBuild := function: TJSONObject
    begin
      FieldUserLogin.ErrorText := ''; FieldUserName.ErrorText := ''; FieldUserPassword.ErrorText := '';
      if Trim(EditUserName.Text) = '' then
      begin
        FieldUserName.ErrorText := 'Informe o nome de exibição.';
        raise EInputError.Create('Informe o nome de exibição.');
      end;
      if FUsers.IsNew then
      begin
        if Trim(EditUserLogin.Text) = '' then
        begin
          FieldUserLogin.ErrorText := 'Informe o login.';
          raise EInputError.Create('Informe o login.');
        end;
        if Length(EditUserPassword.Text) < 6 then
        begin
          FieldUserPassword.ErrorText := 'Mínimo de 6 caracteres.';
          raise EInputError.Create('A senha inicial deve ter pelo menos 6 caracteres.');
        end;
        Result := TJSONObject.Create.AddPair('login', Trim(EditUserLogin.Text))
          .AddPair('display_name', Trim(EditUserName.Text)).AddPair('password', EditUserPassword.Text);
      end
      else Result := TJSONObject.Create.AddPair('display_name', Trim(EditUserName.Text))
        .AddPair('active', TJSONBool.Create(CheckUserActive.Checked));
    end;
  FUsers.OnRowsLoaded := procedure begin UpdateUserMetrics; end;
  FUsers.OnSaved := procedure begin EditUserPassword.Clear; end;
  FUsers.OnEditingChanged := procedure(AEditing: Boolean) begin BrowseChrome(AEditing); end;
  FScreen.Add(0, FUsers, 'Novo usuário', EditUserLogin);

  // Aba 1: perfis
  FRoles := NewController(Self, GridRole, RoleEditor, ButtonRoleSave, ButtonRoleCancel, 'Novo perfil', 'Dados do perfil');
  FRoles.OnEditorState := function: string
    begin
      Result := CaptureEditorState([EditRoleName, CheckListRolePermissions]);
      if FRoles.IsNew then
      begin
        Result := Result + CaptureEditorState([ComboRoleScope]);
        if ScopeCode <> 'installation' then Result := Result + ('' + #0 + FLookups.SelectedId(ComboRoleCompany));
      end
      else Result := Result + CaptureEditorState([CheckRoleActive]);
    end;
  FRoles.OnPath := function: string begin Result := '/v1/roles'; end;
  FRoles.OnClear := procedure
    var I: Integer;
    begin
      EditRoleName.Clear; ComboRoleScope.ItemIndex := 1; ComboRoleScope.Enabled := True;
      ComboRoleCompany.ItemIndex := -1; ComboRoleCompany.Enabled := True;
      for I := 0 to CheckListRolePermissions.Count - 1 do CheckListRolePermissions.Checked[I] := False;
      CheckRoleActive.Checked := True; CheckRoleActive.Enabled := False;
      FieldRoleName.ErrorText := ''; FieldRoleCompany.ErrorText := '';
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
      FieldRoleName.ErrorText := ''; FieldRoleCompany.ErrorText := '';
      if JsonBool(ARow, 'protected') then ShowStatus('Perfil do administrador inicial: protegido contra alterações.');
    end;
  FRoles.OnBuild := function: TJSONObject
    var Codes: TJSONArray; I: Integer;
    begin
      FieldRoleName.ErrorText := ''; FieldRoleCompany.ErrorText := '';
      if Trim(EditRoleName.Text) = '' then
      begin
        FieldRoleName.ErrorText := 'Informe o nome do perfil.';
        raise EInputError.Create('Informe o nome do perfil.');
      end;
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
          FieldRoleCompany.ErrorText := 'Obrigatória para empresa/estabelecimento.';
          raise EInputError.Create('Perfis de empresa ou estabelecimento exigem a empresa.');
        end
        else Result.AddPair('company_id', FLookups.SelectedId(ComboRoleCompany));
      end
      else Result.AddPair('active', TJSONBool.Create(CheckRoleActive.Checked));
      Result.AddPair('permissions', Codes);
    end;
  FRoles.OnSaved := procedure begin LoadLookups; end;
  FRoles.OnRowsLoaded := procedure
    var Row: TJSONObject; Codes: TJSONValue;
    begin
      // Coluna calculada "Permissões" (ordenável).
      for Row in GridRole.Model.Rows do
      begin
        Codes := Row.GetValue('permissions');
        Row.RemovePair('permission_count').Free;
        if Codes is TJSONArray then Row.AddPair('permission_count', TJSONNumber.Create(TJSONArray(Codes).Count))
        else Row.AddPair('permission_count', TJSONNumber.Create(0));
      end;
      GridRole.Rebuild;
      MetricRoles.Title := IntToStr(GridRole.Model.TotalCount);
    end;
  FRoles.OnEditingChanged := procedure(AEditing: Boolean) begin BrowseChrome(AEditing); end;
  FScreen.Add(1, FRoles, 'Novo perfil', EditRoleName);
end;

destructor TUsersFrame.Destroy;
begin
  FPermissionCodes.Free;
  FNames.Free;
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

procedure TUsersFrame.UpdateUserMetrics;
var Row: TJSONObject; Active: Integer;
begin
  Active := 0;
  for Row in GridUser.Model.Rows do if JsonBool(Row, 'active') then Inc(Active);
  MetricUsers.Title := IntToStr(GridUser.Model.TotalCount);
  MetricActiveUsers.Title := IntToStr(Active);
end;

procedure TUsersFrame.UpdatePinStatus(const AHasPin: Boolean);
begin
  FSelectedUserHasPin := AHasPin;
  if (FUsers = nil) or FUsers.IsNew then
  begin
    LabelPinStatus.Caption := 'Salve o usu' + #225 + 'rio antes de definir o PIN de atendimento.';
    ButtonPinGenerate.Enabled := False;
    ButtonPinSet.Enabled := False;
    ButtonPinRevoke.Enabled := False;
    Exit;
  end;
  if AHasPin then
    LabelPinStatus.Caption := 'PIN definido. O valor n' + #227 + 'o pode ser consultado: gere outro ou revogue.'
  else
    LabelPinStatus.Caption := 'Sem PIN. O gar' + #231 + 'om n' + #227 + 'o inicia o atendimento no tablet.';
  ButtonPinGenerate.Enabled := True;
  ButtonPinSet.Enabled := True;
  ButtonPinRevoke.Enabled := AHasPin;
end;

procedure TUsersFrame.BrowseChrome(const AEditing: Boolean);
begin
  // Em edição a área de trabalho inteira pertence ao formulário; indicadores e abas de consulta
  // voltam ao salvar/cancelar. Evita campos e ações cortados em resoluções menores.
  MetricsRow.Visible := not AEditing;
  TabsMain.Visible := not AEditing;
end;

procedure TUsersFrame.LoadLookups;
var Token: string; Client: TApiClient;
begin
  if (FSession = nil) or (FSession.Token = '') then
  begin
    FScreen.ClearAll;
    ShowStatus('Entre no sistema para consultar os cadastros.');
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
    var Data: TJSONObject; Item: TJSONValue; Key: string;
    begin
      if AError <> '' then begin ShowStatus(AError); Exit; end;
      Data := TJSONObject(AResult);
      FPermissionCodes.Clear; CheckListRolePermissions.Items.Clear;
      for Item in (Data.GetValue('permissions') as TJSONObject).GetValue('data') as TJSONArray do
      begin
        FPermissionCodes.Add(JsonText(Item as TJSONObject, 'code'));
        CheckListRolePermissions.Items.Add(PermissionCaption(JsonText(Item as TJSONObject, 'code')));
      end;
      MetricPermissions.Title := IntToStr(FPermissionCodes.Count);
      FLookups.Fill(ComboRoleCompany, (Data.GetValue('companies') as TJSONObject).GetValue('data') as TJSONArray, ['name']);
      FLookups.Fill(ComboBindingRole, (Data.GetValue('roles') as TJSONObject).GetValue('data') as TJSONArray, ['name']);
      FLookups.Fill(ComboBindingEstablishment, (Data.GetValue('establishments') as TJSONObject).GetValue('data') as TJSONArray,
        ['name'], True);
      FNames.Clear;
      for Key in ['companies', 'establishments'] do
        for Item in (Data.GetValue(Key) as TJSONObject).GetValue('data') as TJSONArray do
          FNames.AddOrSetValue(JsonText(Item as TJSONObject, 'id'), JsonText(Item as TJSONObject, 'name'));
      FScreen.TabChanged;
    end);
end;

procedure TUsersFrame.GridLookupText(Sender: TObject; ARow: TJSONObject; AColumn: TRhemGridColumn; var AText: string);
begin
  if AColumn.FieldName = 'scope_kind' then AText := ScopeCaption(JsonText(ARow, 'scope_kind'))
  else if AColumn.FieldName = 'company_id' then
  begin
    if not FNames.TryGetValue(JsonText(ARow, 'company_id'), AText) then AText := '';
  end;
end;

procedure TUsersFrame.GridBindingsText(Sender: TObject; ARow: TJSONObject; AColumn: TRhemGridColumn; var AText: string);
var Name: string;
begin
  if AColumn.FieldName <> 'scope_kind' then Exit;
  AText := ScopeCaption(JsonText(ARow, 'scope_kind'));
  if FNames.TryGetValue(JsonText(ARow, 'establishment_id'), Name) or FNames.TryGetValue(JsonText(ARow, 'company_id'), Name) then
    AText := AText + ': ' + Name;
end;

procedure TUsersFrame.LoadBindings(const AUserId: string);
var Token: string; Client: TApiClient;
begin
  GridBindings.ShowLoading('Carregando vínculos...');
  Token := FSession.Token; Client := FSession.Client;
  FBindingRunner.Run(
    function: TJSONValue begin Result := Client.Get(Token, '/v1/users/' + AUserId + '/bindings'); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if FUsers.CurrentId <> AUserId then Exit;
      if AError <> '' then begin GridBindings.ShowError(AError); Exit; end;
      GridBindings.SetRows(TJSONObject(AResult).GetValue('data') as TJSONArray);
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
  if GridBindings.FocusedRow = nil then
  begin
    ShowStatus('Selecione o vínculo a remover.'); Exit;
  end;
  if not TRhemDialog.Confirm('Remover vínculo', 'Remover o vínculo selecionado?', rdkWarning, 'Remover', 'Cancelar') then Exit;
  BindingId := JsonText(GridBindings.FocusedRow, 'id'); UserId := FUsers.CurrentId;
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
  if not TRhemDialog.AskText('Redefinir senha', 'Nova senha (mínimo 6 caracteres):', '', Password, True, 'Redefinir', 'Nova senha') then Exit;
  if Length(Password) < 6 then begin ShowStatus('A senha deve ter pelo menos 6 caracteres.'); Exit; end;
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

function OnlyDigits(const AText: string): string;
var C: Char;
begin
  Result := '';
  for C in AText do
    if CharInSet(C, ['0'..'9']) then Result := Result + C;
end;

procedure TUsersFrame.ButtonPinGenerateClick(Sender: TObject);
var
  Token, UserId, UserName: string;
  Client: TApiClient;
begin
  if FUsers.IsNew or (FSession = nil) then Exit;
  if FSelectedUserHasPin and not TRhemDialog.Confirm('Gerar novo PIN',
    'Este funcion' + #225 + 'rio j' + #225 + ' tem PIN. Gerar um novo invalida o atual. Continuar?',
    rdkWarning, 'Gerar novo', 'Cancelar') then Exit;
  UserId := FUsers.CurrentId;
  UserName := EditUserName.Text;
  Token := FSession.Token;
  Client := FSession.Client;
  FBindingRunner.Run(
    function: TJSONValue
    begin
      Result := Client.Post(Token, '/v1/users/' + UserId + '/pin', '{}');
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then ShowStatus('PIN n' + #227 + 'o gerado: ' + AError)
      else
      begin
        // O servidor devolve o PIN em claro uma única vez; não vai para log nem para a listagem.
        TPinDisplayForm.ShowPin(UserName, JsonText(TJSONObject(AResult), 'pin'));
        ShowStatus('PIN gerado. O funcion' + #225 + 'rio j' + #225 + ' pode iniciar o atendimento no tablet.');
        UpdatePinStatus(True);
        FUsers.Refresh(UserId);
      end;
    end);
end;

procedure TUsersFrame.ButtonPinSetClick(Sender: TObject);
var
  Pin, Body, Token, UserId: string;
  Client: TApiClient;
  Json: TJSONObject;
begin
  if FUsers.IsNew or (FSession = nil) then Exit;
  Pin := '';
  if not TRhemDialog.AskText('Redefinir PIN de atendimento',
    'Novo PIN de 6 d'#237'gitos (n'#227'o '#233' a senha de login):', '', Pin, True, 'Redefinir', 'Novo PIN') then Exit;
  Pin := OnlyDigits(Pin);
  if Length(Pin) <> 6 then
  begin
    ShowStatus('O PIN deve ter exatamente 6 d'#237'gitos.');
    Exit;
  end;
  Json := TJSONObject.Create.AddPair('pin', Pin);
  try Body := Json.ToJSON; finally Json.Free; end;
  Pin := '';
  UserId := FUsers.CurrentId;
  Token := FSession.Token;
  Client := FSession.Client;
  FBindingRunner.Run(
    function: TJSONValue
    begin
      Client.PutNoContent(Token, '/v1/users/' + UserId + '/pin', Body);
      Result := nil;
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then ShowStatus('PIN n' + #227 + 'o redefinido: ' + AError)
      else
      begin
        ShowStatus('PIN de atendimento redefinido. O PIN anterior deixou de valer.');
        UpdatePinStatus(True);
        FUsers.Refresh(UserId);
      end;
    end);
end;

procedure TUsersFrame.ButtonPinRevokeClick(Sender: TObject);
var
  Token, UserId: string;
  Client: TApiClient;
begin
  if FUsers.IsNew or (FSession = nil) then Exit;
  if not TRhemDialog.Confirm('Revogar PIN',
    'Revogar o PIN de atendimento deste funcion' + #225 + 'rio? Ele n'#227'o poder' + #225 +
    ' iniciar novos atendimentos no tablet at'#233' receber outro PIN.',
    rdkWarning, 'Revogar', 'Cancelar') then Exit;
  UserId := FUsers.CurrentId;
  Token := FSession.Token;
  Client := FSession.Client;
  FBindingRunner.Run(
    function: TJSONValue
    begin
      Client.Delete(Token, '/v1/users/' + UserId + '/pin');
      Result := nil;
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then ShowStatus('PIN n' + #227 + 'o revogado: ' + AError)
      else
      begin
        ShowStatus('PIN revogado. O funcion' + #225 + 'rio n' + #227 + 'o inicia novos atendimentos sem um novo PIN.');
        UpdatePinStatus(False);
        FUsers.Refresh(UserId);
      end;
    end);
end;

procedure TUsersFrame.TabsMainChange(Sender: TObject);
begin
  FScreen.TabChanged;
end;

procedure TUsersFrame.ButtonHeaderInviteClick(Sender: TObject);
begin
  if (FSession = nil) or (FSession.Token = '') then
  begin
    ShowStatus('Entre no sistema para convidar usuários.');
    Exit;
  end;
  if TInviteUserForm.Execute(FSession) then
  begin
    ShowStatus('Convite criado; o usuário aparece na lista.');
    FScreen.Refresh(ButtonHeaderNew);
  end;
end;

procedure TUsersFrame.ButtonHeaderNewClick(Sender: TObject);
begin
  FScreen.NewRecord;
end;

procedure TUsersFrame.ButtonSaveClick(Sender: TObject);
begin
  FScreen.Save(Sender);
end;

procedure TUsersFrame.ButtonCancelClick(Sender: TObject);
begin
  FScreen.Cancel(Sender);
end;

procedure TUsersFrame.ButtonRefreshClick(Sender: TObject);
begin
  LoadLookups;
end;

procedure TUsersFrame.ButtonExportClick(Sender: TObject);
begin
  FScreen.ExportList(Sender);
end;

procedure TUsersFrame.ButtonColumnsClick(Sender: TObject);
begin
  FScreen.Columns(Sender);
end;

procedure TUsersFrame.ButtonFilterClick(Sender: TObject);
begin
  FScreen.Filter(Sender);
end;

procedure TUsersFrame.MenuEditClick(Sender: TObject);
begin
  FScreen.Edit(Sender);
end;

procedure TUsersFrame.MenuDeactivateClick(Sender: TObject);
begin
  FScreen.Deactivate(Sender);
end;

procedure TUsersFrame.MenuActivateClick(Sender: TObject);
begin
  FScreen.Activate(Sender);
end;

procedure TUsersFrame.MenuUserDeleteClick(Sender: TObject);
var
  Row: TJSONObject;
  Id, Name, Token: string;
  Client: TApiClient;
begin
  Row := GridUser.FocusedRow;
  if (Row = nil) or (FSession = nil) then Exit;
  Id := JsonText(Row, 'id');
  Name := JsonText(Row, 'display_name');
  if not TRhemDialog.Confirm('Excluir usu' + #225 + 'rio',
    'Excluir definitivamente o usu' + #225 + 'rio "' + Name + '"?' + sLineBreak + sLineBreak +
    'Usu' + #225 + 'rios com hist' + #243 + 'ria e o ' + #250 + 'ltimo administrador s' + #227 +
    'o protegidos: use Inativar.', rdkError, 'Excluir', 'Cancelar') then Exit;
  Token := FSession.Token;
  Client := FSession.Client;
  FBindingRunner.Run(
    function: TJSONValue
    begin
      Client.Delete(Token, '/v1/users/' + Id);
      Result := nil;
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then
        ShowStatus('Usu' + #225 + 'rio n' + #227 + 'o excluído: ' + AError + '. Use Inativar para preservar o hist' + #243 + 'rico.')
      else
      begin
        ShowStatus('Usu' + #225 + 'rio excluído.');
        FUsers.Refresh;
      end;
    end);
end;

procedure TUsersFrame.GridRowActivate(Sender: TObject; ARow: TJSONObject);
begin
  FScreen.Edit(Sender);
end;

procedure TUsersFrame.StartNewUser;
begin
  FScreen.StartNew(0);
end;

procedure TUsersFrame.EditorChanged(Sender: TObject);
begin
  if FUsers <> nil then FUsers.UpdateActions;
  if FRoles <> nil then FRoles.UpdateActions;
end;


end.
