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
  RhemAliceFood.Desktop.Printing.Frame, RhemAliceFood.Desktop.Users.AccessCenterFrame, RhemAliceFood.Desktop.Operations.BackupFrame,
  RhemAliceFood.Desktop.Support.Frame,
  RhemAliceFood.Desktop.Shell.UpdateController, RhemAliceFood.Desktop.Shell.UpdateForm, RhemAliceFood.Desktop.Shell.Controllers, RhemAliceFood.Desktop.Reports.DashboardController,
  System.Generics.Collections, System.Types, System.Math, RhemAliceFood.UI.Controls;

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
    ScrollNav: TScrollBox;
    PanelNavThumb: TPanel;
    PaintGroupMain: TPaintBox;
    PanelGroupMain: TPanel;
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
    PaintGroupOperation: TPaintBox;
    PanelGroupOperation: TPanel;
    PaintGroupCatalog: TPaintBox;
    PanelGroupCatalog: TPanel;
    NavCatalog: TPanel;
    VirtualImageNavCatalog: TVirtualImage;
    LabelNavCatalog: TLabel;
    NavMenus: TPanel;
    VirtualImageNavMenus: TVirtualImage;
    LabelNavMenus: TLabel;
    NavCustomers: TPanel;
    VirtualImageNavCustomers: TVirtualImage;
    LabelNavCustomers: TLabel;
    PaintGroupManagement: TPaintBox;
    PanelGroupManagement: TPanel;
    NavOrganization: TPanel;
    VirtualImageNavOrganization: TVirtualImage;
    LabelNavOrganization: TLabel;
    NavUsers: TPanel;
    VirtualImageNavUsers: TVirtualImage;
    LabelNavUsers: TLabel;
    NavBackup: TPanel;
    VirtualImageNavBackup: TVirtualImage;
    LabelNavBackup: TLabel;
    NavStock: TPanel;
    VirtualImageNavStock: TVirtualImage;
    LabelNavStock: TLabel;
    NavFinancial: TPanel;
    VirtualImageNavFinancial: TVirtualImage;
    LabelNavFinancial: TLabel;
    NavFiscal: TPanel;
    VirtualImageNavFiscal: TVirtualImage;
    LabelNavFiscal: TLabel;
    NavSupport: TPanel;
    VirtualImageNavSupport: TVirtualImage;
    LabelNavSupport: TLabel;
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
    AccessFrame: TAccessCenterFrame;
    SupportFrame: TSupportFrame;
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
    procedure ScrollNavResize(Sender: TObject);
    procedure GroupHeaderClick(Sender: TObject);
    procedure GroupHeaderPaint(Sender: TObject);
    procedure GroupHeaderEnter(Sender: TObject);
    procedure GroupHeaderLeave(Sender: TObject);
    procedure FormMouseWheel(Sender: TObject; Shift: TShiftState; WheelDelta: Integer;
      MousePos: TPoint; var Handled: Boolean);
    procedure NavigationItemClick(Sender: TObject);
    // Endereço do servidor de onde esta estação entrou (pode ser outra máquina da rede).
    function ServerBaseUrl: string;
    function WebPathOf(const ATag: Integer): string;
    procedure OpenWebModule(const APath: string);
    procedure NavigationItemEnter(Sender: TObject);
    procedure NavigationItemLeave(Sender: TObject);
    procedure NavLogoutClick(Sender: TObject);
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
    FSessions: TSessionController;
    FUpdates: TUpdateController;
    FDashboard: TDashboardController;
    FRequests: TRequestsController;
    // Alerta do sino: pisca enquanto houver chamado aguardando; o aviso fixo some ao dispensar
    // e volta quando chega outro chamado; o som se repete enquanto ninguém marcar "Vi o chamado".
    FPendingCount: Integer;
    FBlinkOn: Boolean;
    FAlertDismissed: Boolean;
    FLastReminder: TDateTime;
    FPages: array[0..12] of TFrame;
    // 0..12: páginas (frames) do Desktop; 13..15: módulos que só existem na web (abrem o navegador).
    FNavItems: array[0..15] of TPanel;
    // Menu lateral por grupos recolhíveis: cada página pertence a um grupo; a permissão e o recolhimento
    // do grupo decidem juntos se o item aparece.
    FGroupHeaders: array[0..3] of TPaintBox;
    FGroupPanels: array[0..3] of TPanel; // container filho de cada grupo: hospeda os itens dele
    FHoverGroup: Integer;
    FGroupOpen: array[0..3] of Boolean;
    FNavAllowed: array[0..15] of Boolean;
    FPageIndex: Integer;
    FCollapsed: Boolean;
    FFirstRunChecked: Boolean;
    FExpandedWidth: Integer;
    FWorker: THealthCheckThread;
    FCompanyIds, FEstablishmentIds: TStringList;
    FPalette: TUiPalette;
    FKeepContext: Boolean;
    procedure BindControllers;
    procedure RefreshContexts;
    // Instalação nova (sem empresa): a implantação acontece no navegador, em /implantacao.
    function NeedsOnboarding: Boolean;
    procedure OfferUpdate(const AInfo: TUpdateInfo);
    procedure ContextsLoaded(const AToken: string; const AContexts: TJSONObject);
    procedure ShowRequests(const AState: TRequestsState; const ACalls: TDictionary<string, string>);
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
    procedure BuildMenuGroups;
    procedure RefreshMenu;
    procedure ApplyGroupState;
    function GroupContentHeight(const AGroup: Integer; const AOpen: Boolean): Integer;
    function MenuContentHeight: Integer;
    function PageGroupOf(const APage: Integer): Integer;
    procedure UpdateNavThumb;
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
  System.UITypes, System.DateUtils, Winapi.Windows, Winapi.ShellAPI, Vcl.Graphics, Vcl.Themes, Vcl.Dialogs,
  RhemAliceFood.Desktop.Core.Icons, RhemAliceFood.Desktop.Shell.Login, RhemAliceFood.Desktop.Identity.FirstRunForm, RhemAliceFood.UI.Dialog,
  RhemAliceFood.Desktop.SelfService.ServiceRequestsForm, Winapi.MMSystem, RhemAliceFood.Desktop.Core.Tasks,
  RhemAliceFood.Desktop.Shell.Gateway, RhemAliceFood.Desktop.Shell.Context,
  RhemAliceFood.Desktop.Reports.Gateway, RhemAliceFood.Desktop.SelfService.Gateway;

const
  // Índice = Tag do item de menu; FPages, PageTitles e PageGroups têm o mesmo tamanho.
  PageTitles: array[0..12] of string = ('Dashboard', 'Salão e mesas', 'Catálogo', 'Cardápios e preços',
    'Organização', 'Usuários e perfis', 'Caixa', 'Pedidos', 'Impressão', 'Clientes', 'Backup', 'Suporte', 'Central de acesso');
  // Grupo do menu lateral de cada página (trilha "Grupo / Página" no cabeçalho).
  PageGroups: array[0..12] of string = ('Principal', 'Operação', 'Catálogo', 'Catálogo', 'Gestão', 'Gestão',
    'Operação', 'Operação', 'Operação', 'Gestão', 'Gestão', 'Gestão', 'Principal');

  // Grupos do menu lateral, na ordem de exibição, com as páginas (Tag do item) de cada um.
  MenuGroupTitles: array[0..3] of string = ('Principal', 'Operação', 'Catálogo', 'Gestão');
  MenuGroupPages: array[0..3] of array of Integer = (
    [0, 12], [1, 6, 7, 8], [2, 3], [9, 13, 14, 15, 4, 5, 10, 11]);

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
  FillChar(FNavAllowed, SizeOf(FNavAllowed), 1);
  FCompanyIds := TStringList.Create;
  FEstablishmentIds := TStringList.Create;
  BindControllers;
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
  FPages[11] := SupportFrame; FNavItems[11] := NavSupport;
  FPages[12] := AccessFrame; FNavItems[12] := NavAccess;
  FNavItems[13] := NavStock; FNavItems[14] := NavFinancial; FNavItems[15] := NavFiscal;
  BuildMenuGroups;
  OrganizationFrame.OnOrganizationSaved := RefreshContexts;
  DashboardFrame.OnShortcut := Shortcut;
  DashboardFrame.OnRefresh := DashboardRefresh;
  DashboardFrame.OnTable := DashboardTable;
  StatusBarMain.Panels[2].Text := 'RhemAlice-Food ' + AppVersion;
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
  FreeAndNil(FSessions);
  FreeAndNil(FUpdates);
  FreeAndNil(FDashboard);
  FreeAndNil(FRequests);
  FreeAndNil(OrganizationFrame); FreeAndNil(UsersFrame); FreeAndNil(CatalogFrame);
  FreeAndNil(MenusFrame); FreeAndNil(FloorFrame); FreeAndNil(CashFrame); FreeAndNil(OrdersFrame);
  FreeAndNil(PrintingFrame); FreeAndNil(CustomersFrame); FreeAndNil(BackupFrame);
  FreeAndNil(SupportFrame); FreeAndNil(AccessFrame);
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

procedure TMainForm.BindControllers;
begin
  FSessions := TSessionController.Create(NewTaskRunner,
    function: IShellGateway
    begin
      Result := nil;
      if FSession <> nil then Result := NewShellGateway(FSession.Client);
    end);
  FSessions.OnStatus := procedure(AText: string) begin StatusBarMain.Panels[1].Text := AText; end;
  FSessions.OnContexts := procedure(AToken: string; AContexts: TJSONObject) begin ContextsLoaded(AToken, AContexts); end;
  FUpdates := TUpdateController.Create(NewTaskRunner,
    function: IUpdateGateway
    begin
      Result := nil;
      if FSession <> nil then Result := NewUpdateGateway(FSession.Client);
    end);
  FUpdates.OnAvailable := procedure(AInfo: TUpdateInfo) begin OfferUpdate(AInfo); end;
  FDashboard := TDashboardController.Create(NewTaskRunner,
    function: IDashboardGateway
    begin
      Result := NewDashboardGateway(FSession);
    end);
  FDashboard.OnError := procedure(AText: string) begin StatusBarMain.Panels[1].Text := AText; end;
  FDashboard.OnData := procedure(AData: TDashboardData) begin DashboardFrame.ShowData(AData); end;
  FRequests := TRequestsController.Create(NewTaskRunner,
    function: ISelfServiceGateway
    begin
      Result := NewSelfServiceGateway(FSession);
    end);
  FRequests.OnRequests := procedure(AState: TRequestsState; ACalls: TDictionary<string, string>)
    begin
      ShowRequests(AState, ACalls);
    end;
end;

procedure TMainForm.SignedIn(const AToken: string);
begin
  FSessions.LoadContexts(AToken);
end;

procedure TMainForm.RefreshContexts;
begin
  // Empresa/estabelecimento criados depois do login só aparecem nos seletores após recarregar os contextos.
  if (FSession = nil) or (FSession.Token = '') then Exit;
  FKeepContext := True;
  FSessions.LoadContexts(FSession.Token);
end;

function TMainForm.NeedsOnboarding: Boolean;
begin
  Result := (FSession <> nil) and (FSession.Contexts <> nil) and JsonBool(FSession.Contexts, 'installation') and
    (Length(Companies(FSession.Contexts)) = 0);
end;

procedure TMainForm.ContextsLoaded(const AToken: string; const AContexts: TJSONObject);
var
  CompanyId, EstablishmentId: string;
  Keep, Found: Boolean;
  Item: TContextItem;
begin
  Keep := FKeepContext;
  FKeepContext := False;
  if Keep then
  begin
    CompanyId := FSession.CompanyId; EstablishmentId := FSession.EstablishmentId;
  end;
  FSession.SignedIn(AToken, TJSONObject(AContexts.Clone));
  if Keep then
  begin
    // Mantém a seleção atual quando ainda existe; senão fica a inicial (primeira empresa/estabelecimento).
    Found := EstablishmentId = '';
    for Item in Establishments(FSession.Contexts, CompanyId) do
      if Item.Id = EstablishmentId then Found := True;
    if Found and (EstablishmentId <> '') then
      FSession.SelectContext(CompanyId, EstablishmentId);
    FillContextCombos;
    ApplyPermissions;
    if FSession.EstablishmentId <> EstablishmentId then NotifyPages;
    Exit;
  end;
  LabelUserName.Caption := JsonText(FSession.Contexts, 'display_name');
  if JsonBool(FSession.Contexts, 'installation') then LabelUserRole.Caption := 'Administrador'
  else LabelUserRole.Caption := JsonText(FSession.Contexts, 'login');
  FillContextCombos;
  ApplyPermissions;
  ShowPage(0); // após autenticar, abre o dashboard
  NotifyPages;
  // Instalação nova (sem nenhuma empresa): a implantação é o módulo web /implantacao (abre no navegador).
  if NeedsOnboarding then
    ShellExecute(0, 'open', PChar(ServerBaseUrl + '/implantacao'), nil, nil, SW_SHOWNORMAL);
  FUpdates.Check(AToken);
end;

procedure TMainForm.OfferUpdate(const AInfo: TUpdateInfo);
var Setup: string;
begin
  Setup := InstalledSetup;
  if not TUpdateForm.Execute(AInfo, (Setup <> '') and JsonBool(FSession.Contexts, 'installation')) then Exit;
  if StartSetup(Setup) then
    Application.Terminate // o Setup substitui o executável do Desktop
  else
    TRhemDialog.Warning('Atualização', 'Não foi possível abrir o instalador: ' + Setup);
end;

procedure TMainForm.NavLogoutClick(Sender: TObject);
var Token: string;
begin
  if (FSession = nil) or (FSession.Token = '') then Exit;
  if not TRhemDialog.Confirm('Encerrar sessão', 'Encerrar a sessão?', rdkQuestion, 'Encerrar', 'Cancelar') then Exit;
  Token := FSession.Token;
  FSession.SignedOut;
  // Revoga na API em segundo plano; o token local é descartado imediatamente.
  FSessions.SignOut(Token);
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
  if AItem = nil then Exit;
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
var PageTag: Integer;
begin
  // Ícone e rótulo são filhos do painel; o índice vem sempre do painel do menu,
  // nunca do Tag do filho (que pode divergir no .dfm).
  PageTag := NavPanel(Sender).Tag;
  // Catálogo, cardápios, estoque, financeiro e fiscal são feitos no console web: abre o navegador.
  if WebPathOf(PageTag) <> '' then
    OpenWebModule(WebPathOf(PageTag))
  else
    ShowPage(PageTag);
end;

function TMainForm.ServerBaseUrl: string;
begin
  if (FSession <> nil) and (FSession.Client <> nil) then Result := FSession.Client.BaseUrl
  else Result := ApiBaseUrl(TApiHealthClient.PortFromEnvironment);
end;

// Caminho no console web (/admin) dos itens do menu que não têm tela no Desktop.
function TMainForm.WebPathOf(const ATag: Integer): string;
begin
  case ATag of
    2: Result := '/admin/catalogo/produtos';
    3: Result := '/admin/catalogo/cardapios';
    13: Result := '/admin/estoque/visao-geral';
    14: Result := '/admin/gestao/financeiro';
    15: Result := '/admin/gestao/fiscal';
  else Result := '';
  end;
end;

// Abre o console web já logado: pede à API um código de uso único (60 s) e o envia no fragmento
// (#handoff=...), que não vai ao servidor nem a logs; o web o troca por uma sessão nova do mesmo
// usuário. Se o código não puder ser obtido, abre a página normal e o web pede o login.
procedure TMainForm.OpenWebModule(const APath: string);
var
  Url, Code: string;
  Response: TJSONObject;
begin
  Url := ServerBaseUrl + APath;
  if (FSession <> nil) and (FSession.Token <> '') and (FSession.Client <> nil) then
  begin
    Screen.Cursor := crHourGlass;
    try
      try
        Response := FSession.Client.Post(FSession.Token, '/v1/sessions/handoff', '{}');
        try
          Code := JsonText(Response, 'code');
        finally
          Response.Free;
        end;
        if Code <> '' then Url := Url + '#handoff=' + Code;
      except
        on Exception do ; // sem código: o web pede o login normalmente
      end;
    finally
      Screen.Cursor := crDefault;
    end;
  end;
  ShellExecute(0, 'open', PChar(Url), nil, nil, SW_SHOWNORMAL);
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
  // Sanfona: ao abrir uma página, só o grupo dela fica aberto.
  if FGroupHeaders[0] <> nil then
  begin
    for I := Low(FGroupOpen) to High(FGroupOpen) do FGroupOpen[I] := I = PageGroupOf(AIndex);
    RefreshMenu;
  end;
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
      11: SupportFrame.SessionChanged;
      12: AccessFrame.SessionChanged;
    end;
end;

procedure TMainForm.NavCollapseClick(Sender: TObject);
var I: Integer; Item: TPanel;
begin
  FCollapsed := not FCollapsed;
  if FCollapsed then PanelSidebar.Width := MulDiv(64, CurrentPPI, 96)
  else PanelSidebar.Width := FExpandedWidth;
  LabelBrandName.Visible := not FCollapsed; LabelBrandTag.Visible := not FCollapsed;
  RefreshMenu;
  // Recolhido: só ícones; o nome aparece na dica (Hint) de cada item.
  for Item in [NavDashboard, NavAccess, NavFloor, NavOrders, NavCash, NavPrinting, NavCatalog, NavMenus, NavCustomers,
    NavOrganization, NavUsers, NavBackup, NavSupport, NavStock, NavFinancial, NavFiscal, NavLogout, NavCollapse] do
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
  if (Key >= Ord('1')) and (Key <= Ord('6')) and FNavAllowed[Key - Ord('1')] then
  begin
    ShowPage(Key - Ord('1')); Key := 0;
  end
  else if Key = Ord('B') then
  begin
    NavCollapseClick(nil); Key := 0;
  end;
end;

procedure TMainForm.BuildMenuGroups;
var G: Integer;
begin
  FGroupHeaders[0] := PaintGroupMain; FGroupHeaders[1] := PaintGroupOperation;
  FGroupHeaders[2] := PaintGroupCatalog; FGroupHeaders[3] := PaintGroupManagement;
  FGroupPanels[0] := PanelGroupMain; FGroupPanels[1] := PanelGroupOperation;
  FGroupPanels[2] := PanelGroupCatalog; FGroupPanels[3] := PanelGroupManagement;
  FHoverGroup := -1;
  for G := Low(FGroupHeaders) to High(FGroupHeaders) do
    // Sanfona: um grupo aberto por vez, o da página atual.
    FGroupOpen[G] := G = PageGroupOf(FPageIndex);
  RefreshMenu;
end;

function TMainForm.PageGroupOf(const APage: Integer): Integer;
var G, I: Integer;
begin
  for G := Low(MenuGroupPages) to High(MenuGroupPages) do
    for I := 0 to High(MenuGroupPages[G]) do
      if MenuGroupPages[G][I] = APage then Exit(G);
  Result := -1;
end;

// Altura de um grupo no menu: cabeçalho (com margens) mais, se aberto, os itens permitidos.
function TMainForm.GroupContentHeight(const AGroup: Integer; const AOpen: Boolean): Integer;
var I, Page: Integer; H: TPaintBox; Item: TPanel;
begin
  Result := 0;
  H := FGroupHeaders[AGroup];
  for I := 0 to High(MenuGroupPages[AGroup]) do
    if FNavAllowed[MenuGroupPages[AGroup][I]] then
    begin
      if Result = 0 then Result := H.Height + H.Margins.Top + H.Margins.Bottom;
      if AOpen then
      begin
        Page := MenuGroupPages[AGroup][I];
        Item := FNavItems[Page];
        Inc(Result, Item.Height + Item.Margins.Top + Item.Margins.Bottom);
      end;
    end;
end;

function TMainForm.MenuContentHeight: Integer;
var G, I, Page: Integer;
begin
  Result := 0;
  for G := Low(FGroupHeaders) to High(FGroupHeaders) do
    if FCollapsed then
    begin
      // Só ícones: sem cabeçalhos, todos os itens permitidos.
      for I := 0 to High(MenuGroupPages[G]) do
      begin
        Page := MenuGroupPages[G][I];
        if FNavAllowed[Page] then
          Inc(Result, FNavItems[Page].Height + FNavItems[Page].Margins.Top + FNavItems[Page].Margins.Bottom);
      end;
    end
    else Inc(Result, GroupContentHeight(G, FGroupOpen[G]));
end;

procedure TMainForm.ApplyGroupState;
var G, I, Page, H, Y: Integer; Any: Boolean; Item: TPanel;
begin
  ScrollNav.DisableAlign;
  try
    Y := 0;
    for G := Low(FGroupHeaders) to High(FGroupHeaders) do
    begin
      Any := False; H := 0;
      for I := 0 to High(MenuGroupPages[G]) do
      begin
        Page := MenuGroupPages[G][I];
        Item := FNavItems[Page];
        Item.Visible := FNavAllowed[Page];
        if FNavAllowed[Page] then
        begin
          // Top sequencial: o empilhamento (alTop) segue o Top, e controles ocultos guardam Top velho.
          Item.Top := H + Item.Margins.Top;
          Any := True;
          Inc(H, Item.Height + Item.Margins.Top + Item.Margins.Bottom);
        end;
      end;
      // O grupo é um container: os itens são filhos do painel dele, que aparece logo abaixo do cabeçalho.
      // Menu em ícones: sem cabeçalhos nem recuo, todos os containers ficam abertos.
      FGroupHeaders[G].Visible := Any and not FCollapsed;
      FGroupPanels[G].Height := H;
      if FCollapsed then FGroupPanels[G].Padding.Left := 0
      else FGroupPanels[G].Padding.Left := MulDiv(8, CurrentPPI, 96);
      FGroupPanels[G].Visible := Any and (FCollapsed or FGroupOpen[G]);
      // Ordem hierárquica garantida: cabeçalho, depois o container dele, depois o próximo grupo.
      if FGroupHeaders[G].Visible then
      begin
        FGroupHeaders[G].Top := Y + FGroupHeaders[G].Margins.Top;
        Inc(Y, FGroupHeaders[G].Height + FGroupHeaders[G].Margins.Top + FGroupHeaders[G].Margins.Bottom);
      end;
      FGroupPanels[G].Top := Y;
      if FGroupPanels[G].Visible then Inc(Y, FGroupPanels[G].Height);
      FGroupHeaders[G].Invalidate;
    end;
  finally
    ScrollNav.EnableAlign;
  end;
end;

// Menu em sanfona: só o grupo da página atual (ou o que o usuário abriu) mostra os itens, logo
// o conteúdo quase sempre cabe. Só quando nem um grupo cabe, o menu rola por dentro (sem barra).
procedure TMainForm.RefreshMenu;
begin
  ApplyGroupState;
  if MenuContentHeight <= ScrollNav.ClientHeight then ScrollNav.VertScrollBar.Position := 0;
  UpdateNavThumb;
end;

// Indicador discreto de rolagem (3 px) só quando o menu transborda; substitui a barra nativa.
procedure TMainForm.UpdateNavThumb;
var Total, View, Range, ThumbH: Integer;
begin
  Total := MenuContentHeight;
  View := ScrollNav.ClientHeight;
  PanelNavThumb.Visible := (Total > View) and (View > 0);
  if not PanelNavThumb.Visible then Exit;
  Range := Total - View;
  ThumbH := Max(24, MulDiv(View, View, Total));
  PanelNavThumb.Height := ThumbH;
  PanelNavThumb.Left := PanelSidebar.Width - PanelNavThumb.Width - 2;
  PanelNavThumb.Top := ScrollNav.Top + MulDiv(ScrollNav.VertScrollBar.Position, View - ThumbH, Range);
  PanelNavThumb.BringToFront;
end;

procedure TMainForm.ScrollNavResize(Sender: TObject);
begin
  if FGroupHeaders[0] <> nil then RefreshMenu;
end;

procedure TMainForm.GroupHeaderClick(Sender: TObject);
var G, I: Integer; WillOpen: Boolean;
begin
  G := TPaintBox(Sender).Tag;
  WillOpen := not FGroupOpen[G];
  // Sanfona: abrir um grupo fecha os outros; os itens nunca se somam.
  for I := Low(FGroupOpen) to High(FGroupOpen) do FGroupOpen[I] := False;
  FGroupOpen[G] := WillOpen;
  RefreshMenu;
end;

procedure TMainForm.GroupHeaderEnter(Sender: TObject);
begin
  FHoverGroup := TPaintBox(Sender).Tag;
  TPaintBox(Sender).Invalidate;
end;

procedure TMainForm.GroupHeaderLeave(Sender: TObject);
begin
  FHoverGroup := -1;
  TPaintBox(Sender).Invalidate;
end;

function MixColor(const AFrom, ATo: TColor; const APercent: Integer): TColor;
var A, B: Integer;
begin
  A := ColorToRGB(AFrom); B := ColorToRGB(ATo);
  Result := RGB(
    GetRValue(A) + (GetRValue(B) - GetRValue(A)) * APercent div 100,
    GetGValue(A) + (GetGValue(B) - GetGValue(A)) * APercent div 100,
    GetBValue(A) + (GetBValue(B) - GetBValue(A)) * APercent div 100);
end;

// Cabeçalho do grupo como "pílula" arredondada com seta (▾ aberto, ▸ fechado), como em menus de sanfona.
procedure TMainForm.GroupHeaderPaint(Sender: TObject);
var
  PB: TPaintBox; G, Cx, Cy, Arm: Integer; Fill: TColor; R: TRect;

  function S(const AValue: Integer): Integer;
  begin
    Result := MulDiv(AValue, CurrentPPI, 96);
  end;

begin
  PB := TPaintBox(Sender);
  G := PB.Tag;
  R := PB.ClientRect;
  Fill := MixColor(FPalette.Sidebar, clWhite, 9);
  if FHoverGroup = G then Fill := MixColor(FPalette.Sidebar, clWhite, 15);
  PB.Canvas.Brush.Color := FPalette.Sidebar;
  PB.Canvas.FillRect(R);
  PB.Canvas.Brush.Color := Fill;
  PB.Canvas.Pen.Style := psClear;
  PB.Canvas.RoundRect(R.Left, R.Top, R.Right + 1, R.Bottom + 1, S(20), S(20));
  PB.Canvas.Pen.Style := psSolid;
  PB.Canvas.Pen.Color := FPalette.SidebarText;
  PB.Canvas.Pen.Width := Max(1, S(2));
  Cx := S(20); Cy := R.Height div 2; Arm := S(4);
  if FGroupOpen[G] then
  begin
    PB.Canvas.MoveTo(Cx - Arm, Cy - Arm div 2);
    PB.Canvas.LineTo(Cx, Cy + Arm div 2);
    PB.Canvas.LineTo(Cx + Arm, Cy - Arm div 2);
  end
  else
  begin
    PB.Canvas.MoveTo(Cx - Arm div 2, Cy - Arm);
    PB.Canvas.LineTo(Cx + Arm div 2, Cy);
    PB.Canvas.LineTo(Cx - Arm div 2, Cy + Arm);
  end;
  PB.Canvas.Brush.Style := bsClear;
  PB.Canvas.Font.Name := 'Segoe UI';
  PB.Canvas.Font.Height := -S(13);
  PB.Canvas.Font.Color := FPalette.SidebarText;
  if FGroupOpen[G] then PB.Canvas.Font.Style := [fsBold] else PB.Canvas.Font.Style := [];
  PB.Canvas.TextOut(S(40), (R.Height - PB.Canvas.TextHeight(MenuGroupTitles[G])) div 2, MenuGroupTitles[G]);
end;

procedure TMainForm.FormMouseWheel(Sender: TObject; Shift: TShiftState; WheelDelta: Integer;
  MousePos: TPoint; var Handled: Boolean);
begin
  // A roda sobre o menu lateral rola o menu, qualquer que seja o controle com foco.
  if PtInRect(ScrollNav.ClientRect, ScrollNav.ScreenToClient(MousePos)) then
  begin
    ScrollNav.VertScrollBar.Position := ScrollNav.VertScrollBar.Position - WheelDelta div 2;
    UpdateNavThumb;
    Handled := True;
  end;
end;

procedure TMainForm.ApplyPermissions;
var
  Has: TFunc<string, Boolean>;
  Access: TMenuAccess;
begin
  Has := function(ACode: string): Boolean
    begin
      Result := (FSession <> nil) and FSession.HasPermission(ACode);
    end;
  Access := MenuAccess(Has);
  FNavAllowed[1] := Access.Floor;
  FNavAllowed[6] := Access.Cash;
  FNavAllowed[7] := Access.Orders;
  FNavAllowed[8] := Access.Printing;
  FNavAllowed[2] := Access.Catalog;
  FNavAllowed[3] := Access.Menus;
  FNavAllowed[9] := Access.Customers;
  FNavAllowed[4] := Access.Organization;
  FNavAllowed[5] := Access.Users;
  FNavAllowed[13] := Has('stock.read');
  FNavAllowed[14] := Has('financial_reports.read') or Has('payables.read') or Has('receivables.read');
  FNavAllowed[15] := Has('fiscal.read');
  RefreshMenu;
  DashboardFrame.SetShortcuts(False, Has('floor.write'), False, Has('users.write'),
    Has('orders.read'), Has('cash.operate'));
end;

procedure TMainForm.Shortcut(AShortcut: Integer);
begin
  case AShortcut of
    0: OpenWebModule('/admin/catalogo/montar');
    1: begin ShowPage(1); FloorFrame.StartNewTable; end;
    2: OpenWebModule('/admin/catalogo/montar');
    3: begin ShowPage(5); UsersFrame.StartNewUser; end;
    4: ShowPage(7);
    5: ShowPage(6);
  end;
end;

{ ---------- contexto ---------- }

procedure TMainForm.FillContextCombos;
var
  Item: TContextItem;
begin
  ComboBoxCompany.Items.Clear; FCompanyIds.Clear;
  ComboBoxEstablishment.Items.Clear; FEstablishmentIds.Clear;
  ComboBoxCompany.Enabled := False; ComboBoxEstablishment.Enabled := False;
  LabelPageContext.Caption := '';
  if (FSession = nil) or (FSession.Contexts = nil) then Exit;
  for Item in Companies(FSession.Contexts) do
  begin
    ComboBoxCompany.Items.Add(Item.Name);
    FCompanyIds.Add(Item.Id);
  end;
  ComboBoxCompany.ItemIndex := FCompanyIds.IndexOf(FSession.CompanyId);
  ComboBoxCompany.Enabled := ComboBoxCompany.Items.Count > 0;
  LabelPageContext.Caption := FSession.CompanyName;
  if FCompanyIds.IndexOf(FSession.CompanyId) >= 0 then
  begin
    for Item in Establishments(FSession.Contexts, FSession.CompanyId) do
    begin
      ComboBoxEstablishment.Items.Add(Item.Name);
      FEstablishmentIds.Add(Item.Id);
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
var
  CompanyId, EstablishmentId: string;
  Units: TArray<TContextItem>;
begin
  if (FSession = nil) or (ComboBoxCompany.ItemIndex < 0) then Exit;
  CompanyId := FCompanyIds[ComboBoxCompany.ItemIndex];
  EstablishmentId := '';
  Units := Establishments(FSession.Contexts, CompanyId);
  if Length(Units) > 0 then
    EstablishmentId := Units[0].Id;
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
  FRequests.Forget;
  RefreshRequests;
end;

procedure TMainForm.RefreshDashboard;
var
  HasUnit: Boolean;
begin
  if (FSession = nil) or (FSession.Token = '') then
  begin
    DashboardFrame.ShowSignedOut;
    Exit;
  end;
  HasUnit := FSession.EstablishmentId <> '';
  FDashboard.Load(FSession.EstablishmentName, HasUnit and FSession.HasPermission('floor.read'),
    HasUnit and FSession.HasPermission('orders.read'), HasUnit and FSession.HasPermission('cash.operate'));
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
  ScrollNav.Color := FPalette.Sidebar;
  for I := Low(FGroupPanels) to High(FGroupPanels) do
    if FGroupPanels[I] <> nil then PaintSurface(FGroupPanels[I], FPalette.Sidebar);
  for I := Low(FGroupHeaders) to High(FGroupHeaders) do
    if FGroupHeaders[I] <> nil then FGroupHeaders[I].Invalidate;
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
  FRequests.Refresh;
end;

procedure TMainForm.ShowRequests(const AState: TRequestsState; const ACalls: TDictionary<string, string>);
begin
  FPendingCount := AState.Pending;
  LabelNotificationCount.Caption := IntToStr(AState.Pending);
  LabelNotificationCount.Visible := AState.Pending > 0;
  PanelNotifications.Hint := Format('Chamados das mesas: %d aguardando', [AState.Pending]);
  if FloorFrame <> nil then FloorFrame.ShowServiceCalls(ACalls);
  if AState.Pending = 0 then
  begin
    HideRequestAlert;
    FBlinkOn := False;
    PaintSurface(PanelNotifications, FPalette.Surface);
    Exit;
  end;
  if AState.Fresh <> '' then
  begin
    // Chamado novo: o aviso fixo volta mesmo se tiver sido dispensado.
    FAlertDismissed := False;
    ShowRequestAlert(AState.Fresh, AState.Pending);
    PlayRequestSound;
    StatusBarMain.Panels[1].Text := AState.Fresh + ' (clique no sino para ver os chamados)';
  end
  else
  begin
    if not FAlertDismissed then
      ShowRequestAlert(AState.Latest, AState.Pending);
    // Lembrete sonoro enquanto ninguém marcar "Vi o chamado".
    if SecondsBetween(Now, FLastReminder) >= 30 then
      PlayRequestSound;
  end;
  TimerBlink.Enabled := True;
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
  if FWorker.Error <> '' then SetApiStatus('Servidor indisponível (' + ApiServerDescription + '): ' + FWorker.Error)
  else SetApiStatus('Servidor local conectado | API respondeu /health');
  FreeAndNil(FWorker);
end;

end.
