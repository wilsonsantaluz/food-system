unit RhemAliceFood.Setup.Main;

// Assistente "RhemAlice-Food - Instalação e atualização" (RhemAliceFood.Setup.exe, elevado).
// Página 1 (Verificação): estado da máquina e versão publicada, com a ação certa no botão principal
// (Instalar, Atualizar para X, Reparar). Página 2 (Opções): pastas, portas, nomes na rede e
// certificado próprio, lidos da configuração atual. Página 3 (Execução): passos e log em tempo real.
// Página 4 (Concluído): endereço dos tablets. O trabalho roda numa thread; a tela só exibe.
// Modo (abas Servidor/Terminal, página 1): Servidor = comportamento de sempre; Terminal = só o Desktop,
// com o endereço do servidor da rede (sem serviço, banco, certificado, HTTP.sys nem firewall).
// Regras e passos ficam em RhemAliceFood.Setup.Engine.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.WinXPanels, Vcl.Graphics, RhemAliceFood.UI.Theme, RhemAliceFood.UI.Controls,
  RhemAliceFood.UI.DataGrid, RhemAliceFood.Setup.Engine, RhemAliceFood.Setup.QrCode;

type
  TSetupForm = class(TForm)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    Pages: TCardPanel;
    CardCheck: TCard;
    GridChecks: TRhemDataGrid;
    LabelSummary: TLabel;
    TabsMode: TRhemTabBar;
    LabelModeHint: TLabel;
    FieldTerminalServer: TRhemFormField;
    EditTerminalServer: TEdit;
    CardOptions: TCard;
    FieldInstallDir: TRhemFormField;
    EditInstallDir: TEdit;
    FieldEstablishmentName: TRhemFormField;
    EditEstablishmentName: TEdit;
    FieldServerIp: TRhemFormField;
    EditServerIp: TComboBox;
    FieldDataDir: TRhemFormField;
    EditDataDir: TEdit;
    FieldPorts: TRhemFormField;
    EditPort: TEdit;
    EditHttpsPort: TEdit;
    FieldHostNames: TRhemFormField;
    EditHostNames: TEdit;
    FieldPublicHost: TRhemFormField;
    EditPublicHost: TEdit;
    FieldCertificate: TRhemFormField;
    EditCertificate: TEdit;
    FieldSource: TRhemFormField;
    EditSource: TEdit;
    CheckRemoveCertificates: TCheckBox;
    CheckMigrateLocalCa: TCheckBox;
    CheckLoadDemo: TCheckBox;
    CardProgress: TCard;
    LabelStep: TLabel;
    ProgressBar: TProgressBar;
    MemoLog: TMemo;
    CardFinish: TCard;
    FinishMain: TPanel;
    QrHost: TPanel;
    CardsHost: TPanel;
    LabelFinishCheck: TLabel;
    LabelFinishTitle: TLabel;
    LabelFinishSubtitle: TLabel;
    LabelFinishConfigure: TLabel;
    ImageQr: TImage;
    LabelFinishUrl: TLabel;
    LabelFinishScan: TLabel;
    LabelFinishWifi: TLabel;
    CardFinishAndroid: TRhemCard;
    LabelAndroidTitle: TLabel;
    LabelAndroidText: TLabel;
    CardFinishIos: TRhemCard;
    LabelIosTitle: TLabel;
    LabelIosText: TLabel;
    CheckFinishOpen: TCheckBox;
    CheckFinishShortcut: TCheckBox;
    MemoTechnical: TMemo;
    ButtonTechnical: TRhemButton;
    FooterCard: TRhemCard;
    LabelMessage: TLabel;
    ButtonMain: TRhemButton;
    ButtonOptions: TRhemButton;
    ButtonRemove: TRhemButton;
    ButtonRefresh: TRhemButton;
    ButtonClose: TRhemButton;
    procedure FormShow(Sender: TObject);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure ButtonMainClick(Sender: TObject);
    procedure ButtonOptionsClick(Sender: TObject);
    procedure ButtonRemoveClick(Sender: TObject);
    procedure ButtonRefreshClick(Sender: TObject);
    procedure ButtonCloseClick(Sender: TObject);
    procedure TabsModeChange(Sender: TObject);
    procedure ButtonTechnicalClick(Sender: TObject);
    procedure GridChecksGetCellTone(Sender: TObject; ARow: TJSONObject; AColumn: TRhemGridColumn;
      var ATone: TRhemTone);
  private
    FState: TSetupState;
    FSource: string;
    FBusy: Boolean;
    FDone: Boolean;
    FOpenTarget: string;
    FPreview: Boolean;
    FMode: TSetupMode;
    FModeChosen: Boolean;
    FSyncingMode: Boolean;
    procedure Refresh;
    procedure ApplyMode;
    function ModeInstalled: Boolean;
    procedure FinishTerminal(const AOptions: TSetupOptions; const AWarning: string);
    procedure ShowState;
    procedure UpdateButtons;
    function ReadOptions(out AOptions: TSetupOptions): Boolean;
    procedure WriteOptions(const AOptions: TSetupOptions);
    procedure RunWork(const ATitle: string; const AWork: TProc<TSetupEngine>; const AOnSuccess: TProc = nil);
    procedure FinishInstallation(const AOptions: TSetupOptions);
    procedure AddLog(const AText: string);
  public
    // Linhas da verificação (item, situação, tom, detalhe) a partir do estado.
    class function CheckRows(const AState: TSetupState): TJSONArray; static;
    class function ActionCaption(const AState: TSetupState): string; static;
    property Source: string read FSource write FSource;
    // Verificação de layout: mostra a tela final com a configuração atual, sem instalar.
    property Preview: Boolean read FPreview write FPreview;
  end;

var
  SetupForm: TSetupForm;

implementation

{$R *.dfm}

uses
  System.DateUtils, System.StrUtils, System.UITypes, System.IOUtils, System.Hash, Vcl.Dialogs,
  RhemAliceFood.Setup.Release, RhemAliceFood.Setup.Completion, RhemAliceFood.Setup.Terminal,
  RhemAliceFood.Application.Operations.Ports, RhemAliceFood.Infrastructure.Windows.Deployment;

// Leva o trabalho da thread para a tela (procedimento sem sobrecarga: o compilador não resolve
// TThread.Queue com um método anônimo dentro de outro método anônimo).
procedure PostToUi(const AProc: TThreadProcedure);
begin
  TThread.Queue(nil, AProc);
end;

const
  ToneOk = 'success';
  ToneWarning = 'warning';
  ToneDanger = 'danger';
  ToneNeutral = 'neutral';

function LooksLikeIpv4(const AText: string): Boolean;
var
  Parts: TArray<string>;
  Part: string;
  Value: Integer;
begin
  Parts := AText.Split(['.']);
  Result := Length(Parts) = 4;
  for Part in Parts do
    Result := Result and TryStrToInt(Part, Value) and (Value >= 0) and (Value <= 255);
end;

class function TSetupForm.ActionCaption(const AState: TSetupState): string;
begin
  if AState.Options.Mode = smTerminal then
  begin
    case TSetupEngine.ActionFor(AState) of
      saInstall: Result := 'Instalar terminal ' + AState.Manifest.Version;
      saUpdate: Result := 'Atualizar terminal para ' + AState.Manifest.Version;
      saRepair: Result := 'Aplicar e reparar';
    else
      Result := 'Instalar terminal';
    end;
    Exit;
  end;
  case TSetupEngine.ActionFor(AState) of
    saInstall: Result := 'Instalar ' + AState.Manifest.Version;
    saUpdate: Result := 'Atualizar para ' + AState.Manifest.Version;
    saRepair: Result := 'Aplicar e reparar';
  else
    Result := 'Instalar';
  end;
end;

class function TSetupForm.CheckRows(const AState: TSetupState): TJSONArray;

  procedure Add(const AId, AItem, AStatus, ATone, ADetail: string);
  begin
    Result.AddElement(TJSONObject.Create.AddPair('id', AId).AddPair('item', AItem)
      .AddPair('status_label', AStatus).AddPair('tone', ATone).AddPair('detail', ADetail));
  end;

var
  Days: Integer;
begin
  Result := TJSONArray.Create;
  if AState.Options.Mode = smTerminal then
  begin
    if not AState.Terminal.Installed then
      Add('installed', 'Terminal', 'Não instalado', ToneNeutral, 'Nenhum terminal do RhemAlice-Food neste computador.')
    else if AState.Terminal.Version = '' then
      Add('installed', 'Terminal', 'Versão antiga', ToneWarning, AState.Terminal.InstallDir)
    else
      Add('installed', 'Terminal', AState.Terminal.Version, ToneOk, AState.Terminal.InstallDir);
    if not AState.ManifestLoaded then
      Add('release', 'Versão publicada', 'Indisponível', ToneDanger, AState.SourceError)
    else if AState.Terminal.Installed and (AState.Terminal.Version <> '') and
      (TRelease.CompareVersions(AState.Manifest.Version, AState.Terminal.Version) <= 0) then
      Add('release', 'Versão publicada', AState.Manifest.Version, ToneOk, 'Você já tem a versão mais nova (assinatura conferida).')
    else
      Add('release', 'Versão publicada', AState.Manifest.Version, ToneWarning,
        'Disponível para instalar (assinatura conferida). ' + AState.Manifest.Notes);
    if not AState.Terminal.Installed or (AState.Terminal.ServerUrl = '') then
      Add('server', 'Servidor da rede', 'A conferir', ToneNeutral,
        'O endereço informado é testado (/health) ao instalar; se não responder, o Setup só avisa.')
    else if AState.TerminalHealthy then
      Add('server', 'Servidor da rede', 'Respondendo', ToneOk, AState.Terminal.ServerUrl)
    else
      Add('server', 'Servidor da rede', 'Sem resposta', ToneWarning,
        AState.Terminal.ServerUrl + ' (confira o servidor, a rede e o firewall do servidor).');
    if AState.Service.Installed then
      Add('service', 'Servidor neste computador', 'Instalado', ToneWarning, AState.Options.ServiceName + ' (' +
        AState.Service.State + '). O terminal não o altera nem o remove.')
    else
      Add('service', 'Serviço, banco e firewall', 'Não se aplica', ToneNeutral,
        'O terminal não instala serviço, banco, certificados, HTTP.sys nem firewall.');
    Exit;
  end;
  if not AState.Installed then
    Add('installed', 'Instalação', 'Não instalado', ToneNeutral, 'Nenhum RhemAlice-Food neste computador.')
  else if AState.Orphan then
    Add('installed', 'Instalação', 'Incompleta', ToneWarning, 'Serviço registrado, mas sem os programas em ' +
      AState.Options.InstallDir + '. Instalar refaz tudo e mantém o banco, se existir.')
  else if AState.InstalledVersion = '' then
    Add('installed', 'Instalação', 'Versão antiga', ToneWarning, AState.Options.InstallDir + ' (anterior ao Setup)')
  else
    Add('installed', 'Instalação', AState.InstalledVersion, ToneOk, AState.Options.InstallDir);

  if not AState.ManifestLoaded then
    Add('release', 'Versão publicada', 'Indisponível', ToneDanger, AState.SourceError)
  else if AState.Installed and (AState.InstalledVersion <> '') and
    (TRelease.CompareVersions(AState.Manifest.Version, AState.InstalledVersion) <= 0) then
    Add('release', 'Versão publicada', AState.Manifest.Version, ToneOk, 'Você já tem a versão mais nova (assinatura conferida).')
  else
    Add('release', 'Versão publicada', AState.Manifest.Version, ToneWarning,
      'Disponível para instalar (assinatura conferida). ' + AState.Manifest.Notes);

  if not AState.Service.Installed then
    Add('service', 'Serviço do Windows', 'Não instalado', IfThen(AState.Installed, ToneWarning, ToneNeutral),
      'Será criado pela instalação.')
  else if AState.Service.State = 'running' then
    Add('service', 'Serviço do Windows', 'Em execução', ToneOk, AState.Options.ServiceName)
  else
    Add('service', 'Serviço do Windows', 'Parado', ToneDanger, AState.Options.ServiceName + ' (' + AState.Service.State + ')');

  if AState.Installed then
  begin
    if AState.Healthy then
      Add('health', 'Servidor respondendo', 'Sim', ToneOk, AState.HealthUrl)
    else
      Add('health', 'Servidor respondendo', 'Não', ToneDanger, AState.HealthUrl + ' — use Aplicar e reparar.');
    if AState.WebPublished then
      Add('web', 'Aplicativo dos tablets', 'Publicado', ToneOk, AState.Options.InstallDir + '\web')
    else
      Add('web', 'Aplicativo dos tablets', 'Ausente', ToneDanger, 'Use Aplicar e reparar.');
  end;

  if AState.Certificate.Found then
  begin
    Days := Trunc(AState.Certificate.NotAfter - TTimeZone.Local.ToUniversalTime(Now));
    if Days < 0 then
      Add('certificate', 'Certificado HTTPS', 'Vencido', ToneDanger, 'Use Aplicar e reparar para gerar outro.')
    else if Days <= 30 then
      Add('certificate', 'Certificado HTTPS', Format('Vence em %d dias', [Days]), ToneWarning, 'Use Aplicar e reparar para renovar.')
    else
      Add('certificate', 'Certificado HTTPS', 'Válido', ToneOk, AState.Certificate.Subject + ' · ' +
        FormatDateTime('dd/mm/yyyy', AState.Certificate.NotAfter));
  end
  else if AState.Installed then
    Add('certificate', 'Certificado HTTPS', 'Ausente', ToneDanger, 'Use Aplicar e reparar.')
  else
    Add('certificate', 'Certificado HTTPS', 'Será criado', ToneNeutral, 'CA interna + certificado do servidor.');

  if not AState.Firewall.Checked then
    Add('firewall', 'Firewall do Windows', 'Não verificado', ToneNeutral, '')
  else if AState.Firewall.HttpOpen and AState.Firewall.HttpsOpen then
    Add('firewall', 'Firewall do Windows', 'Liberado', ToneOk, Format('Portas %d e %d', [AState.Options.Port,
      AState.Options.HttpsPort]))
  else
    Add('firewall', 'Firewall do Windows', IfThen(AState.Installed, 'Bloqueado', 'Será liberado'),
      IfThen(AState.Installed, ToneDanger, ToneNeutral), Format('Portas %d e %d (perfis Domínio e Privado)',
      [AState.Options.Port, AState.Options.HttpsPort]));
end;

procedure TSetupForm.FormShow(Sender: TObject);
var
  State: TSetupState;
begin
  Pages.ActiveCard := CardCheck;
  if FPreview then
  begin
    State := TSetupEngine.Detect(FSource);
    FState := State;
    ShowState;
    FDone := True;
    FinishInstallation(State.Options);
    Exit;
  end;
  Refresh;
end;

procedure TSetupForm.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  CanClose := not FBusy;
  if FBusy then
    LabelMessage.Caption := 'Aguarde o fim da operação.';
end;

procedure TSetupForm.Refresh;
var
  Source: string;
begin
  if FBusy then
    Exit;
  FBusy := True;
  UpdateButtons;
  LabelMessage.Caption := 'Verificando este computador e a versão publicada...';
  Screen.Cursor := crAppStart;
  Source := FSource;
  TThread.CreateAnonymousThread(
    procedure
    var
      State: TSetupState;
    begin
      State := TSetupEngine.Detect(Source);
      PostToUi(
        procedure
        begin
          FState := State;
          FBusy := False;
          Screen.Cursor := crDefault;
          ShowState;
        end);
    end).Start;
end;

procedure TSetupForm.ShowState;
var
  Rows: TJSONArray;
begin
  // A escolha do usuário (aba) vale até fechar; antes dela, o modo detectado (máquina só com terminal abre nele).
  if FModeChosen then
    FState.Options.Mode := FMode
  else
    FMode := FState.Options.Mode;
  ApplyMode;
  Rows := CheckRows(FState);
  try
    GridChecks.SetRows(Rows);
  finally
    Rows.Free;
  end;
  WriteOptions(FState.Options);
  if not FState.ManifestLoaded then
    LabelSummary.Caption := 'Sem acesso à versão publicada (' + FState.Options.Source + '). Confira a internet ' +
      'ou abra o Setup na pasta com o pacote (latest.json).'
  else if FState.Options.Mode = smTerminal then
    case TSetupEngine.ActionFor(FState) of
      saInstall: LabelSummary.Caption := 'Pronto para instalar o Terminal ' + FState.Manifest.Version +
        ': só o Desktop, apontado para o servidor informado acima. Não cria serviço, banco, certificado nem firewall.';
      saUpdate: LabelSummary.Caption := 'Há uma versão nova (' + FState.Manifest.Version + '). A atualização troca só ' +
        'os programas do Desktop (guarda a versão atual) e mantém o endereço do servidor.';
      saRepair: LabelSummary.Caption := 'Você está na versão mais nova. "Aplicar e reparar" grava o que foi ' +
        'editado em Opções, reinstala o Desktop e regrava o endereço do servidor. Nada é salvo antes de clicar.';
      saNone: LabelSummary.Caption := 'A versão do terminal (' + FState.Terminal.Version + ') é mais nova que a ' +
        'publicada (' + FState.Manifest.Version + '). Nada será instalado (sem rebaixamento).';
    end
  else
    case TSetupEngine.ActionFor(FState) of
      saInstall: LabelSummary.Caption := 'Pronto para instalar a versão ' + FState.Manifest.Version +
        ': serviço do Windows, HTTPS com certificado próprio, firewall e aplicativo dos tablets.';
      saUpdate: LabelSummary.Caption := 'Há uma versão nova (' + FState.Manifest.Version + '). A atualização faz ' +
        'backup do banco e dos programas e volta sozinha para a versão atual se algo falhar.';
      saRepair: LabelSummary.Caption := 'Você está na versão mais nova. "Aplicar e reparar" grava o que foi editado ' +
        'em Opções (IP, portas, pastas), reinstala os programas e refaz certificado, firewall e serviço, sem mexer ' +
        'no banco. Nada é salvo antes de clicar.';
      saNone: LabelSummary.Caption := 'A versão instalada (' + FState.InstalledVersion + ') é mais nova que a ' +
        'publicada (' + FState.Manifest.Version + '). Nada será instalado (sem rebaixamento).';
    end;
  ButtonMain.Caption := ActionCaption(FState);
  LabelMessage.Caption := '';
  UpdateButtons;
end;

function TSetupForm.ModeInstalled: Boolean;
begin
  if FState.Options.Mode = smTerminal then
    Result := FState.Terminal.Installed
  else
    Result := FState.Installed;
end;

procedure TSetupForm.ApplyMode;
var
  Terminal: Boolean;
begin
  Terminal := FState.Options.Mode = smTerminal;
  FSyncingMode := True;
  try
    TabsMode.TabIndex := Ord(FState.Options.Mode);
  finally
    FSyncingMode := False;
  end;
  if Terminal then
    LabelModeHint.Caption := 'Terminal: instala somente o Desktop neste computador, usando o servidor de outro ' +
      'computador da rede. Não cria serviço, banco, certificado, HTTP.sys nem regra de firewall.'
  else
    LabelModeHint.Caption := 'Servidor: serviço do Windows, banco de dados, HTTPS com certificado próprio, firewall e ' +
      'aplicativo dos tablets. Use só no computador principal: a rede tem um servidor.';
  FieldTerminalServer.Visible := Terminal;
  FieldInstallDir.Caption := IfThen(Terminal, 'Pasta do Desktop (terminal)', 'Pasta dos programas');
  FieldEstablishmentName.Visible := not Terminal;
  FieldServerIp.Visible := not Terminal;
  FieldDataDir.Visible := not Terminal;
  FieldPorts.Visible := not Terminal;
  FieldHostNames.Visible := not Terminal;
  FieldPublicHost.Visible := not Terminal;
  FieldCertificate.Visible := not Terminal;
  CheckRemoveCertificates.Visible := not Terminal;
end;

procedure TSetupForm.TabsModeChange(Sender: TObject);
begin
  if FSyncingMode then
    Exit;
  FMode := TSetupMode(TabsMode.TabIndex);
  FModeChosen := True;
  FState.Options.Mode := FMode;
  ShowState;
end;

procedure TSetupForm.UpdateButtons;
var
  OnCheck, OnOptions: Boolean;
begin
  if Pages.ActiveCard = CardFinish then
  begin
    ButtonMain.Visible := False;
    ButtonOptions.Visible := False;
    ButtonRemove.Visible := False;
    ButtonRefresh.Visible := False;
    ButtonClose.Enabled := True;
    ButtonClose.Caption := 'Concluir';
    Exit;
  end;
  ButtonClose.Caption := 'Fechar';
  OnCheck := Pages.ActiveCard = CardCheck;
  OnOptions := Pages.ActiveCard = CardOptions;
  ButtonMain.Visible := OnCheck or OnOptions;
  ButtonMain.Enabled := not FBusy and FState.ManifestLoaded and (TSetupEngine.ActionFor(FState) <> saNone);
  ButtonOptions.Visible := OnCheck or OnOptions;
  ButtonOptions.Enabled := not FBusy;
  if OnOptions then ButtonOptions.Caption := 'Voltar' else ButtonOptions.Caption := 'Opções';
  ButtonRemove.Visible := (OnCheck or OnOptions) and ModeInstalled;
  ButtonRemove.Enabled := not FBusy;
  ButtonRefresh.Visible := OnCheck;
  ButtonRefresh.Enabled := not FBusy;
  ButtonClose.Enabled := not FBusy;
end;

procedure TSetupForm.WriteOptions(const AOptions: TSetupOptions);
var
  Address: string;
begin
  if AOptions.Mode = smTerminal then
  begin
    EditInstallDir.Text := FState.Terminal.InstallDir;
    EditSource.Text := AOptions.Source;
    if Trim(EditTerminalServer.Text) = '' then
      EditTerminalServer.Text := FState.Terminal.ServerUrl;
    CheckMigrateLocalCa.Visible := False;
    CheckMigrateLocalCa.Checked := False;
    CheckLoadDemo.Visible := False;
    CheckLoadDemo.Checked := False;
    Exit;
  end;
  EditEstablishmentName.Text := AOptions.EstablishmentName;
  // A lista traz os IPs desta máquina (rede local antes de VPN/Hyper-V); o campo continua editável.
  EditServerIp.Items.Clear;
  for Address in TSetupEngine.ServerAddressChoices do
    EditServerIp.Items.Add(Address);
  EditServerIp.Text := AOptions.ServerIp;
  EditInstallDir.Text := AOptions.InstallDir;
  EditDataDir.Text := AOptions.DataDir;
  EditPort.Text := IntToStr(AOptions.Port);
  EditHttpsPort.Text := IntToStr(AOptions.HttpsPort);
  EditHostNames.Text := AOptions.HostNames;
  EditPublicHost.Text := AOptions.PublicHost;
  EditCertificate.Text := AOptions.CertificateThumbprint;
  EditSource.Text := AOptions.Source;
  // Só faz sentido converter uma instalação existente que usa certificado público.
  CheckMigrateLocalCa.Visible := FState.Installed and (Trim(AOptions.CertificateThumbprint) <> '');
  CheckMigrateLocalCa.Checked := False;
  // Demonstração só em instalação nova: nunca mistura dados de exemplo com um banco que já existe.
  CheckLoadDemo.Visible := not FState.Installed and not FState.DatabasePresent;
  CheckLoadDemo.Checked := False;
end;

function TSetupForm.ReadOptions(out AOptions: TSetupOptions): Boolean;
var
  Port, HttpsPort: Integer;
  Url: string;
begin
  AOptions := FState.Options;
  if AOptions.Mode = smTerminal then
  begin
    if not TSetupTerminal.TryNormalizeUrl(EditTerminalServer.Text, Url) then
    begin
      Pages.ActiveCard := CardCheck;
      UpdateButtons;
      LabelMessage.Caption := 'Informe o endereço do servidor da rede, por exemplo 192.168.10.113:8090 ou ' +
        'https://servidor:8443.';
      if EditTerminalServer.CanFocus then
        EditTerminalServer.SetFocus;
      Exit(False);
    end;
    if Trim(EditInstallDir.Text) = '' then
    begin
      Pages.ActiveCard := CardOptions;
      UpdateButtons;
      LabelMessage.Caption := 'Informe a pasta do Desktop do terminal.';
      Exit(False);
    end;
    AOptions.ServerUrl := Url;
    AOptions.InstallDir := ExcludeTrailingPathDelimiter(Trim(EditInstallDir.Text));
    AOptions.Source := Trim(EditSource.Text);
    Exit(True);
  end;
  Result := TryStrToInt(Trim(EditPort.Text), Port) and TryStrToInt(Trim(EditHttpsPort.Text), HttpsPort) and
    (Port > 0) and (Port < 65536) and (HttpsPort > 0) and (HttpsPort < 65536) and (Port <> HttpsPort);
  if not Result then
  begin
    Pages.ActiveCard := CardOptions;
    UpdateButtons;
    LabelMessage.Caption := 'Portas inválidas: use números de 1 a 65535, diferentes entre si.';
    Exit;
  end;
  if (Trim(EditInstallDir.Text) = '') or (Trim(EditDataDir.Text) = '') then
  begin
    Pages.ActiveCard := CardOptions;
    UpdateButtons;
    LabelMessage.Caption := 'Informe as pastas dos programas e dos dados.';
    Exit(False);
  end;
  if Trim(EditEstablishmentName.Text) = '' then
  begin
    Pages.ActiveCard := CardOptions;
    UpdateButtons;
    LabelMessage.Caption := 'Informe o nome do estabelecimento (usado no certificado).';
    Exit(False);
  end;
  if (Trim(EditServerIp.Text) <> '') and not LooksLikeIpv4(Trim(EditServerIp.Text)) then
  begin
    Pages.ActiveCard := CardOptions;
    UpdateButtons;
    LabelMessage.Caption := 'IP local inválido: use o formato 192.168.1.100.';
    Exit(False);
  end;
  AOptions.EstablishmentName := Trim(EditEstablishmentName.Text);
  AOptions.ServerIp := Trim(EditServerIp.Text);
  AOptions.InstallDir := ExcludeTrailingPathDelimiter(Trim(EditInstallDir.Text));
  AOptions.DataDir := ExcludeTrailingPathDelimiter(Trim(EditDataDir.Text));
  AOptions.Port := Port;
  AOptions.HttpsPort := HttpsPort;
  AOptions.HostNames := Trim(EditHostNames.Text);
  AOptions.PublicHost := Trim(EditPublicHost.Text);
  AOptions.CertificateThumbprint := Trim(EditCertificate.Text).Replace(' ', '');
  AOptions.MigrateToLocalCa := CheckMigrateLocalCa.Visible and CheckMigrateLocalCa.Checked;
  AOptions.LoadDemo := CheckLoadDemo.Visible and CheckLoadDemo.Checked;
  if AOptions.MigrateToLocalCa then
    AOptions.CertificateThumbprint := '';
  AOptions.Source := Trim(EditSource.Text);
end;

procedure TSetupForm.AddLog(const AText: string);
begin
  MemoLog.Lines.Add(AText);
end;

procedure TSetupForm.RunWork(const ATitle: string; const AWork: TProc<TSetupEngine>; const AOnSuccess: TProc);
begin
  FBusy := True;
  FDone := False;
  MemoLog.Clear;
  ProgressBar.Position := 0;
  LabelStep.Caption := ATitle;
  Pages.ActiveCard := CardProgress;
  UpdateButtons;
  LabelMessage.Caption := 'Não desligue o computador.';
  TThread.CreateAnonymousThread(
    procedure
    var
      Engine: TSetupEngine;
      Failure: string;
    begin
      Failure := '';
      Engine := TSetupEngine.Create(
        procedure(const AText: string)
        begin
          PostToUi( procedure begin AddLog(AText); end);
        end,
        procedure(const AStep: string; const APercent: Integer)
        begin
          PostToUi( procedure begin LabelStep.Caption := AStep; ProgressBar.Position := APercent; end);
        end);
      try
        try
          AWork(Engine);
        except
          on E: Exception do
            Failure := E.Message;
        end;
      finally
        Engine.Free;
      end;
      PostToUi(
        procedure
        begin
          FBusy := False;
          FDone := Failure = '';
          if FDone then
          begin
            LabelMessage.Caption := 'Concluído.';
            if Assigned(AOnSuccess) then AOnSuccess();
          end
          else
          begin
            AddLog('ERRO: ' + Failure);
            LabelStep.Caption := 'Não concluído';
            LabelMessage.Caption := Failure;
          end;
          ButtonRefresh.Visible := Pages.ActiveCard <> CardFinish;
          ButtonRefresh.Enabled := True;
          ButtonClose.Enabled := True;
          UpdateButtons;
        end);
    end).Start;
end;

procedure TSetupForm.FinishInstallation(const AOptions: TSetupOptions);
var
  Host, SetupUrl, Url, CaFile, Hex, Fingerprint, DbPath, Line: string;
  Probe: TServiceProbe;
  Certificate: TCertificateProbe;
  I: Integer;
  Bitmap: TBitmap;
begin
  Host := AOptions.ServerIp;
  if Host = '' then
    Host := AOptions.PublicHost;
  if Host = '' then
    Host := TWindowsDeploymentProbe.HostName;
  SetupUrl := Format('http://%s:%d/setup', [Host, AOptions.Port]);
  Url := Format('https://%s:%d/tablet/menu', [Host, AOptions.HttpsPort]);
  LabelStep.Caption := 'Instalação concluída';

  // Texto técnico (recolhido): preserva todo o log e os diagnósticos.
  MemoTechnical.Clear;
  for Line in MemoLog.Lines do
    MemoTechnical.Lines.Add(Line);
  MemoTechnical.Lines.Add('');
  MemoTechnical.Lines.Add('Estabelecimento: ' + AOptions.EstablishmentName);
  MemoTechnical.Lines.Add('IP do servidor: ' + Host + '   Porta HTTPS: ' + IntToStr(AOptions.HttpsPort));
  MemoTechnical.Lines.Add('URL do sistema: ' + Url);
  MemoTechnical.Lines.Add('Página de configuração: ' + SetupUrl);
  Probe := TWindowsDeploymentProbe.Service(AOptions.ServiceName);
  MemoTechnical.Lines.Add('Serviço do Windows: ' + IfThen(Probe.Installed, Probe.State, 'não instalado'));
  DbPath := TPath.Combine(AOptions.DataDir, 'rhemalice-food.fdb');
  MemoTechnical.Lines.Add('Banco de dados: ' + IfThen(TFile.Exists(DbPath) and (TFile.GetSize(DbPath) > 0),
    'presente em ' + DbPath, 'NÃO ENCONTRADO em ' + DbPath));
  MemoTechnical.Lines.Add('Migrations: aplicadas na inicialização (health respondeu).');
  Certificate := TWindowsDeploymentProbe.Certificate(AOptions.HttpsPort);
  if Certificate.Found then
    MemoTechnical.Lines.Add('Certificado HTTPS: ' + Certificate.Subject + ', válido até ' +
      FormatDateTime('dd/mm/yyyy', Certificate.NotAfter) + ' (' + Certificate.Issuer + ')')
  else
    MemoTechnical.Lines.Add('Certificado HTTPS: não encontrado.');
  CaFile := TPath.Combine(TPath.Combine(AOptions.DataDir, 'certificates'), 'rhemalice-food-ca.crt');
  Fingerprint := '';
  if TFile.Exists(CaFile) then
  begin
    Hex := UpperCase(THashSHA2.GetHashStringFromFile(CaFile));
    for I := 1 to Length(Hex) do
    begin
      if (I > 1) and Odd(I) then
        Fingerprint := Fingerprint + ':';
      Fingerprint := Fingerprint + Hex[I];
    end;
  end;
  MemoTechnical.Lines.Add('CA local SHA-256: ' + IfThen(Fingerprint <> '', Fingerprint,
    'não se aplica (certificado público)'));
  MemoTechnical.Lines.Add('Identificador da instalação: ' + AOptions.InstallationId);

  // QR Code real da página HTTP de configuração (grande, para o leigo escanear).
  try
    Bitmap := TBitmap.Create;
    try
      TSetupQrCode.Paint(SetupUrl, Bitmap, 7);
      ImageQr.Picture.Bitmap.Assign(Bitmap);
      // O QrHost centraliza a imagem proporcionalmente; o bitmap é gerado em módulos nítidos.
    finally
      Bitmap.Free;
    end;
  except
    on E: Exception do
      MemoTechnical.Lines.Add('AVISO: QR Code não gerado: ' + E.Message);
  end;

  FinishMain.Visible := True;
  MemoTechnical.Visible := False;
  ButtonTechnical.Caption := 'Detalhes da instalação';
  LabelFinishUrl.Caption := SetupUrl;
  CheckFinishOpen.Checked := True;
  CheckFinishShortcut.Checked := True;
  FOpenTarget := TPath.Combine(AOptions.InstallDir, 'RhemAliceFood.Desktop.exe');
  ButtonClose.Caption := 'Concluir';
  Pages.ActiveCard := CardFinish;
  LabelMessage.Caption := 'Instalação concluída.';
  UpdateButtons;
end;

procedure TSetupForm.FinishTerminal(const AOptions: TSetupOptions; const AWarning: string);
var
  Line: string;
begin
  LabelStep.Caption := 'Terminal instalado';
  MemoTechnical.Clear;
  for Line in MemoLog.Lines do
    MemoTechnical.Lines.Add(Line);
  MemoTechnical.Lines.Add('');
  MemoTechnical.Lines.Add('Modo: Terminal (só o Desktop)');
  MemoTechnical.Lines.Add('Pasta do Desktop: ' + AOptions.InstallDir);
  MemoTechnical.Lines.Add('Servidor da rede: ' + AOptions.ServerUrl);
  MemoTechnical.Lines.Add('Configuração da estação: ' + TSetupTerminal.StationFile);
  MemoTechnical.Lines.Add('Configuração do terminal: ' + TSetupTerminal.ConfigFile);
  MemoTechnical.Lines.Add('Servidor da rede respondeu: ' + IfThen(AWarning = '', 'sim', 'não - ' + AWarning));
  QrHost.Visible := False;
  CardsHost.Visible := False;
  LabelFinishTitle.Caption := 'Terminal instalado!';
  LabelFinishSubtitle.Caption := 'Este computador usa o servidor da rede.';
  LabelFinishConfigure.Caption := 'Servidor configurado';
  LabelFinishUrl.Caption := AOptions.ServerUrl;
  LabelFinishScan.Caption := IfThen(AWarning = '', 'O servidor respondeu.',
    'Atenção: o servidor não respondeu agora.');
  LabelFinishWifi.WordWrap := True;
  LabelFinishWifi.Height := 66;
  LabelFinishWifi.Caption := IfThen(AWarning = '',
    'Abra o RhemAlice-Food e entre com seu usuário. Para trocar o servidor: Configurar estação, no Desktop.',
    AWarning + ' O terminal foi instalado mesmo assim.');
  FinishMain.Visible := True;
  MemoTechnical.Visible := False;
  ButtonTechnical.Caption := 'Detalhes da instalação';
  CheckFinishOpen.Checked := True;
  CheckFinishShortcut.Checked := True;
  FOpenTarget := TPath.Combine(AOptions.InstallDir, TSetupTerminal.DesktopExe);
  ButtonClose.Caption := 'Concluir';
  Pages.ActiveCard := CardFinish;
  LabelMessage.Caption := 'Instalação do terminal concluída.';
  UpdateButtons;
end;

procedure TSetupForm.ButtonMainClick(Sender: TObject);
var
  Options: TSetupOptions;
  State: TSetupState;
  Warning: string;
begin
  if FBusy or not ReadOptions(Options) then
    Exit;
  State := FState;
  if (Options.Mode = smTerminal) and (State.Installed or State.Service.Installed) and
    (MessageDlg('Este computador já tem o servidor do RhemAlice-Food instalado (' + State.Options.ServiceName +
    '). Um Terminal só usa o Desktop de outro servidor da rede, e a regra é um servidor por rede. O servidor ' +
    'existente não será alterado nem removido. Instalar o Terminal mesmo assim?', mtWarning, [mbYes, mbNo], 0) <> mrYes) then
    Exit;
  if (Options.Mode = smServer) and State.Terminal.Installed and not State.Installed and
    (MessageDlg('Este computador é um Terminal (usa o servidor ' + State.Terminal.ServerUrl + '). A regra do produto ' +
    'é um servidor por rede. Instalar um servidor aqui mesmo assim?', mtWarning, [mbYes, mbNo], 0) <> mrYes) then
    Exit;
  Warning := '';
  RunWork(ActionCaption(FState),
    procedure(AEngine: TSetupEngine)
    begin
      AEngine.Install(State, Options);
      Warning := AEngine.Warning;
    end,
    procedure
    begin
      if Options.Mode = smTerminal then
        FinishTerminal(Options, Warning)
      else
        FinishInstallation(Options);
    end);
end;

procedure TSetupForm.ButtonOptionsClick(Sender: TObject);
begin
  if Pages.ActiveCard = CardOptions then
    Pages.ActiveCard := CardCheck
  else
    Pages.ActiveCard := CardOptions;
  UpdateButtons;
end;

procedure TSetupForm.ButtonRemoveClick(Sender: TObject);
var
  Options: TSetupOptions;
  RemoveCertificates: Boolean;
begin
  if FBusy then
    Exit;
  if FState.Options.Mode = smTerminal then
  begin
    Options := FState.Options;
    Options.InstallDir := FState.Terminal.InstallDir;
    if MessageDlg('Remover o terminal do RhemAlice-Food deste computador? O Desktop e o atalho da Área de Trabalho ' +
      'saem; a configuração da estação (endereço do servidor) e os logs ficam. O servidor da rede não é afetado.',
      mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
      Exit;
    RunWork('Removendo o terminal',
      procedure(AEngine: TSetupEngine)
      begin
        AEngine.Uninstall(Options, False);
      end);
    Exit;
  end;
  if not ReadOptions(Options) then
    Exit;
  if MessageDlg('Remover o RhemAlice-Food deste computador? O serviço, o firewall, a configuração do HTTPS e ' +
    'os programas saem; o banco de dados, as imagens e os logs ficam em ' + Options.DataDir + '.',
    mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    Exit;
  RemoveCertificates := CheckRemoveCertificates.Checked;
  RunWork('Removendo',
    procedure(AEngine: TSetupEngine)
    begin
      AEngine.Uninstall(Options, RemoveCertificates);
    end);
end;

procedure TSetupForm.ButtonRefreshClick(Sender: TObject);
begin
  Pages.ActiveCard := CardCheck;
  Refresh;
end;

procedure TSetupForm.ButtonTechnicalClick(Sender: TObject);
begin
  if Pages.ActiveCard <> CardFinish then
    Exit;
  MemoTechnical.Visible := not MemoTechnical.Visible;
  FinishMain.Visible := not MemoTechnical.Visible;
  if MemoTechnical.Visible then
    ButtonTechnical.Caption := 'Voltar para a conclusão'
  else
    ButtonTechnical.Caption := 'Detalhes da instalação';
end;

procedure TSetupForm.ButtonCloseClick(Sender: TObject);
begin
  if FDone and CheckFinishShortcut.Checked and (FOpenTarget <> '') and TFile.Exists(FOpenTarget) then
    try
      TSetupCompletion.CreateDesktopShortcut(FOpenTarget, ExtractFilePath(FOpenTarget));
    except
      on E: Exception do
        AddLog('AVISO: não foi possível criar o atalho na Área de Trabalho: ' + E.Message);
    end;
  // A página /setup nunca é aberta automaticamente. A opção marca apenas o aplicativo Desktop.
  if FDone and CheckFinishOpen.Checked and (FOpenTarget <> '') and TFile.Exists(FOpenTarget) then
    try
      TSetupCompletion.OpenInUserSession(FOpenTarget, ExtractFilePath(FOpenTarget));
    except
      on E: Exception do
        AddLog('AVISO: não foi possível abrir o Desktop: ' + E.Message);
    end;
  Close;
end;

procedure TSetupForm.GridChecksGetCellTone(Sender: TObject; ARow: TJSONObject; AColumn: TRhemGridColumn;
  var ATone: TRhemTone);
var
  Tone: string;
begin
  Tone := ARow.GetValue<string>('tone', '');
  if Tone = ToneOk then ATone := rtSuccess
  else if Tone = ToneWarning then ATone := rtWarning
  else if Tone = ToneDanger then ATone := rtDanger
  else ATone := rtNeutral;
end;

end.
