unit FoodSystem.Desktop.Main;

// Formulário principal do administrativo.
// Layout, legendas e eventos estão no arquivo .dfm (abra no designer do Delphi).
// Cada tela é um TFrame com seu próprio .dfm; este formulário apenas as exibe
// dentro de PanelHost. Não coloque regras de negócio nem acesso a banco aqui.

interface

uses
  System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls,
  FoodSystem.Desktop.Theme, FoodSystem.Desktop.Http, FoodSystem.Desktop.SessionClient,
  FoodSystem.Desktop.Dashboard, FoodSystem.Desktop.Listing,
  FoodSystem.Desktop.RecordForm, FoodSystem.Desktop.Access;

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
    ButtonToggleMenu: TButton;
    LabelBrand: TLabel;
    ComboBoxStyle: TComboBox;
    ButtonCheckApi: TButton;
    StatusBarMain: TStatusBar;
    PanelSidebar: TPanel;
    LabelSection: TLabel;
    ButtonDashboard: TButton;
    ButtonListing: TButton;
    ButtonRecordForm: TButton;
    ButtonAccess: TButton;
    PanelHost: TPanel;
    TimerHealth: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure NavigationButtonClick(Sender: TObject);
    procedure ButtonToggleMenuClick(Sender: TObject);
    procedure ComboBoxStyleChange(Sender: TObject);
    procedure ButtonCheckApiClick(Sender: TObject);
    procedure TimerHealthTimer(Sender: TObject);
  private
    FThemeManager: TThemeManager;
    FClient: IHealthClient;
    FDashboard: TDashboardFrame;
    FListing: TListingFrame;
    FRecordForm: TRecordFormFrame;
    FAccess: TAccessFrame;
    FPages: array[0..3] of TFrame;
    FNavigation: array[0..3] of TButton;
    FPageIndex: Integer;
    FCollapsed: Boolean;
    FExpandedWidth: Integer;
    FWorker: THealthCheckThread;
    procedure AddPage(const AIndex: Integer; const APage: TFrame; const AButton: TButton);
  public
    // O formulário passa a ser dono de AThemeManager; HTTP é gerenciado por interface.
    procedure Configure(AThemeManager: TThemeManager; const AClient: IHealthClient;
      const AIdentityClient: IIdentityClient = nil);
    procedure ShowPage(const AIndex: Integer);
    property PageIndex: Integer read FPageIndex;
    property MenuCollapsed: Boolean read FCollapsed;
    property Dashboard: TDashboardFrame read FDashboard;
    property Listing: TListingFrame read FListing;
    property RecordForm: TRecordFormFrame read FRecordForm;
    property Access: TAccessFrame read FAccess;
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
  FDashboard := TDashboardFrame.Create(Self);
  AddPage(0, FDashboard, ButtonDashboard);
  FListing := TListingFrame.Create(Self);
  AddPage(1, FListing, ButtonListing);
  FListing.SetItems([
    TListingItem.New('EX-001', 'Produto demonstrativo A', 'Dado fictício - sem cadastro'),
    TListingItem.New('EX-002', 'Produto demonstrativo B', 'Dado fictício - sem cadastro'),
    TListingItem.New('EX-003', 'Produto demonstrativo C', 'Dado fictício - sem cadastro')]);
  FRecordForm := TRecordFormFrame.Create(Self);
  AddPage(2, FRecordForm, ButtonRecordForm);
  FAccess := TAccessFrame.Create(Self);
  AddPage(3, FAccess, ButtonAccess);
  ShowPage(0);
end;

procedure TMainForm.AddPage(const AIndex: Integer; const APage: TFrame; const AButton: TButton);
begin
  APage.Visible := False;
  APage.Parent := PanelHost;
  APage.Align := alClient;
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
  FreeAndNil(FThemeManager);
end;

procedure TMainForm.Configure(AThemeManager: TThemeManager; const AClient: IHealthClient;
  const AIdentityClient: IIdentityClient);
var
  StyleName, Notice: string;
begin
  if (AThemeManager = nil) or (AClient = nil) then
    raise EArgumentNilException.Create('Tema e cliente HTTP são obrigatórios.');
  if FThemeManager <> nil then
    raise EInvalidOpException.Create('Desktop já configurado.');
  FThemeManager := AThemeManager;
  FClient := AClient;
  FAccess.SetClient(AIdentityClient);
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
begin
  FCollapsed := not FCollapsed;
  if FCollapsed then
    PanelSidebar.Width := MulDiv(76, CurrentPPI, 96)
  else
    PanelSidebar.Width := FExpandedWidth;
  LabelSection.Visible := not FCollapsed;
  // O Hint de cada botão guarda o nome da página; recolhido mostra só o número.
  for I := Low(FNavigation) to High(FNavigation) do
    if FCollapsed then
      FNavigation[I].Caption := IntToStr(I + 1)
    else
      FNavigation[I].Caption := Format('%d   %s', [I + 1, FNavigation[I].Hint]);
end;

procedure TMainForm.ComboBoxStyleChange(Sender: TObject);
begin
  if (FThemeManager = nil) or (ComboBoxStyle.ItemIndex < 0) then Exit;
  try
    FThemeManager.Apply(ComboBoxStyle.Text);
    StatusBarMain.SimpleText := 'Tema aplicado e preferência local salva | Dashboard demonstrativo';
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
  StatusBarMain.SimpleText := 'Verificando API local... | Indicadores continuam fictícios';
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
    StatusBarMain.SimpleText := 'API respondeu /health | ID: ' + FWorker.Health.RequestId +
      ' | Dashboard demonstrativo';
  FreeAndNil(FWorker);
  ButtonCheckApi.Enabled := True;
end;

end.
