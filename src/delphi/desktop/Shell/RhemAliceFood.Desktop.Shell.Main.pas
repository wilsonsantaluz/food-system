unit RhemAliceFood.Desktop.Shell.Main;

// Formulário principal do administrativo (layout no .dfm, abra no designer).
//  - Menu lateral agrupado (Principal, Gestão, Sistema) com ícones e dicas;
//    os itens aparecem conforme as permissões do usuário (RBAC).
//  - Cabeçalho: página atual, empresa/estabelecimento, estilo, tema, notificações, usuário.
//  - Área central: telas (TFrame) colocadas "inline" em PanelHost no designer. Se a IDE gravar
//    alturas dos controles das telas aqui, não tem efeito: os cartões de layout e os botões Rhem
//    calculam a própria altura em tempo de execução (TRhemCard.AutoSize, TRhemButton.CanResize).
//  - Rodapé: estado real da API local e versão.
// Sem regras de negócio nem acesso a banco aqui.

interface

uses
  System.Classes, System.JSON, System.SysUtils, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls,
  Vcl.ComCtrls, Vcl.BaseImageCollection, Vcl.ImageCollection, Vcl.VirtualImage, Vcl.ImgList,
  Vcl.VirtualImageList, Vcl.Buttons, RhemAliceFood.Desktop.Core.Theme, RhemAliceFood.Desktop.Core.Http, RhemAliceFood.Desktop.Core.SessionClient,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Core.Palette, RhemAliceFood.Desktop.Reports.DashboardFrame,
  RhemAliceFood.Desktop.Organization.Frame, RhemAliceFood.Desktop.Users.Frame, RhemAliceFood.Desktop.Catalog.Frame,
  RhemAliceFood.Desktop.Customers.Frame, RhemAliceFood.Desktop.Catalog.MenusFrame, RhemAliceFood.Desktop.Floor.Frame,
  RhemAliceFood.Desktop.Cash.Frame, RhemAliceFood.Desktop.Orders.Frame,
  RhemAliceFood.Desktop.Printing.Frame, RhemAliceFood.Desktop.Users.AccessCenterForm, RhemAliceFood.Desktop.Operations.BackupFrame,
  RhemAliceFood.UI.Controls;

type
  // Consulta GET /health fora da thread principal. Não toca em controles VCL.
  THealthCheckThread = class(TThread)
  private
    FClient: IHealthClient;
  protected
    procedure Execute; override;
  public
    Health: THealthStatus;
    Error: string;
    constructor Create(const AClient: IHealthClient);
  end;

  TMainForm = class(TForm)
    PanelSidebar: TPanel;
    PanelBrand: TPanel;
    PanelBrandLogo: TPanel;
    VirtualImageBrand: TVirtualImage;
    LabelBrandName: TLabel;
    LabelBrandTag: TLabel;
    LabelGroup0: TLabel;
    NavDashboard: TPanel;
    VirtualImageNavDashboard: TVirtualImage;
    LabelNavDashboard: TLabel;
    NavAccess: TPanel;
    VirtualImageNavAccess: TVirtualImage;
    LabelNavAccess: TLabel;
    NavFloor: TPanel;
    VirtualImageNavFloor: TVirtualImage;
    LabelNavFloor: TLabel;
    NavCash: TPanel;
    NavPrinting: TPanel;
    VirtualImageNavPrinting: TVirtualImage;
    LabelNavPrinting: TLabel;
    VirtualImageNavOrders: TVirtualImage;
    LabelNavOrders: TLabel;
    NavOrders: TPanel;
    VirtualImageNavCash: TVirtualImage;
    LabelNavCash: TLabel;
    LabelGroup1: TLabel;
    LabelGroupCatalog: TLabel;
    NavCatalog: TPanel;
    VirtualImageNavCatalog: TVirtualImage;
    LabelNavCatalog: TLabel;
    NavMenus: TPanel;
    VirtualImageNavMenus: TVirtualImage;
    LabelNavMenus: TLabel;
    NavCustomers: TPanel;
    VirtualImageNavCustomers: TVirtualImage;
    LabelNavCustomers: TLabel;
    LabelGroup2: TLabel;
    NavOrganization: TPanel;
    VirtualImageNavOrganization: TVirtualImage;
    LabelNavOrganization: TLabel;
    NavUsers: TPanel;
    VirtualImageNavUsers: TVirtualImage;
    LabelNavUsers: TLabel;
    NavBackup: TPanel;
    VirtualImageNavBackup: TVirtualImage;
    LabelNavBackup: TLabel;
    NavLogout: TPanel;
    VirtualImageNavLogout: TVirtualImage;
    LabelNavLogout: TLabel;
    NavCollapse: TPanel;
    VirtualImageNavCollapse: TVirtualImage;
    LabelNavCollapse: TLabel;
    PanelContent: TPanel;
    PanelHeader: TPanel;
    PanelHeaderTitle: TPanel;
    PanelCompany: TPanel;
    PanelEstablishment: TPanel;
    PanelUser: TPanel;
    LabelPageTitle: TLabel;
    LabelPageContext: TLabel;
    LabelCompany: TLabel;
    ComboBoxCompany: TComboBox;
    LabelEstablishment: TLabel;
    ComboBoxEstablishment: TComboBox;
    PanelTheme: TPanel;
    VirtualImageTheme: TVirtualImage;
    PanelNotifications: TPanel;
    VirtualImageNotifications: TVirtualImage;
    VirtualImageUser: TVirtualImage;
    LabelUserName: TLabel;
    LabelUserRole: TLabel;
    StatusBarMain: TStatusBar;
    PanelHost: TPanel;
    DashboardFrame: TDashboardFrame;
    FloorFrame: TFloorFrame;
    CatalogFrame: TCatalogFrame;
    MenusFrame: TMenusFrame;
    OrganizationFrame: TOrganizationFrame;
    UsersFrame: TUsersFrame;
    CashFrame: TCashFrame;
    OrdersFrame: TOrdersFrame;
    PrintingFrame: TPrintingFrame;
    CustomersFrame: TCustomersFrame;
    BackupFrame: TBackupFrame;
    TimerHealth: TTimer;
    TimerApiMonitor: TTimer;
    LabelNotificationCount: TLabel;
    TimerRequests: TTimer;
    CardRequestAlert: TRhemCard;
    CardRequestAlertButtons: TRhemCard;
    ButtonAlertOpen: TRhemButton;
    ButtonAlertDismiss: TRhemButton;
    TimerBlink: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure NavigationItemClick(Sender: TObject);
    procedure NavigationItemEnter(Sender: TObject);
    procedure NavigationItemLeave(Sender: TObject);
    procedure NavLogoutClick(Sender: TObject);
    procedure NavAccessClick(Sender: TObject);
    procedure NavCollapseClick(Sender: TObject);
    procedure ComboBoxCompanyChange(Sender: TObject);
    procedure ComboBoxEstablishmentChange(Sender: TObject);
    procedure ButtonThemeClick(Sender: TObject);
    procedure ButtonNotificationsClick(Sender: TObject);
    procedure TimerHealthTimer(Sender: TObject);
    procedure TimerApiMonitorTimer(Sender: TObject);
    procedure TimerRequestsTimer(Sender: TObject);
    procedure TimerBlinkTimer(Sender: TObject);
    procedure ButtonAlertOpenClick(Sender: TObject);
    procedure ButtonAlertDismissClick(Sender: TObject);
  private
    FThemeManager: TThemeManager;
    FHealthClient: IHealthClient;
    FIdentityClient: IIdentityClient;
    FSession: TDesktopSession;
    FSessionRunner, FDashboardRunner, FRequestsRunner: TApiRunner;
    // Fase 9.5: chamados pendentes já avisados (o som toca só para os novos).
    FKnownRequests: TStringList;
    // Alerta do sino: pisca enquanto houver chamado aguardando; o aviso fixo some ao dispensar
    // e volta quando chega outro chamado; o som se repete enquanto ninguém marcar "Vi o chamado".
    FPendingCount: Integer;
    FBlinkOn: Boolean;
    FAlertDismissed: Boolean;
    FLastReminder: TDateTime;
    FPages: array[0..10] of TFrame;
    FNavItems: array[0..10] of TPanel;
    FPageIndex: Integer;
    FCollapsed: Boolean;
    FFirstRunChecked: Boolean;
    FExpandedWidth: Integer;
    FWorker: THealthCheckThread;
    FCompanyIds, FEstablishmentIds: TStringList;
    FPalette: TUiPalette;
    procedure RefreshRequests;
    procedure ShowRequestAlert(const AText: string; const APending: Integer);
    procedure HideRequestAlert;
    procedure PlayRequestSound;
    function NavPanel(Sender: TObject): TPanel;
    procedure PaintNavItem(const AItem: TPanel; const AHover: Boolean);
    procedure SignedIn(const AToken: string);
    procedure FillContextCombos;
    procedure NotifyPages;
    procedure ApplyPermissions;
    procedure RefreshDashboard;
    procedure DashboardRefresh(Sender: TObject);
    procedure DashboardTable(const ATableId, AOrderId: string);
    procedure ApplyPalette;
    procedure CheckApi;
    procedure Shortcut(AShortcut: Integer);
    procedure SetApiStatus(const AText: string);
  public
    // O formulário passa a ser dono de AThemeManager e de AApiClient.
    procedure Configure(AThemeManager: TThemeManager; const AClient: IHealthClient;
      const AIdentityClient: IIdentityClient = nil; AApiClient: TApiClient = nil);
    // Mostra a tela de acesso; True quando autenticado (abre o dashboard).
    function SignInInteractive(const AMessage: string = ''): Boolean;
    procedure ShowPage(const AIndex: Integer);
    property PageIndex: Integer read FPageIndex;
    property MenuCollapsed: Boolean read FCollapsed;
    property Session: TDesktopSession read FSession;
    property Dashboard: TDashboardFrame read DashboardFrame;
    property Organization: TOrganizationFrame read OrganizationFrame;
    property Users: TUsersFrame read UsersFrame;
    property Catalog: TCatalogFrame read CatalogFrame;
    property Customers: TCustomersFrame read CustomersFrame;
    property Menus: TMenusFrame read MenusFrame;
    property Floor: TFloorFrame read FloorFrame;
    property Cash: TCashFrame read CashFrame;
    property Orders: TOrdersFrame read OrdersFrame;
    property Printing: TPrintingFrame read PrintingFrame;
  end;

var
  MainForm: TMainForm;

implementation

{$R *.dfm}

uses
  System.UITypes, System.DateUtils, Winapi.Windows, Vcl.Graphics, Vcl.Themes, Vcl.Dialogs,
  RhemAliceFood.Desktop.Core.Icons, RhemAliceFood.Desktop.Shell.Login, RhemAliceFood.Desktop.Identity.FirstRunForm, RhemAliceFood.UI.Dialog,
  RhemAliceFood.Desktop.SelfService.ServiceRequestsForm, System.Generics.Collections, Winapi.MMSystem;

const
  // Índice = Tag do item de menu; FPages, PageTitles e PageGroups têm o mesmo tamanho.
  PageTitles: array[0..10] of string = ('Dashboard', 'Salão e mesas', 'Catálogo', 'Cardápios e preços',
    'Organização', 'Usuários e perfis', 'Caixa', 'Pedidos', 'Impressão', 'Clientes', 'Backup');
  // Grupo do menu lateral de cada página (trilha "Grupo / Página" no cabeçalho).
  PageGroups: array[0..10] of string = ('Principal', 'Principal', 'Catálogo', 'Catálogo', 'Gestão', 'Gestão',
    'Operação', 'Operação', 'Operação', 'Gestão', 'Gestão');

constructor THealthCheckThread.Create(const AClient: IHealthClient);
begin
  inherited Create(True);
  FreeOnTerminate := False;
  FClient := AClient;
end;

procedure THealthCheckThread.Execute;
begin
  try
    Health := FClient.Check;
  except
    on E: Exception do Error := E.Message;
  end;
end;

{ ---------- criação e destruição ---------- }

procedure TMainForm.FormCreate(Sender: TObject);
begin
  FExpandedWidth := PanelSidebar.Width;
  FCompanyIds := TStringList.Create;
  FEstablishmentIds := TStringList.Create;
  FSessionRunner := TApiRunner.Create(Self);
  FDashboardRunner := TApiRunner.Create(Self);
  FRequestsRunner := TApiRunner.Create(Self);
  FKnownRequests := TStringList.Create;
  // Índice da página = Tag do item de menu (definido no .dfm).
  FPages[0] := DashboardFrame; FNavItems[0] := NavDashboard;
  FPages[1] := FloorFrame; FNavItems[1] := NavFloor;
  FPages[2] := CatalogFrame; FNavItems[2] := NavCatalog;
  FPages[3] := MenusFrame; FNavItems[3] := NavMenus;
  FPages[4] := OrganizationFrame; FNavItems[4] := NavOrganization;
  FPages[5] := UsersFrame; FNavItems[5] := NavUsers;
  FPages[6] := CashFrame; FNavItems[6] := NavCash;
  FPages[7] := OrdersFrame; FNavItems[7] := NavOrders;
  FPages[8] := PrintingFrame; FNavItems[8] := NavPrinting;
  FPages[9] := CustomersFrame; FNavItems[9] := NavCustomers;
  FPages[10] := BackupFrame; FNavItems[10] := NavBackup;
  DashboardFrame.OnShortcut := Shortcut;
  DashboardFrame.OnRefresh := DashboardRefresh;
  DashboardFrame.OnTable := DashboardTable;
  StatusBarMain.Panels[2].Text := 'RhemAlice-Food v' + AppVersion;
  SetApiStatus('API não verificada');
  ApplyPalette;
  ShowPage(0);
end;

procedure TMainForm.FormDestroy(Sender: TObject);
begin
  TimerHealth.Enabled := False;
  TimerApiMonitor.Enabled := False;
  if FWorker <> nil then
  begin
    FWorker.WaitFor;
    FreeAndNil(FWorker);
  end;
  // As telas (e suas chamadas em andamento) terminam antes da sessão que usam.
  FreeAndNil(FSessionRunner);
  FreeAndNil(FDashboardRunner);
  FreeAndNil(FKnownRequests);
  FreeAndNil(OrganizationFrame); FreeAndNil(UsersFrame); FreeAndNil(CatalogFrame);
  FreeAndNil(MenusFrame); FreeAndNil(FloorFrame); FreeAndNil(CashFrame); FreeAndNil(OrdersFrame);
  FreeAndNil(PrintingFrame); FreeAndNil(CustomersFrame); FreeAndNil(BackupFrame);
  FreeAndNil(FSession);
  FreeAndNil(FThemeManager);
  FCompanyIds.Free;
  FEstablishmentIds.Free;
end;

procedure TMainForm.Configure(AThemeManager: TThemeManager; const AClient: IHealthClient;
  const AIdentityClient: IIdentityClient; AApiClient: TApiClient);
var
  Notice: string;
  Page: IDesktopPage;
  I: Integer;
begin
  if (AThemeManager = nil) or (AClient = nil) then
    raise EArgumentNilException.Create('Tema e cliente HTTP são obrigatórios.');
  if FThemeManager <> nil then
    raise EInvalidOpException.Create('Desktop já configurado.');
  FThemeManager := AThemeManager;
  FHealthClient := AClient;
  FIdentityClient := AIdentityClient;
  if AApiClient <> nil then
  begin
    FSession := TDesktopSession.Create(AApiClient);
    for I := Low(FPages) to High(FPages) do
      if Supports(FPages[I], IDesktopPage, Page) then Page.AttachSession(FSession);
  end;
  Notice := FThemeManager.Restore;
  ApplyPalette;
  if Notice <> '' then StatusBarMain.Panels[1].Text := Notice;
  if FThemeManager.Warnings.Count > 0 then
    TRhemDialog.Warning('Estilos não carregados',
      'Alguns estilos não foram carregados:' + sLineBreak + FThemeManager.Warnings.Text);
  TimerApiMonitor.Enabled := True;
  CheckApi;
end;

{ ---------- autenticação ---------- }

function TMainForm.SignInInteractive(const AMessage: string): Boolean;
var Token, Message, Login: string;
begin
  Message := AMessage;
  // Primeira execução (como no Consumer): sobe o servidor local e, sem usuários, cria o administrador.
  if not FFirstRunChecked then
  begin
    FFirstRunChecked := True;
    if FHealthClient <> nil then
    begin
      Message := TFirstRun.EnsureServer(FHealthClient);
      if (Message = '') and (FSession <> nil) then
      begin
        Login := TFirstRun.EnsureAdministrator(FSession.Client);
        if Login <> '' then
          Message := 'Administrador "' + Login + '" criado. Entre com o login e a senha informados.';
      end;
    end;
    if Message = '' then
      Message := AMessage;
  end;
  if FSession <> nil then
    Result := TLoginForm.Execute(FIdentityClient, FHealthClient, Token, Message, FSession.Client)
  else
    Result := TLoginForm.Execute(FIdentityClient, FHealthClient, Token, Message);
  if Result then SignedIn(Token);
end;

procedure TMainForm.SignedIn(const AToken: string);
var Client: TApiClient;
begin
  if FSession = nil then Exit;
  Client := FSession.Client;
  StatusBarMain.Panels[1].Text := 'Carregando empresas e permissões...';
  FSessionRunner.Run(
    function: TJSONValue begin Result := Client.Get(AToken, '/v1/me/contexts'); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then begin StatusBarMain.Panels[1].Text := 'Contextos não carregados: ' + AError; Exit; end;
      FSession.SignedIn(AToken, TJSONObject(AResult.Clone));
      LabelUserName.Caption := JsonText(FSession.Contexts, 'display_name');
      if JsonBool(FSession.Contexts, 'installation') then LabelUserRole.Caption := 'Administrador'
      else LabelUserRole.Caption := JsonText(FSession.Contexts, 'login');
      FillContextCombos;
      ApplyPermissions;
      ShowPage(0); // após autenticar, abre o dashboard
      NotifyPages;
    end);
end;

procedure TMainForm.NavAccessClick(Sender: TObject);
begin
  if FSession = nil then Exit;
  TAccessCenterForm.Execute(FSession);
end;

procedure TMainForm.NavLogoutClick(Sender: TObject);
var Token: string; Client: TApiClient;
begin
  if (FSession = nil) or (FSession.Token = '') then Exit;
  if not TRhemDialog.Confirm('Encerrar sessão', 'Encerrar a sessão?', rdkQuestion, 'Encerrar', 'Cancelar') then Exit;
  Token := FSession.Token; Client := FSession.Client;
  FSession.SignedOut;
  // Revoga na API em segundo plano; o token local é descartado imediatamente.
  FSessionRunner.Run(
    function: TJSONValue begin Client.Delete(Token, '/v1/sessions/current'); Result := nil; end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer) begin end);
  LabelUserName.Caption := ''; LabelUserRole.Caption := '';
  FillContextCombos;
  NotifyPages;
  Hide;
  if not SignInInteractive('Sessão encerrada.') then Close
  else Show;
end;

{ ---------- navegação ---------- }

function TMainForm.NavPanel(Sender: TObject): TPanel;
begin
  if Sender is TPanel then Result := TPanel(Sender)
  else Result := TPanel(TControl(Sender).Parent);
end;

procedure TMainForm.PaintNavItem(const AItem: TPanel; const AHover: Boolean);
var I: Integer; Selected: Boolean;
begin
  Selected := (AItem.Tag >= Low(FNavItems)) and (AItem.Tag <= High(FNavItems)) and
    (FNavItems[AItem.Tag] = AItem) and (AItem.Tag = FPageIndex);
  if Selected then AItem.Color := FPalette.SidebarActive
  else if AHover then AItem.Color := FPalette.SidebarHover
  else AItem.Color := FPalette.Sidebar;
  for I := 0 to AItem.ControlCount - 1 do
    if AItem.Controls[I] is TLabel then
    begin
      TLabel(AItem.Controls[I]).Font.Color := FPalette.SidebarText;
      if Selected then
      begin
        TLabel(AItem.Controls[I]).Font.Color := clWhite;
        TLabel(AItem.Controls[I]).Font.Style := [fsBold];
      end
      else TLabel(AItem.Controls[I]).Font.Style := [];
    end;
end;

procedure TMainForm.NavigationItemClick(Sender: TObject);
begin
  ShowPage(TComponent(Sender).Tag);
end;

procedure TMainForm.NavigationItemEnter(Sender: TObject);
begin
  PaintNavItem(NavPanel(Sender), True);
end;

procedure TMainForm.NavigationItemLeave(Sender: TObject);
begin
  PaintNavItem(NavPanel(Sender), False);
end;

procedure TMainForm.ShowPage(const AIndex: Integer);
var I: Integer;
begin
  if (AIndex < Low(FPages)) or (AIndex > High(FPages)) then
    raise EArgumentOutOfRangeException.Create('Página indisponível.');
  FPageIndex := AIndex;
  for I := Low(FPages) to High(FPages) do
  begin
    FPages[I].Visible := I = AIndex;
    PaintNavItem(FNavItems[I], False);
  end;
  FPages[AIndex].BringToFront;
  // A tela mostra o título grande; o cabeçalho mostra a trilha de navegação.
  LabelPageTitle.Caption := PageGroups[AIndex] + '  /  ' + PageTitles[AIndex];
  // Telas de operação mostram sempre a situação atual (pedidos e caixa mudam nas outras telas).
  if (FSession <> nil) and (FSession.Token <> '') then
    case AIndex of
      0: RefreshDashboard;
      6: CashFrame.SessionChanged;
      7: OrdersFrame.SessionChanged;
      10: BackupFrame.SessionChanged;
    end;
end;

procedure TMainForm.NavCollapseClick(Sender: TObject);
var I: Integer; Item: TPanel;
begin
  FCollapsed := not FCollapsed;
  if FCollapsed then PanelSidebar.Width := MulDiv(64, CurrentPPI, 96)
  else PanelSidebar.Width := FExpandedWidth;
  LabelBrandName.Visible := not FCollapsed; LabelBrandTag.Visible := not FCollapsed;
  LabelGroup0.Visible := not FCollapsed;
  LabelGroup1.Visible := not FCollapsed and (NavCash.Visible or NavOrders.Visible or NavPrinting.Visible);
  LabelGroupCatalog.Visible := not FCollapsed and (NavCatalog.Visible or NavMenus.Visible);
  LabelGroup2.Visible := not FCollapsed and (NavCustomers.Visible or NavOrganization.Visible or NavUsers.Visible);
  // Recolhido: só ícones; o nome aparece na dica (Hint) de cada item.
  for Item in [NavDashboard, NavAccess, NavFloor, NavOrders, NavCash, NavPrinting, NavCatalog, NavMenus, NavCustomers,
    NavOrganization, NavUsers, NavBackup, NavLogout, NavCollapse] do
    for I := 0 to Item.ControlCount - 1 do
      if Item.Controls[I] is TLabel then Item.Controls[I].Visible := not FCollapsed;
  if FCollapsed then LabelNavCollapse.Caption := 'Expandir menu' else LabelNavCollapse.Caption := 'Recolher menu';
  NavCollapse.Caption := LabelNavCollapse.Caption; // nome acessível do item
  NavCollapse.Hint := LabelNavCollapse.Caption;
end;

procedure TMainForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  // Teclado: Ctrl+1..6 abre as telas; Ctrl+B recolhe/expande o menu; F5 na Impressão imprime.
  if (Key = VK_F5) and (Shift = []) and PrintingFrame.Visible then
  begin
    PrintingFrame.PrintSelected; Key := 0; Exit;
  end;
  // Pedidos: F2 novo, F3 lançar item, F4 enviar, F9 receber.
  if OrdersFrame.Visible and OrdersFrame.HandleShortcut(Key, Shift) then
  begin
    Key := 0; Exit;
  end;
  if not (ssCtrl in Shift) then Exit;
  if (Key >= Ord('1')) and (Key <= Ord('6')) and FNavItems[Key - Ord('1')].Visible then
  begin
    ShowPage(Key - Ord('1')); Key := 0;
  end
  else if Key = Ord('B') then
  begin
    NavCollapseClick(nil); Key := 0;
  end;
end;

procedure TMainForm.ApplyPermissions;
var Has: TFunc<string, Boolean>;
begin
  Has := function(ACode: string): Boolean
    begin
      Result := (FSession <> nil) and FSession.HasPermission(ACode);
    end;
  // Somente módulos existentes e permitidos ficam visíveis.
  NavFloor.Visible := Has('floor.read');
  NavCash.Visible := Has('cash.operate');
  NavOrders.Visible := Has('orders.read');
  NavPrinting.Visible := Has('print_jobs.read') or Has('production_sectors.read');
  NavCatalog.Visible := Has('catalog.read');
  NavMenus.Visible := Has('menus.read') or Has('prices.read');
  NavCustomers.Visible := Has('customers.read');
  NavOrganization.Visible := Has('companies.read') or Has('groups.read') or Has('establishments.read');
  NavUsers.Visible := Has('users.read') or Has('roles.read');
  LabelGroup0.Visible := not FCollapsed;
  LabelGroup1.Visible := not FCollapsed and (NavCash.Visible or NavOrders.Visible or NavPrinting.Visible);
  LabelGroupCatalog.Visible := not FCollapsed and (NavCatalog.Visible or NavMenus.Visible);
  LabelGroup2.Visible := not FCollapsed and (NavCustomers.Visible or NavOrganization.Visible or NavUsers.Visible);
  DashboardFrame.SetShortcuts(Has('catalog.write'), Has('floor.write'), Has('menus.write'), Has('users.write'),
    Has('orders.read'), Has('cash.operate'));
end;

procedure TMainForm.Shortcut(AShortcut: Integer);
begin
  case AShortcut of
    0: begin ShowPage(2); CatalogFrame.StartNewProduct; end;
    1: begin ShowPage(1); FloorFrame.StartNewTable; end;
    2: begin ShowPage(3); MenusFrame.StartNewMenu; end;
    3: begin ShowPage(5); UsersFrame.StartNewUser; end;
    4: ShowPage(7);
    5: ShowPage(6);
  end;
end;

{ ---------- contexto ---------- }

procedure TMainForm.FillContextCombos;
var Companies, Units: TJSONArray; Item: TJSONValue; Company: TJSONObject;
begin
  ComboBoxCompany.Items.Clear; FCompanyIds.Clear;
  ComboBoxEstablishment.Items.Clear; FEstablishmentIds.Clear;
  ComboBoxCompany.Enabled := False; ComboBoxEstablishment.Enabled := False;
  LabelPageContext.Caption := '';
  if (FSession = nil) or (FSession.Contexts = nil) then Exit;
  Companies := FSession.Contexts.GetValue('companies') as TJSONArray;
  Company := nil;
  for Item in Companies do
  begin
    ComboBoxCompany.Items.Add(JsonText(Item as TJSONObject, 'name'));
    FCompanyIds.Add(JsonText(Item as TJSONObject, 'id'));
    if JsonText(Item as TJSONObject, 'id') = FSession.CompanyId then Company := Item as TJSONObject;
  end;
  ComboBoxCompany.ItemIndex := FCompanyIds.IndexOf(FSession.CompanyId);
  ComboBoxCompany.Enabled := ComboBoxCompany.Items.Count > 0;
  LabelPageContext.Caption := FSession.CompanyName;
  if Company <> nil then
  begin
    Units := Company.GetValue('establishments') as TJSONArray;
    for Item in Units do
    begin
      ComboBoxEstablishment.Items.Add(JsonText(Item as TJSONObject, 'name'));
      FEstablishmentIds.Add(JsonText(Item as TJSONObject, 'id'));
    end;
    ComboBoxEstablishment.ItemIndex := FEstablishmentIds.IndexOf(FSession.EstablishmentId);
    ComboBoxEstablishment.Enabled := ComboBoxEstablishment.Items.Count > 0;
    if FSession.EstablishmentName <> '' then
      LabelPageContext.Caption := FSession.CompanyName + ' · ' + FSession.EstablishmentName;
  end;
  StatusBarMain.Panels[1].Text := 'Conectado como ' + JsonText(FSession.Contexts, 'display_name') + ' | ' +
    LabelPageContext.Caption;
end;

procedure TMainForm.ComboBoxCompanyChange(Sender: TObject);
var Units: TJSONArray; Item: TJSONValue; CompanyId, EstablishmentId: string;
begin
  if (FSession = nil) or (ComboBoxCompany.ItemIndex < 0) then Exit;
  CompanyId := FCompanyIds[ComboBoxCompany.ItemIndex];
  EstablishmentId := '';
  for Item in FSession.Contexts.GetValue('companies') as TJSONArray do
    if JsonText(Item as TJSONObject, 'id') = CompanyId then
    begin
      Units := (Item as TJSONObject).GetValue('establishments') as TJSONArray;
      if Units.Count > 0 then EstablishmentId := JsonText(Units.Items[0] as TJSONObject, 'id');
    end;
  FSession.SelectContext(CompanyId, EstablishmentId);
  FillContextCombos;
  NotifyPages;
end;

procedure TMainForm.ComboBoxEstablishmentChange(Sender: TObject);
begin
  if (FSession = nil) or (ComboBoxEstablishment.ItemIndex < 0) then Exit;
  FSession.SelectContext(FSession.CompanyId, FEstablishmentIds[ComboBoxEstablishment.ItemIndex]);
  FillContextCombos;
  NotifyPages;
end;

procedure TMainForm.NotifyPages;
var I: Integer; Page: IDesktopPage;
begin
  for I := Low(FPages) to High(FPages) do
    if Supports(FPages[I], IDesktopPage, Page) then Page.SessionChanged;
  RefreshDashboard;
  FKnownRequests.Clear;
  RefreshRequests;
end;

procedure TMainForm.RefreshDashboard;
var Token, EstablishmentId, EstablishmentName, Base: string; Client: TApiClient;
  CanReadFloor, CanReadOrders, CanCash: Boolean;
begin
  if (FSession = nil) or (FSession.Token = '') then
  begin
    DashboardFrame.ShowSignedOut;
    Exit;
  end;
  Token := FSession.Token; Client := FSession.Client;
  EstablishmentId := FSession.EstablishmentId; EstablishmentName := FSession.EstablishmentName;
  Base := '/v1/establishments/' + EstablishmentId;
  CanReadFloor := FSession.HasPermission('floor.read') and (EstablishmentId <> '');
  CanReadOrders := FSession.HasPermission('orders.read') and (EstablishmentId <> '');
  CanCash := FSession.HasPermission('cash.operate') and (EstablishmentId <> '');
  FDashboardRunner.Run(
    function: TJSONValue
    var Data: TJSONObject; Cash: TJSONObject;
    begin
      Data := TJSONObject.Create;
      try
        if CanReadFloor then
        begin
          Data.AddPair('rooms', Client.Get(Token, Base + '/rooms?page_size=100&active=true'));
          Data.AddPair('tables', Client.Get(Token, Base + '/tables?page_size=100&active=true'));
        end;
        // A lista traz os pedidos em andamento e todos os de hoje.
        if CanReadOrders then
          Data.AddPair('orders', Client.Get(Token, Base + '/orders'));
        if CanCash then
        begin
          Cash := Client.TryGet(Token, Base + '/cash-sessions/current'); // nil = caixa fechado
          if Cash = nil then Data.AddPair('cash', TJSONNull.Create) else Data.AddPair('cash', Cash);
        end;
      except
        Data.Free;
        raise;
      end;
      Result := Data;
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var Info: TDashboardData; Data, Row: TJSONObject; Rooms, Tables, Orders: TJSONArray; Item, Room: TJSONValue;
      Count, I, Index: Integer; Today, Status: string; OpenByTable: TStringList; PaidAt: TDateTime;
    begin
      Info := Default(TDashboardData);
      Info.EstablishmentName := EstablishmentName;
      if AError <> '' then
      begin
        StatusBarMain.Panels[1].Text := AError;
        DashboardFrame.ShowData(Info);
        Exit;
      end;
      Data := TJSONObject(AResult);
      Today := FormatDateTime('yyyy-mm-dd', Date);
      // Mesa ocupada = pedido aberto ou em fechamento nela: "id da mesa=índice do pedido".
      OpenByTable := TStringList.Create;
      try
        Orders := nil;
        Info.OrdersAvailable := Data.GetValue('orders') <> nil;
        if Info.OrdersAvailable then
        begin
          Orders := (Data.GetValue('orders') as TJSONObject).GetValue('data') as TJSONArray;
          for I := 0 to Orders.Count - 1 do
          begin
            Row := Orders.Items[I] as TJSONObject;
            Status := JsonText(Row, 'status');
            if (Status = 'open') or (Status = 'closing') then
            begin
              Inc(Info.OpenCount);
              if JsonText(Row, 'table_id') <> '' then
                OpenByTable.Values[JsonText(Row, 'table_id')] := IntToStr(I);
            end;
            if (JsonText(Row, 'business_date') <> Today) or (Status = 'cancelled') then
              Continue;
            Inc(Info.OrdersToday);
            if Status <> 'paid' then
              Continue;
            Inc(Info.PaidCount);
            Inc(Info.SalesCents, JsonInt(Row, 'total_cents'));
            // paid_at vem em UTC (ISO 8601): o gráfico usa a hora local.
            if TryISO8601ToDate(JsonText(Row, 'paid_at'), PaidAt, False) then
              Inc(Info.SalesByHour[HourOf(PaidAt)], JsonInt(Row, 'total_cents'));
            Index := -1;
            for Count := 0 to High(Info.Channels) do
              if Info.Channels[Count].Channel = JsonText(Row, 'channel') then
                Index := Count;
            if Index < 0 then
            begin
              SetLength(Info.Channels, Length(Info.Channels) + 1);
              Index := High(Info.Channels);
              Info.Channels[Index].Channel := JsonText(Row, 'channel');
            end;
            Inc(Info.Channels[Index].Count);
            Inc(Info.Channels[Index].TotalCents, JsonInt(Row, 'total_cents'));
          end;
        end;
        Info.CashAvailable := Data.GetValue('cash') <> nil;
        Info.CashOpen := Info.CashAvailable and (Data.GetValue('cash') is TJSONObject);
        Info.TablesAvailable := Data.GetValue('tables') <> nil;
        if Info.TablesAvailable then
        begin
          Rooms := (Data.GetValue('rooms') as TJSONObject).GetValue('data') as TJSONArray;
          Tables := (Data.GetValue('tables') as TJSONObject).GetValue('data') as TJSONArray;
          SetLength(Info.Tables, Tables.Count); Count := 0;
          for Item in Tables do
          begin
            Row := Item as TJSONObject;
            Info.Tables[Count].Id := JsonText(Row, 'id');
            Info.Tables[Count].Identification := JsonText(Row, 'identification');
            Info.Tables[Count].Capacity := JsonInt(Row, 'capacity');
            for Room in Rooms do
              if JsonText(Room as TJSONObject, 'id') = JsonText(Row, 'room_id') then
                Info.Tables[Count].RoomName := JsonText(Room as TJSONObject, 'name');
            Index := StrToIntDef(OpenByTable.Values[Info.Tables[Count].Id], -1);
            if (Orders <> nil) and (Index >= 0) then
            begin
              Info.Tables[Count].OrderId := JsonText(Orders.Items[Index] as TJSONObject, 'id');
              Info.Tables[Count].OrderNumber := JsonInt(Orders.Items[Index] as TJSONObject, 'number');
              Info.Tables[Count].OrderStatus := JsonText(Orders.Items[Index] as TJSONObject, 'status');
              Info.Tables[Count].TotalCents := JsonInt(Orders.Items[Index] as TJSONObject, 'total_cents');
            end;
            Inc(Count);
          end;
        end;
      finally
        OpenByTable.Free;
      end;
      DashboardFrame.ShowData(Info);
    end);
end;

procedure TMainForm.DashboardTable(const ATableId, AOrderId: string);
begin
  // Mapa de mesas do dashboard: ocupada abre o pedido; livre abre um pedido novo na mesa.
  ShowPage(7);
  if AOrderId <> '' then
    OrdersFrame.SelectOrder(AOrderId)
  else
    OrdersFrame.OpenTable(ATableId);
end;

procedure TMainForm.DashboardRefresh(Sender: TObject);
begin
  RefreshDashboard;
end;

{ ---------- tema e cores ---------- }

procedure TMainForm.ApplyPalette;
var I: Integer; Item: TPanel;
begin
  FPalette := TUiPalette.Current;
  PaintSurface(PanelContent, FPalette.Background);
  PaintSurface(PanelHeader, FPalette.Surface);
  PaintSurface(PanelHost, FPalette.Background);
  PaintSurface(PanelSidebar, FPalette.Sidebar);
  PaintSurface(PanelBrand, FPalette.Sidebar);
  for I := Low(FNavItems) to High(FNavItems) do PaintNavItem(FNavItems[I], False);
  for Item in [NavLogout, NavCollapse] do PaintNavItem(Item, False);
  LabelPageContext.StyleElements := []; LabelPageContext.Font.Color := FPalette.Muted;
  LabelUserRole.StyleElements := []; LabelUserRole.Font.Color := FPalette.Muted;
  PaintSurface(PanelTheme, FPalette.Surface);
  PaintSurface(PanelNotifications, FPalette.Surface);
  if IconsModule <> nil then
  begin
    VirtualImageTheme.ImageCollection := IconsModule.ForSurface(FPalette.Dark);
    VirtualImageNotifications.ImageCollection := IconsModule.ForSurface(FPalette.Dark);
  end;
  // Ícone mostra o tema de destino: sol no escuro, lua no claro.
  if FPalette.Dark then VirtualImageTheme.ImageName := 'sun' else VirtualImageTheme.ImageName := 'moon';
  VirtualImageNotifications.ImageName := 'bell';
  DashboardFrame.ApplyPalette(FPalette);
  Catalog.OptionsEditor.ApplyTheme;
  Orders.ApplyTheme;
end;

procedure TMainForm.ButtonThemeClick(Sender: TObject);
var Target, Candidate: string;

  function Installed(const AName: string): Boolean;
  var Name: string;
  begin
    Result := False;
    for Name in FThemeManager.AvailableStyles do
      if SameText(Name, AName) then Exit(True);
  end;

begin
  if FThemeManager = nil then Exit;
  // Só dois temas: escuro (Glow) e claro. O botão do cabeçalho alterna entre eles.
  Target := '';
  if TUiPalette.IsDarkStyle then
  begin
    for Candidate in LightStyleNames do
      if (Target = '') and Installed(Candidate) then Target := Candidate;
  end
  else if Installed(DarkStyleName) then Target := DarkStyleName;
  if Target = '' then
  begin
    StatusBarMain.Panels[1].Text := 'Estilo alternativo não instalado.';
    Exit;
  end;
  try
    FThemeManager.Apply(Target);
    StatusBarMain.Panels[1].Text := 'Tema aplicado e preferência local salva';
  except
    on E: Exception do StatusBarMain.Panels[1].Text := 'Falha ao aplicar/salvar tema: ' + E.Message;
  end;
  ApplyPalette;
end;


// Fase 9.5: o sino é a central de chamados das mesas (tablets). Consulta a cada 5 s
// (TimerRequests, no .dfm) só com sessão, filial e permissão service_requests.read; mostra quantos
// estão abertos e toca um aviso quando chega um chamado novo, sem abrir janela sozinho.
procedure TMainForm.ButtonNotificationsClick(Sender: TObject);
begin
  if (FSession = nil) or (FSession.Token = '') or (FSession.EstablishmentId = '') then
  begin
    StatusBarMain.Panels[1].Text := 'Entre no sistema e escolha a filial para ver os chamados das mesas.';
    Exit;
  end;
  if not FSession.HasPermission('service_requests.read') then
  begin
    StatusBarMain.Panels[1].Text := 'Seu perfil não tem acesso aos chamados das mesas.';
    Exit;
  end;
  TServiceRequestsForm.Execute(FSession);
  RefreshRequests;
end;

procedure TMainForm.TimerRequestsTimer(Sender: TObject);
begin
  RefreshRequests;
end;

procedure TMainForm.RefreshRequests;
var
  Token, Path: string;
  Client: TApiClient;
begin
  TimerRequests.Enabled := (FSession <> nil) and (FSession.Token <> '') and (FSession.EstablishmentId <> '') and
    FSession.HasPermission('service_requests.read');
  if not TimerRequests.Enabled then
  begin
    LabelNotificationCount.Visible := False;
    PanelNotifications.Hint := 'Chamados das mesas';
    FPendingCount := 0;
    HideRequestAlert;
    PaintSurface(PanelNotifications, FPalette.Surface);
    if FloorFrame <> nil then FloorFrame.ShowServiceCalls(nil);
    Exit;
  end;
  if FRequestsRunner.Busy then
    Exit;
  Token := FSession.Token;
  Client := FSession.Client;
  Path := '/v1/establishments/' + FSession.EstablishmentId + '/service-requests';
  FRequestsRunner.Run(
    function: TJSONValue begin Result := Client.Get(Token, Path); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var
      Item: TJSONValue;
      Row: TJSONObject;
      Pending: TStringList;
      Calls: TDictionary<string, string>;
      Fresh, Latest, Status, Text: string;
    begin
      if AError <> '' then
        Exit; // falha momentânea: mantém o último estado
      Pending := TStringList.Create;
      Calls := TDictionary<string, string>.Create;
      try
        Fresh := '';
        Latest := '';
        for Item in (AResult as TJSONObject).GetValue('data') as TJSONArray do
        begin
          Row := Item as TJSONObject;
          Status := JsonText(Row, 'status');
          if (Status <> 'pending') and (Status <> 'acknowledged') then
            Continue;
          // Coluna "Chamado" dos terminais: um texto por mesa (o mais recente prevalece).
          Text := TServiceRequestsForm.KindLabel(JsonText(Row, 'kind'));
          if Status = 'pending' then Text := 'Aguardando: ' + Text else Text := 'Visto: ' + Text;
          Calls.AddOrSetValue(JsonText(Row, 'table_id'), Text);
          if Status <> 'pending' then
            Continue;
          Pending.Add(JsonText(Row, 'id'));
          Latest := 'Mesa ' + JsonText(Row, 'table_identification') + ' · ' + JsonText(Row, 'room_name') +
            ': ' + TServiceRequestsForm.KindLabel(JsonText(Row, 'kind')) + ' (' +
            FormatDateTime('hh:nn', ISO8601ToDate(JsonText(Row, 'created_at'), False)) + ')';
          if FKnownRequests.IndexOf(JsonText(Row, 'id')) < 0 then
            Fresh := Latest;
        end;
        FPendingCount := Pending.Count;
        LabelNotificationCount.Caption := IntToStr(Pending.Count);
        LabelNotificationCount.Visible := Pending.Count > 0;
        PanelNotifications.Hint := Format('Chamados das mesas: %d aguardando', [Pending.Count]);
        if FloorFrame <> nil then FloorFrame.ShowServiceCalls(Calls);
        if Pending.Count = 0 then
        begin
          HideRequestAlert;
          FBlinkOn := False;
          PaintSurface(PanelNotifications, FPalette.Surface);
        end
        else
        begin
          if Fresh <> '' then
          begin
            // Chamado novo: o aviso fixo volta mesmo se tiver sido dispensado.
            FAlertDismissed := False;
            ShowRequestAlert(Fresh, Pending.Count);
            PlayRequestSound;
            StatusBarMain.Panels[1].Text := Fresh + ' (clique no sino para ver os chamados)';
          end
          else
          begin
            if not FAlertDismissed then
              ShowRequestAlert(Latest, Pending.Count);
            // Lembrete sonoro enquanto ninguém marcar "Vi o chamado".
            if SecondsBetween(Now, FLastReminder) >= 30 then
              PlayRequestSound;
          end;
          TimerBlink.Enabled := True;
        end;
        FKnownRequests.Assign(Pending);
      finally
        Calls.Free;
        Pending.Free;
      end;
    end);
end;

procedure TMainForm.ShowRequestAlert(const AText: string; const APending: Integer);
begin
  if APending > 1 then
    CardRequestAlert.Description := AText + sLineBreak + Format('%d chamados aguardando.', [APending])
  else
    CardRequestAlert.Description := AText;
  if not CardRequestAlert.Visible then
  begin
    // Canto inferior direito, acima da barra de status; Anchors mantém a posição ao redimensionar.
    CardRequestAlert.Left := ClientWidth - CardRequestAlert.Width - 24;
    CardRequestAlert.Top := StatusBarMain.Top - CardRequestAlert.Height - 16;
    CardRequestAlert.Visible := True;
  end;
  CardRequestAlert.BringToFront;
end;

procedure TMainForm.HideRequestAlert;
begin
  CardRequestAlert.Visible := False;
  TimerBlink.Enabled := False;
end;

procedure TMainForm.PlayRequestSound;
var
  Flash: FLASHWINFO;
begin
  FLastReminder := Now;
  if not PlaySound('Notification.Default', 0, SND_ALIAS or SND_ASYNC or SND_NODEFAULT) then
    MessageBeep(MB_ICONEXCLAMATION);
  // A barra de tarefas pisca quando o administrativo não está em primeiro plano.
  if not Application.Active then
  begin
    Flash := Default(FLASHWINFO);
    Flash.cbSize := SizeOf(Flash);
    Flash.hwnd := Handle;
    Flash.dwFlags := FLASHW_ALL or FLASHW_TIMERNOFG;
    FlashWindowEx(Flash);
  end;
end;

procedure TMainForm.TimerBlinkTimer(Sender: TObject);
begin
  if FPendingCount <= 0 then
  begin
    TimerBlink.Enabled := False;
    FBlinkOn := False;
    PaintSurface(PanelNotifications, FPalette.Surface);
    Exit;
  end;
  FBlinkOn := not FBlinkOn;
  if FBlinkOn then
    PaintSurface(PanelNotifications, FPalette.Warning)
  else
    PaintSurface(PanelNotifications, FPalette.Surface);
end;

procedure TMainForm.ButtonAlertOpenClick(Sender: TObject);
begin
  CardRequestAlert.Visible := False;
  ButtonNotificationsClick(Sender);
end;

procedure TMainForm.ButtonAlertDismissClick(Sender: TObject);
begin
  FAlertDismissed := True;
  CardRequestAlert.Visible := False;
end;

{ ---------- estado da API ---------- }

procedure TMainForm.SetApiStatus(const AText: string);
begin
  StatusBarMain.Panels[0].Text := AText;
end;

procedure TMainForm.CheckApi;
begin
  if (FWorker <> nil) or (FHealthClient = nil) then Exit;
  FWorker := THealthCheckThread.Create(FHealthClient);
  FWorker.Start;
  TimerHealth.Enabled := True;
end;

procedure TMainForm.TimerApiMonitorTimer(Sender: TObject);
begin
  CheckApi;
end;

procedure TMainForm.TimerHealthTimer(Sender: TObject);
begin
  if (FWorker = nil) or not FWorker.Finished then Exit;
  TimerHealth.Enabled := False;
  FWorker.WaitFor;
  if FWorker.Error <> '' then SetApiStatus('API local indisponível: ' + FWorker.Error)
  else SetApiStatus('Servidor local conectado | API respondeu /health');
  FreeAndNil(FWorker);
end;

end.
