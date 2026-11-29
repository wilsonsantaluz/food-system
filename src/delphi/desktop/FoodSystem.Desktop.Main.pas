unit FoodSystem.Desktop.Main;

interface

uses
  System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls,
  FoodSystem.Desktop.Theme, FoodSystem.Desktop.Http, FoodSystem.Desktop.Components,
  FoodSystem.Desktop.Pages, FoodSystem.Desktop.Access, FoodSystem.Desktop.SessionClient;

type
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
  private
    FThemeManager: TThemeManager;
    FClient: IHealthClient;
    FHeader, FSidebar, FHost: TSurfacePanel;
    FBrand, FSection: TLabel;
    FMenuButton, FHealthButton: TButton;
    FStyleSelector: TComboBox;
    FStatus: TStatusBar;
    FPages: array[0..3] of TPageFrame;
    FNavigation: array[0..3] of TNavigationButton;
    FPageIndex: Integer;
    FCollapsed: Boolean;
    FWorker: THealthCheckThread;
    FPoll: TTimer;
    procedure Navigate(Sender: TObject);
    procedure ToggleMenu(Sender: TObject);
    procedure StyleChanged(Sender: TObject);
    procedure CheckHealth(Sender: TObject);
    procedure PollHealth(Sender: TObject);
    procedure RefreshTheme;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    // The form owns AThemeManager after configuration; HTTP is interface-managed.
    procedure Configure(AThemeManager: TThemeManager; const AClient: IHealthClient;
      const AIdentityClient: IIdentityClient = nil);
    procedure ShowPage(const AIndex: Integer);
    property PageIndex: Integer read FPageIndex;
    property MenuCollapsed: Boolean read FCollapsed;
  end;

var
  MainForm: TMainForm;

implementation

uses
  System.SysUtils, System.Math, System.UITypes, Vcl.Graphics, Vcl.Themes, Vcl.Dialogs, Winapi.Windows;

const
  NavigationTitles: array[0..3] of string = ('Dashboard', 'Listagem exemplo', 'Formulário-base', 'Acesso');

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

constructor TMainForm.Create(AOwner: TComponent);
var
  I: Integer;
  Listing: TListingFrame;
  FormPage: TRecordFormFrame;
begin
  inherited CreateNew(AOwner);
  Caption := 'Food System - Administrativo | Etapa 3';
  Name := 'FoodSystemAdmin';
  Position := poScreenCenter;
  ClientWidth := 1240; ClientHeight := 900;
  Constraints.MinWidth := 1024; Constraints.MinHeight := 720;
  Font.Name := 'Segoe UI'; Font.Size := 10;
  FHeader := TSurfacePanel.Create(Self); FHeader.Parent := Self;
  FHeader.Align := alTop; FHeader.Height := 64;
  FMenuButton := TButton.Create(Self); FMenuButton.Parent := FHeader;
  FMenuButton.Name := 'ToggleMenu'; FMenuButton.Caption := 'Menu';
  FMenuButton.SetBounds(12, 10, 64, 44);
  FMenuButton.Hint := 'Recolher ou expandir navegação'; FMenuButton.ShowHint := True;
  FMenuButton.OnClick := ToggleMenu;
  FBrand := AddLabel(Self, FHeader, 'Food System  /  Administrativo', 92, 22, 13);
  FBrand.Font.Style := [fsBold];
  FHealthButton := TButton.Create(Self); FHealthButton.Parent := FHeader;
  FHealthButton.Name := 'CheckApi'; FHealthButton.Caption := 'Verificar API';
  FHealthButton.SetBounds(ClientWidth - 162, 10, 146, 44);
  FHealthButton.Anchors := [akTop, akRight]; FHealthButton.OnClick := CheckHealth;
  FStyleSelector := TComboBox.Create(Self); FStyleSelector.Parent := FHeader;
  FStyleSelector.Name := 'StyleSelector'; FStyleSelector.Style := csDropDownList;
  FStyleSelector.SetBounds(ClientWidth - 442, 18, 264, 32);
  FStyleSelector.Anchors := [akTop, akRight];
  FStyleSelector.Hint := 'Estilo VCL instalado - preferência local'; FStyleSelector.ShowHint := True;
  FStyleSelector.OnChange := StyleChanged;
  FStyleSelector.Enabled := False;
  FStatus := TStatusBar.Create(Self); FStatus.Parent := Self;
  FStatus.SimplePanel := True; FStatus.SimpleText := 'API não verificada | Dashboard demonstrativo';
  FSidebar := TSurfacePanel.Create(Self); FSidebar.Parent := Self;
  FSidebar.Name := 'MainSidebar';
  FSidebar.Caption := '';
  FSidebar.Align := alLeft; FSidebar.Width := MulDiv(240, CurrentPPI, 96);
  FSection := AddLabel(Self, FSidebar, 'ADMINISTRAÇÃO', 16, 16, 9);
  FSection.Align := alTop; FSection.AutoSize := False; FSection.Height := 48;
  FSection.Layout := tlCenter; FSection.Alignment := taCenter;
  // Insert in reverse order because alTop controls are inserted at the top.
  for I := High(FNavigation) downto 0 do
  begin
    FNavigation[I] := TNavigationButton.Create(Self);
    FNavigation[I].Parent := FSidebar; FNavigation[I].Top := 100 + I * 56;
    FNavigation[I].Name := 'Navigate' + IntToStr(I);
    FNavigation[I].Caption := Format('%d   %s', [I + 1, NavigationTitles[I]]);
    FNavigation[I].Hint := NavigationTitles[I];
    FNavigation[I].Tag := I; FNavigation[I].OnClick := Navigate;
  end;
  for I := 0 to High(FPages) do FNavigation[I].TabOrder := I;
  FHost := TSurfacePanel.Create(Self); FHost.Parent := Self; FHost.Align := alClient;
  FPages[0] := TDashboardFrame.Create(Self);
  FPages[0].Parent := FHost;
  Listing := TListingFrame.Create(Self); FPages[1] := Listing;
  Listing.Parent := FHost;
  Listing.SetItems([TListingItem.New('EX-001', 'Produto demonstrativo A', 'Dado fictício - sem cadastro'),
    TListingItem.New('EX-002', 'Produto demonstrativo B', 'Dado fictício - sem cadastro'),
    TListingItem.New('EX-003', 'Produto demonstrativo C', 'Dado fictício - sem cadastro')]);
  FormPage := TRecordFormFrame.Create(Self); FPages[2] := FormPage;
  FormPage.Parent := FHost;
  FormPage.AddTextField('Descrição ilustrativa');
  FormPage.AddTextField('Referência ilustrativa');
  FormPage.AddTextField('Observação ilustrativa');
  FPages[3] := TAccessFrame.Create(Self); FPages[3].Parent := FHost;
  for I := 0 to High(FPages) do
  begin
    FPages[I].Visible := False; FPages[I].Parent := FHost;
  end;
  FPoll := TTimer.Create(Self); FPoll.Enabled := False;
  FPoll.Interval := 100; FPoll.OnTimer := PollHealth;
  ShowPage(0);
  RefreshTheme;
end;

destructor TMainForm.Destroy;
begin
  if FPoll <> nil then FPoll.Enabled := False;
  if FWorker <> nil then
  begin
    // No queued UI callbacks capture the form. Wait only for the bounded HTTP request.
    FWorker.WaitFor; FWorker.Free;
  end;
  FThemeManager.Free;
  inherited;
end;

procedure TMainForm.Configure(AThemeManager: TThemeManager; const AClient: IHealthClient;
  const AIdentityClient: IIdentityClient);
var
  StyleName, Notice: string;
begin
  if (AThemeManager = nil) or (AClient = nil) then
    raise EArgumentNilException.Create('Tema e cliente HTTP são obrigatorios.');
  if FThemeManager <> nil then raise EInvalidOpException.Create('Desktop já configurado.');
  FThemeManager := AThemeManager; FClient := AClient;
  TAccessFrame(FPages[3]).SetClient(AIdentityClient);
  Notice := FThemeManager.Restore;
  for StyleName in FThemeManager.AvailableStyles do FStyleSelector.Items.Add(StyleName);
  FStyleSelector.ItemIndex := FStyleSelector.Items.IndexOf(TStyleManager.ActiveStyle.Name);
  FStyleSelector.Enabled := True;
  RefreshTheme;
  if Notice <> '' then FStatus.SimpleText := Notice;
  if FThemeManager.Warnings.Count > 0 then
    MessageDlg('Alguns estilos não foram carregados:' + sLineBreak + FThemeManager.Warnings.Text, mtWarning, [mbOK], 0);
end;

procedure TMainForm.ShowPage(const AIndex: Integer);
var I: Integer;
begin
  if (AIndex < 0) or (AIndex > High(FPages)) then
    raise EArgumentOutOfRangeException.Create('Página indisponível.');
  for I := 0 to High(FPages) do
  begin
    FPages[I].Visible := I = AIndex;
    FNavigation[I].Font.Style := [];
    FNavigation[I].Selected := I = AIndex;
  end;
  FPageIndex := AIndex; FNavigation[AIndex].Font.Style := [fsBold];
  FPages[AIndex].BringToFront;
end;

procedure TMainForm.Navigate(Sender: TObject);
begin
  ShowPage(TControl(Sender).Tag);
end;

procedure TMainForm.ToggleMenu(Sender: TObject);
var I: Integer;
begin
  FCollapsed := not FCollapsed;
  if FCollapsed then FSidebar.Width := MulDiv(76, CurrentPPI, 96)
  else FSidebar.Width := MulDiv(240, CurrentPPI, 96);
  FSection.Visible := not FCollapsed;
  for I := 0 to High(FPages) do
    if FCollapsed then FNavigation[I].Caption := IntToStr(I + 1)
    else FNavigation[I].Caption := Format('%d   %s', [I + 1, NavigationTitles[I]]);
end;

procedure TMainForm.RefreshTheme;
var I: Integer;
begin
  RefreshVisualTree(Self);
  Color := TUiPalette.Current.Background;
  FSidebar.Color := TUiPalette.Current.Sidebar;
  FSection.Font.Color := TUiPalette.Current.SidebarText;
  for I := 0 to High(FPages) do FPages[I].RefreshTheme;
end;

procedure TMainForm.StyleChanged(Sender: TObject);
begin
  if (FThemeManager = nil) or (FStyleSelector.ItemIndex < 0) then Exit;
  try
    FThemeManager.Apply(FStyleSelector.Text);
    FStatus.SimpleText := 'Tema aplicado e preferência local salva | Dashboard demonstrativo';
  except
    on E: Exception do
      FStatus.SimpleText := 'Falha ao aplicar/salvar tema: ' + E.Message;
  end;
  FStyleSelector.ItemIndex := FStyleSelector.Items.IndexOf(TStyleManager.ActiveStyle.Name);
  RefreshTheme;
end;

procedure TMainForm.CheckHealth(Sender: TObject);
begin
  if (FWorker <> nil) or (FClient = nil) then Exit;
  FHealthButton.Enabled := False;
  FStatus.SimpleText := 'Verificando API local... | Indicadores continuam fictícios';
  FWorker := THealthCheckThread.Create(FClient);
  FWorker.Start; FPoll.Enabled := True;
end;

procedure TMainForm.PollHealth(Sender: TObject);
begin
  if (FWorker = nil) or not FWorker.Finished then Exit;
  FPoll.Enabled := False;
  FWorker.WaitFor;
  if FWorker.Error <> '' then FStatus.SimpleText := 'Falha na API: ' + FWorker.Error
  else FStatus.SimpleText := 'API respondeu /health | ID: ' + FWorker.Health.RequestId + ' | Dashboard demonstrativo';
  FreeAndNil(FWorker);
  FHealthButton.Enabled := True;
end;

end.
