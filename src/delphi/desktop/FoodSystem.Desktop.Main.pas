unit FoodSystem.Desktop.Main;

// Formulário principal do administrativo.
// Layout, legendas e eventos estão no arquivo .dfm (abra no designer do Delphi).
// Cada tela é um TFrame com seu próprio .dfm, colocado dentro de PanelHost no
// designer deste formulário (frames "inline"); este formulário apenas as alterna, guarda a sessão (token em memória) e o contexto escolhido
// (empresa/estabelecimento). Não coloque regras de negócio nem acesso a banco aqui.

interface

uses
  System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls,
  FoodSystem.Desktop.Theme, FoodSystem.Desktop.Http, FoodSystem.Desktop.SessionClient,
  FoodSystem.Desktop.Api, FoodSystem.Desktop.Dashboard, FoodSystem.Desktop.Access,
  FoodSystem.Desktop.Organization, FoodSystem.Desktop.Users, FoodSystem.Desktop.Catalog,
  FoodSystem.Desktop.Menus, FoodSystem.Desktop.Floor;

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
    PanelHeader: TPanel;
    LabelBrand: TLabel;
    ButtonToggleMenu: TButton;
    LabelCompany: TLabel;
    ComboBoxCompany: TComboBox;
    LabelEstablishment: TLabel;
    ComboBoxEstablishment: TComboBox;
    LabelStyle: TLabel;
    ComboBoxStyle: TComboBox;
    ButtonCheckApi: TButton;
    StatusBarMain: TStatusBar;
    PanelSidebar: TPanel;
    LabelSection: TLabel;
    ButtonDashboard: TButton;
    ButtonAccess: TButton;
    ButtonOrganization: TButton;
    ButtonUsers: TButton;
    ButtonCatalog: TButton;
    ButtonMenus: TButton;
    ButtonFloor: TButton;
    PanelHost: TPanel;
    DashboardFrame: TDashboardFrame;
    AccessFrame: TAccessFrame;
    OrganizationFrame: TOrganizationFrame;
    UsersFrame: TUsersFrame;
    CatalogFrame: TCatalogFrame;
    MenusFrame: TMenusFrame;
    FloorFrame: TFloorFrame;
    TimerHealth: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure NavigationButtonClick(Sender: TObject);
    procedure ButtonToggleMenuClick(Sender: TObject);
    procedure ComboBoxStyleChange(Sender: TObject);
    procedure ButtonCheckApiClick(Sender: TObject);
    procedure TimerHealthTimer(Sender: TObject);
    procedure ComboBoxCompanyChange(Sender: TObject);
    procedure ComboBoxEstablishmentChange(Sender: TObject);
  private
    FThemeManager: TThemeManager;
    FClient: IHealthClient;
    FSession: TDesktopSession;
    FSessionRunner, FDashboardRunner: TApiRunner;
    FDashboard: TDashboardFrame;
    FAccess: TAccessFrame;
    FOrganization: TOrganizationFrame;
    FUsers: TUsersFrame;
    FCatalog: TCatalogFrame;
    FMenus: TMenusFrame;
    FFloor: TFloorFrame;
    FPages: array[0..6] of TFrame;
    FNavigation: array[0..6] of TButton;
    FPageIndex: Integer;
    FCollapsed: Boolean;
    FExpandedWidth: Integer;
    FWorker: THealthCheckThread;
    FCompanyIds, FEstablishmentIds: TStringList;
    procedure AddPage(const AIndex: Integer; const APage: TFrame; const AButton: TButton);
    procedure SignedIn(AToken: string);
    procedure SignedOut;
    procedure FillContextCombos;
    procedure NotifyPages;
    procedure RefreshDashboard;
  public
    // O formulário passa a ser dono de AThemeManager e de AApiClient.
    procedure Configure(AThemeManager: TThemeManager; const AClient: IHealthClient;
      const AIdentityClient: IIdentityClient = nil; AApiClient: TApiClient = nil);
    procedure ShowPage(const AIndex: Integer);
    property PageIndex: Integer read FPageIndex;
    property MenuCollapsed: Boolean read FCollapsed;
    property Session: TDesktopSession read FSession;
    property Dashboard: TDashboardFrame read FDashboard;
    property Access: TAccessFrame read FAccess;
    property Organization: TOrganizationFrame read FOrganization;
    property Users: TUsersFrame read FUsers;
    property Catalog: TCatalogFrame read FCatalog;
    property Menus: TMenusFrame read FMenus;
    property Floor: TFloorFrame read FFloor;
  end;

var
  MainForm: TMainForm;

implementation

{$R *.dfm}

uses
  System.SysUtils, System.UITypes, Winapi.Windows, Vcl.Graphics, Vcl.Themes, Vcl.Dialogs;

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

procedure TMainForm.FormCreate(Sender: TObject);
begin
  FExpandedWidth := PanelSidebar.Width;
  FCompanyIds := TStringList.Create;
  FEstablishmentIds := TStringList.Create;
  FSessionRunner := TApiRunner.Create(Self);
  FDashboardRunner := TApiRunner.Create(Self);
  // As telas já foram criadas pelo .dfm; aqui só associamos cada uma ao seu botão.
  FDashboard := DashboardFrame;
  AddPage(0, FDashboard, ButtonDashboard);
  FAccess := AccessFrame;
  AddPage(1, FAccess, ButtonAccess);
  FOrganization := OrganizationFrame;
  AddPage(2, FOrganization, ButtonOrganization);
  FUsers := UsersFrame;
  AddPage(3, FUsers, ButtonUsers);
  FCatalog := CatalogFrame;
  AddPage(4, FCatalog, ButtonCatalog);
  FMenus := MenusFrame;
  AddPage(5, FMenus, ButtonMenus);
  FFloor := FloorFrame;
  AddPage(6, FFloor, ButtonFloor);
  // Login e logout na tela Acesso atualizam a sessão do formulário.
  FAccess.OnSignedIn := SignedIn;
  FAccess.OnSignedOut := SignedOut;
  ShowPage(0);
end;

procedure TMainForm.AddPage(const AIndex: Integer; const APage: TFrame; const AButton: TButton);
begin
  FPages[AIndex] := APage;
  FNavigation[AIndex] := AButton;
end;

procedure TMainForm.FormDestroy(Sender: TObject);
begin
  TimerHealth.Enabled := False;
  if FWorker <> nil then
  begin
    // Nenhum callback de UI captura o formulário; aguarda apenas a requisição limitada.
    FWorker.WaitFor;
    FreeAndNil(FWorker);
  end;
  // As telas (e seus runners) são destruídas antes da sessão que elas usam.
  FreeAndNil(FSessionRunner);
  FreeAndNil(FDashboardRunner);
  FreeAndNil(FOrganization); FreeAndNil(FUsers); FreeAndNil(FCatalog);
  FreeAndNil(FMenus); FreeAndNil(FFloor);
  OrganizationFrame := nil; UsersFrame := nil; CatalogFrame := nil; MenusFrame := nil; FloorFrame := nil;
  FreeAndNil(FSession);
  FreeAndNil(FThemeManager);
  FCompanyIds.Free;
  FEstablishmentIds.Free;
end;

procedure TMainForm.Configure(AThemeManager: TThemeManager; const AClient: IHealthClient;
  const AIdentityClient: IIdentityClient; AApiClient: TApiClient);
var
  StyleName, Notice: string;
  Page: IDesktopPage;
  I: Integer;
begin
  if (AThemeManager = nil) or (AClient = nil) then
    raise EArgumentNilException.Create('Tema e cliente HTTP são obrigatórios.');
  if FThemeManager <> nil then
    raise EInvalidOpException.Create('Desktop já configurado.');
  FThemeManager := AThemeManager;
  FClient := AClient;
  FAccess.SetClient(AIdentityClient);
  if AApiClient <> nil then
  begin
    FSession := TDesktopSession.Create(AApiClient);
    for I := Low(FPages) to High(FPages) do
      if Supports(FPages[I], IDesktopPage, Page) then Page.AttachSession(FSession);
  end;
  Notice := FThemeManager.Restore;
  for StyleName in FThemeManager.AvailableStyles do
    ComboBoxStyle.Items.Add(StyleName);
  ComboBoxStyle.ItemIndex := ComboBoxStyle.Items.IndexOf(TStyleManager.ActiveStyle.Name);
  ComboBoxStyle.Enabled := True;
  FDashboard.ApplyThemeColors;
  if Notice <> '' then
    StatusBarMain.SimpleText := Notice;
  if FThemeManager.Warnings.Count > 0 then
    MessageDlg('Alguns estilos não foram carregados:' + sLineBreak + FThemeManager.Warnings.Text,
      mtWarning, [mbOK], 0);
end;

procedure TMainForm.SignedIn(AToken: string);
var Client: TApiClient;
begin
  if FSession = nil then Exit;
  Client := FSession.Client;
  StatusBarMain.SimpleText := 'Sessão iniciada. Carregando empresas e permissões...';
  FSessionRunner.Run(
    function: TJSONValue begin Result := Client.Get(AToken, '/v1/me/contexts'); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then begin StatusBarMain.SimpleText := 'Contextos não carregados: ' + AError; Exit; end;
      FSession.SignedIn(AToken, TJSONObject(AResult.Clone));
      FillContextCombos;
      StatusBarMain.SimpleText := 'Conectado como ' + JsonText(FSession.Contexts, 'display_name') +
        ' | Empresa: ' + FSession.CompanyName;
      NotifyPages;
    end);
end;

procedure TMainForm.SignedOut;
begin
  if FSession = nil then Exit;
  FSession.SignedOut;
  FillContextCombos;
  StatusBarMain.SimpleText := 'Sessão encerrada. Token descartado da memória.';
  NotifyPages;
end;

procedure TMainForm.FillContextCombos;
var Companies, Units: TJSONArray; Item: TJSONValue; Company: TJSONObject;
begin
  ComboBoxCompany.Items.Clear; FCompanyIds.Clear;
  ComboBoxEstablishment.Items.Clear; FEstablishmentIds.Clear;
  ComboBoxCompany.Enabled := False; ComboBoxEstablishment.Enabled := False;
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
  if Company = nil then Exit;
  Units := Company.GetValue('establishments') as TJSONArray;
  for Item in Units do
  begin
    ComboBoxEstablishment.Items.Add(JsonText(Item as TJSONObject, 'name'));
    FEstablishmentIds.Add(JsonText(Item as TJSONObject, 'id'));
  end;
  ComboBoxEstablishment.ItemIndex := FEstablishmentIds.IndexOf(FSession.EstablishmentId);
  ComboBoxEstablishment.Enabled := ComboBoxEstablishment.Items.Count > 0;
end;

procedure TMainForm.ComboBoxCompanyChange(Sender: TObject);
var Companies, Units: TJSONArray; Item: TJSONValue; CompanyId, EstablishmentId: string;
begin
  if (FSession = nil) or (ComboBoxCompany.ItemIndex < 0) then Exit;
  CompanyId := FCompanyIds[ComboBoxCompany.ItemIndex];
  EstablishmentId := '';
  // Ao trocar de empresa, seleciona a primeira filial acessível dela.
  Companies := FSession.Contexts.GetValue('companies') as TJSONArray;
  for Item in Companies do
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
  NotifyPages;
end;

procedure TMainForm.NotifyPages;
var I: Integer; Page: IDesktopPage;
begin
  for I := Low(FPages) to High(FPages) do
    if (FPages[I] <> FAccess) and Supports(FPages[I], IDesktopPage, Page) then Page.SessionChanged;
  RefreshDashboard;
end;

procedure TMainForm.RefreshDashboard;
var Token, CompanyId, EstablishmentId, CompanyName: string; Client: TApiClient;
  Companies, Establishments: Integer; Item: TJSONValue;
begin
  if (FSession = nil) or (FSession.Token = '') or (FSession.CompanyId = '') then
  begin
    FDashboard.ShowSignedOut;
    Exit;
  end;
  Companies := 0; Establishments := 0;
  for Item in FSession.Contexts.GetValue('companies') as TJSONArray do
  begin
    Inc(Companies);
    Inc(Establishments, ((Item as TJSONObject).GetValue('establishments') as TJSONArray).Count);
  end;
  Token := FSession.Token; Client := FSession.Client; CompanyName := FSession.CompanyName;
  CompanyId := FSession.CompanyId; EstablishmentId := FSession.EstablishmentId;
  FDashboardRunner.Run(
    function: TJSONValue
    var Data: TJSONObject;
    begin
      Data := TJSONObject.Create;
      try
        // Consultas independentes: sem permissão em uma, as outras continuam visíveis.
        try
          Data.AddPair('summary', Client.Get(Token, '/v1/companies/' + CompanyId + '/catalog-summary'));
        except
          on EApiError do Data.AddPair('summary_denied', TJSONBool.Create(True));
        end;
        if EstablishmentId <> '' then
          try
            Data.AddPair('tables', Client.Get(Token, '/v1/establishments/' + EstablishmentId +
              '/tables?page_size=1&active=true'));
          except
            on EApiError do Data.AddPair('tables_denied', TJSONBool.Create(True));
          end;
      except
        Data.Free;
        raise;
      end;
      Result := Data;
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var Summary: TDashboardSummary; Data, Part: TJSONObject; Items: TJSONArray; I: Integer;
    begin
      if AError <> '' then begin StatusBarMain.SimpleText := AError; Exit; end;
      Data := TJSONObject(AResult);
      Summary := Default(TDashboardSummary);
      Summary.CompanyName := CompanyName;
      Summary.Companies := Companies; Summary.Establishments := Establishments;
      Summary.Products := -1; Summary.Tables := -1;
      Part := Data.GetValue('summary') as TJSONObject;
      if Part <> nil then
      begin
        Summary.Products := JsonInt(Part, 'active_products');
        Items := Part.GetValue('products_by_category') as TJSONArray;
        SetLength(Summary.ProductsByCategory, Items.Count);
        for I := 0 to Items.Count - 1 do
        begin
          Summary.ProductsByCategory[I].Name := JsonText(Items.Items[I] as TJSONObject, 'category');
          Summary.ProductsByCategory[I].Count := JsonInt(Items.Items[I] as TJSONObject, 'count');
        end;
      end;
      Part := Data.GetValue('tables') as TJSONObject;
      if Part <> nil then Summary.Tables := JsonInt(Part.GetValue('meta') as TJSONObject, 'total');
      FDashboard.ShowSummary(Summary);
    end);
end;

procedure TMainForm.ShowPage(const AIndex: Integer);
var
  I: Integer;
begin
  if (AIndex < Low(FPages)) or (AIndex > High(FPages)) then
    raise EArgumentOutOfRangeException.Create('Página indisponível.');
  for I := Low(FPages) to High(FPages) do
  begin
    FPages[I].Visible := I = AIndex;
    if I = AIndex then
      FNavigation[I].Font.Style := [fsBold]
    else
      FNavigation[I].Font.Style := [];
  end;
  FPageIndex := AIndex;
  FPages[AIndex].BringToFront;
end;

procedure TMainForm.NavigationButtonClick(Sender: TObject);
begin
  // Cada botão do menu guarda no Tag o índice da página (definido no .dfm).
  ShowPage(TButton(Sender).Tag);
end;

procedure TMainForm.ButtonToggleMenuClick(Sender: TObject);
var
  I: Integer;
  Title: string;
begin
  FCollapsed := not FCollapsed;
  if FCollapsed then
    PanelSidebar.Width := MulDiv(76, CurrentPPI, 96)
  else
    PanelSidebar.Width := FExpandedWidth;
  LabelSection.Visible := not FCollapsed;
  // O Hint de cada botão começa com o nome da página; recolhido mostra só o número.
  for I := Low(FNavigation) to High(FNavigation) do
  begin
    Title := FNavigation[I].Hint;
    if Pos(':', Title) > 0 then Title := Copy(Title, 1, Pos(':', Title) - 1);
    if FCollapsed then
      FNavigation[I].Caption := IntToStr(I + 1)
    else
      FNavigation[I].Caption := Format('%d   %s', [I + 1, Title]);
  end;
end;

procedure TMainForm.ComboBoxStyleChange(Sender: TObject);
begin
  if (FThemeManager = nil) or (ComboBoxStyle.ItemIndex < 0) then Exit;
  try
    FThemeManager.Apply(ComboBoxStyle.Text);
    StatusBarMain.SimpleText := 'Tema aplicado e preferência local salva';
  except
    on E: Exception do
      StatusBarMain.SimpleText := 'Falha ao aplicar/salvar tema: ' + E.Message;
  end;
  ComboBoxStyle.ItemIndex := ComboBoxStyle.Items.IndexOf(TStyleManager.ActiveStyle.Name);
  FDashboard.ApplyThemeColors;
end;

procedure TMainForm.ButtonCheckApiClick(Sender: TObject);
begin
  if (FWorker <> nil) or (FClient = nil) then Exit;
  ButtonCheckApi.Enabled := False;
  StatusBarMain.SimpleText := 'Verificando API local...';
  FWorker := THealthCheckThread.Create(FClient);
  FWorker.Start;
  TimerHealth.Enabled := True;
end;

procedure TMainForm.TimerHealthTimer(Sender: TObject);
begin
  if (FWorker = nil) or not FWorker.Finished then Exit;
  TimerHealth.Enabled := False;
  FWorker.WaitFor;
  if FWorker.Error <> '' then
    StatusBarMain.SimpleText := 'Falha na API: ' + FWorker.Error
  else
    StatusBarMain.SimpleText := 'API respondeu /health | ID: ' + FWorker.Health.RequestId;
  FreeAndNil(FWorker);
  ButtonCheckApi.Enabled := True;
end;

end.
