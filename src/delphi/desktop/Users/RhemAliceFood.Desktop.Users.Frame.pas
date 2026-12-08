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
  RhemAliceFood.Desktop.Users.Controller, RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Core.Crud,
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
    FController: TUsersController;
    FUsers, FRoles: TGridCrudController;
    FPermissionCodes: TStringList;
    FSelectedUserHasPin: Boolean;
    procedure ShowStatus(AText: string);
    procedure LoadLookups;
    procedure BindController;
    function BuildUser: TJSONObject;
    function BuildRole: TJSONObject;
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

implementation

{$R *.dfm}

uses
  System.StrUtils, RhemAliceFood.Desktop.Users.PinForm, RhemAliceFood.Desktop.Users.InviteForm,
  RhemAliceFood.UI.Dialog, RhemAliceFood.Desktop.Core.Fields, RhemAliceFood.Desktop.Core.Tasks,
  RhemAliceFood.Desktop.Users.Gateway;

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
  FController := TUsersController.Create(NewLookupRunner, NewTaskRunner,
    function: IUsersGateway
    begin
      Result := NewUsersGateway(FSession);
    end);
  BindController;
  FPermissionCodes := TStringList.Create;
  FScreen := TCrudScreen.Create(Self);
  FScreen.Tabs := TabsMain; FScreen.HeaderNew := ButtonHeaderNew; FScreen.OnStatus := ShowStatus;

  // Aba 0: usuários
  FUsers := NewController(Self, GridUser, UserEditor, ButtonUserSave, ButtonUserCancel, 'Novo usuário', 'Dados do usuário');
  FUsers.OnEditorState := function: string
    begin
      if FUsers.IsNew then Result := CaptureEditorState([EditUserLogin, EditUserName, EditUserPassword])
      else Result := CaptureEditorState([EditUserName, CheckUserActive]);
    end;
  FUsers.OnPath := function: string begin Result := UsersRoute('users'); end;
  FUsers.OnClear := procedure
    begin
      EditUserLogin.Clear; EditUserLogin.Enabled := True;
      EditUserName.Clear; EditUserPassword.Clear; FieldUserPassword.Enabled := True;
      CheckUserActive.Checked := True; CheckUserActive.Enabled := False;
      ButtonUserResetPassword.Enabled := False;
      FController.SelectUser('');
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
      FController.SelectUser(JsonText(ARow, 'id'));
      UpdatePinStatus(JsonBool(ARow, 'has_pin'));
      UserBindingsColumn.Enabled := True;
      FieldUserLogin.ErrorText := ''; FieldUserName.ErrorText := ''; FieldUserPassword.ErrorText := '';
      FController.LoadBindings;
    end;
  FUsers.OnBuild := function: TJSONObject begin Result := BuildUser; end;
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
  FRoles.OnPath := function: string begin Result := UsersRoute('roles'); end;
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
  FRoles.OnBuild := function: TJSONObject begin Result := BuildRole; end;
  FRoles.OnSaved := procedure begin LoadLookups; end;
  FRoles.OnRowsLoaded := procedure
    begin
      // Coluna calculada "Permissões" (ordenável).
      FController.CountPermissions(GridRole.Model.Rows.ToArray);
      GridRole.Rebuild;
      MetricRoles.Title := IntToStr(GridRole.Model.TotalCount);
    end;
  FRoles.OnEditingChanged := procedure(AEditing: Boolean) begin BrowseChrome(AEditing); end;
  FScreen.Add(1, FRoles, 'Novo perfil', EditRoleName);
end;

destructor TUsersFrame.Destroy;
begin
  // O controller espera as chamadas em andamento antes de os controles sumirem.
  FreeAndNil(FController);
  FPermissionCodes.Free;
  inherited;
end;

procedure TUsersFrame.BindController;
begin
  FController.OnStatus := procedure(AText: string) begin ShowStatus(AText); end;
  FController.OnLookups := procedure(APermissions, ACompanies, ARoles, AEstablishments: TJSONArray)
    var Item: TJSONValue;
    begin
      FPermissionCodes.Clear; CheckListRolePermissions.Items.Clear;
      for Item in APermissions do
      begin
        FPermissionCodes.Add(JsonText(Item as TJSONObject, 'code'));
        CheckListRolePermissions.Items.Add(PermissionCaption(JsonText(Item as TJSONObject, 'code')));
      end;
      MetricPermissions.Title := IntToStr(FPermissionCodes.Count);
      FLookups.Fill(ComboRoleCompany, ACompanies, ['name']);
      FLookups.Fill(ComboBindingRole, ARoles, ['name']);
      FLookups.Fill(ComboBindingEstablishment, AEstablishments, ['name'], True);
      FScreen.TabChanged;
    end;
  FController.OnBindingsLoading := procedure begin GridBindings.ShowLoading('Carregando vínculos...'); end;
  FController.OnBindings := procedure(ARows: TJSONArray) begin GridBindings.SetRows(ARows); end;
  FController.OnBindingsFailed := procedure(AText: string) begin GridBindings.ShowError(AText); end;
  FController.OnUserChanged := procedure(AUserId: string) begin FUsers.Refresh(AUserId); end;
  FController.OnPinState := procedure(AHasPin: Boolean) begin UpdatePinStatus(AHasPin); end;
  FController.OnPinGenerated := procedure(AName, APin: string) begin TPinDisplayForm.ShowPin(AName, APin); end;
end;

function TUsersFrame.BuildUser: TJSONObject;
var Form: TUserForm;
begin
  Form.Login := EditUserLogin.Text;
  Form.Name := EditUserName.Text;
  Form.Password := EditUserPassword.Text;
  Form.Active := CheckUserActive.Checked;
  FieldUserLogin.ErrorText := ''; FieldUserName.ErrorText := ''; FieldUserPassword.ErrorText := '';
  try
    Result := FController.UserBody(Form, FUsers.IsNew);
  except
    on E: EFieldError do
    begin
      FieldUserName.ErrorText := E.HintFor('name');
      FieldUserLogin.ErrorText := E.HintFor('login');
      FieldUserPassword.ErrorText := E.HintFor('password');
      raise EInputError.Create(E.Message);
    end;
  end;
end;

function TUsersFrame.BuildRole: TJSONObject;
var Form: TRoleForm; I: Integer;
begin
  Form := Default(TRoleForm);
  Form.Name := EditRoleName.Text;
  Form.Scope := ScopeCode;
  Form.CompanyId := FLookups.SelectedId(ComboRoleCompany);
  Form.Active := CheckRoleActive.Checked;
  for I := 0 to CheckListRolePermissions.Count - 1 do
    if CheckListRolePermissions.Checked[I] then Form.Permissions := Form.Permissions + [FPermissionCodes[I]];
  FieldRoleName.ErrorText := ''; FieldRoleCompany.ErrorText := '';
  try
    Result := FController.RoleBody(Form, FRoles.IsNew);
  except
    on E: EFieldError do
    begin
      FieldRoleName.ErrorText := E.HintFor('name');
      FieldRoleCompany.ErrorText := E.HintFor('company');
      raise EInputError.Create(E.Message);
    end;
  end;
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
var Saved: Boolean;
begin
  FSelectedUserHasPin := AHasPin;
  Saved := (FUsers <> nil) and not FUsers.IsNew;
  LabelPinStatus.Caption := PinStatusText(Saved, AHasPin);
  ButtonPinGenerate.Enabled := Saved;
  ButtonPinSet.Enabled := Saved;
  ButtonPinRevoke.Enabled := Saved and AHasPin;
end;

procedure TUsersFrame.BrowseChrome(const AEditing: Boolean);
begin
  // Em edição a área de trabalho inteira pertence ao formulário; indicadores e abas de consulta
  // voltam ao salvar/cancelar. Evita campos e ações cortados em resoluções menores.
  MetricsRow.Visible := not AEditing;
  TabsMain.Visible := not AEditing;
end;

procedure TUsersFrame.LoadLookups;
begin
  if (FSession = nil) or (FSession.Token = '') then
  begin
    FScreen.ClearAll;
    ShowStatus('Entre no sistema para consultar os cadastros.');
    Exit;
  end;
  FController.LoadLookups;
end;

procedure TUsersFrame.GridLookupText(Sender: TObject; ARow: TJSONObject; AColumn: TRhemGridColumn; var AText: string);
begin
  if AColumn.FieldName = 'scope_kind' then AText := ScopeCaption(JsonText(ARow, 'scope_kind'))
  else if AColumn.FieldName = 'company_id' then AText := FController.NameOf(JsonText(ARow, 'company_id'));
end;

procedure TUsersFrame.GridBindingsText(Sender: TObject; ARow: TJSONObject; AColumn: TRhemGridColumn; var AText: string);
begin
  if AColumn.FieldName = 'scope_kind' then AText := FController.BindingText(ARow);
end;

procedure TUsersFrame.ButtonBindingAddClick(Sender: TObject);
begin
  FController.AddBinding(FLookups.SelectedId(ComboBindingRole), FLookups.SelectedId(ComboBindingEstablishment));
end;

procedure TUsersFrame.ButtonBindingRemoveClick(Sender: TObject);
var BindingId: string;
begin
  if GridBindings.FocusedRow = nil then
  begin
    ShowStatus('Selecione o vínculo a remover.'); Exit;
  end;
  BindingId := JsonText(GridBindings.FocusedRow, 'id');
  if not TRhemDialog.Confirm('Remover vínculo', 'Remover o vínculo selecionado?', rdkWarning, 'Remover', 'Cancelar') then Exit;
  FController.RemoveBinding(BindingId);
end;

procedure TUsersFrame.ButtonUserResetPasswordClick(Sender: TObject);
var Password: string;
begin
  if FUsers.IsNew then Exit;
  Password := '';
  if not TRhemDialog.AskText('Redefinir senha', 'Nova senha (mínimo 6 caracteres):', '', Password, True, 'Redefinir', 'Nova senha') then Exit;
  FController.ResetPassword(Password);
end;

procedure TUsersFrame.ButtonPinGenerateClick(Sender: TObject);
begin
  if FUsers.IsNew then Exit;
  if FSelectedUserHasPin and not TRhemDialog.Confirm('Gerar novo PIN',
    'Este funcionário já tem PIN. Gerar um novo invalida o atual. Continuar?',
    rdkWarning, 'Gerar novo', 'Cancelar') then Exit;
  FController.GeneratePin(EditUserName.Text);
end;

procedure TUsersFrame.ButtonPinSetClick(Sender: TObject);
var Pin: string;
begin
  if FUsers.IsNew then Exit;
  Pin := '';
  if not TRhemDialog.AskText('Redefinir PIN de atendimento',
    'Novo PIN de 6 dígitos (não é a senha de login):', '', Pin, True, 'Redefinir', 'Novo PIN') then Exit;
  FController.SetPin(Pin);
end;

procedure TUsersFrame.ButtonPinRevokeClick(Sender: TObject);
begin
  if FUsers.IsNew then Exit;
  if not TRhemDialog.Confirm('Revogar PIN',
    'Revogar o PIN de atendimento deste funcionário? Ele não poderá iniciar novos atendimentos no tablet até receber outro PIN.',
    rdkWarning, 'Revogar', 'Cancelar') then Exit;
  FController.RevokePin;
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
  Id, Name: string;
begin
  Row := GridUser.FocusedRow;
  if Row = nil then Exit;
  Id := JsonText(Row, 'id');
  Name := JsonText(Row, 'display_name');
  if not TRhemDialog.Confirm('Excluir usuário',
    'Excluir definitivamente o usuário "' + Name + '"?' + sLineBreak + sLineBreak +
    'Usuários com história e o último administrador são protegidos: use Inativar.', rdkError, 'Excluir', 'Cancelar') then Exit;
  FController.DeleteUser(Id);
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
