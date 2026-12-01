unit RhemAliceFood.Setup.Main;

// Assistente "RhemAlice-Food - Instalação e atualização" (RhemAliceFood.Setup.exe, elevado).
// Página 1 (Verificação): estado da máquina e versão publicada, com a ação certa no botão principal
// (Instalar, Atualizar para X, Reparar). Página 2 (Opções): pastas, portas, nomes na rede e
// certificado próprio, lidos da configuração atual. Página 3 (Execução): passos e log em tempo real.
// Página 4 (Concluído): endereço dos tablets. O trabalho roda numa thread; a tela só exibe.
// Regras e passos ficam em RhemAliceFood.Setup.Engine.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.WinXPanels, RhemAliceFood.UI.Theme, RhemAliceFood.UI.Controls,
  RhemAliceFood.UI.DataGrid, RhemAliceFood.Setup.Engine;

type
  TSetupForm = class(TForm)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    Pages: TCardPanel;
    CardCheck: TCard;
    GridChecks: TRhemDataGrid;
    LabelSummary: TLabel;
    CardOptions: TCard;
    FieldInstallDir: TRhemFormField;
    EditInstallDir: TEdit;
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
    CardProgress: TCard;
    LabelStep: TLabel;
    ProgressBar: TProgressBar;
    MemoLog: TMemo;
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
    procedure GridChecksGetCellTone(Sender: TObject; ARow: TJSONObject; AColumn: TRhemGridColumn;
      var ATone: TRhemTone);
  private
    FState: TSetupState;
    FSource: string;
    FBusy: Boolean;
    FDone: Boolean;
    procedure Refresh;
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
  end;

var
  SetupForm: TSetupForm;

implementation

{$R *.dfm}

uses
  System.DateUtils, System.StrUtils, System.UITypes, System.IOUtils, Vcl.Dialogs,
  RhemAliceFood.Setup.Release, RhemAliceFood.Setup.Completion,
  RhemAliceFood.Infrastructure.Windows.Deployment;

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

class function TSetupForm.ActionCaption(const AState: TSetupState): string;
begin
  case TSetupEngine.ActionFor(AState) of
    saInstall: Result := 'Instalar ' + AState.Manifest.Version;
    saUpdate: Result := 'Atualizar para ' + AState.Manifest.Version;
    saRepair: Result := 'Reparar';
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
  if not AState.Installed then
    Add('installed', 'Instalação', 'Não instalado', ToneNeutral, 'Nenhum RhemAlice-Food neste computador.')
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
      Add('health', 'Servidor respondendo', 'Não', ToneDanger, AState.HealthUrl + ' — use Reparar.');
    if AState.WebPublished then
      Add('web', 'Aplicativo dos tablets', 'Publicado', ToneOk, AState.Options.InstallDir + '\web')
    else
      Add('web', 'Aplicativo dos tablets', 'Ausente', ToneDanger, 'Use Reparar.');
  end;

  if AState.Certificate.Found then
  begin
    Days := Trunc(AState.Certificate.NotAfter - TTimeZone.Local.ToUniversalTime(Now));
    if Days < 0 then
      Add('certificate', 'Certificado HTTPS', 'Vencido', ToneDanger, 'Use Reparar para gerar outro.')
    else if Days <= 30 then
      Add('certificate', 'Certificado HTTPS', Format('Vence em %d dias', [Days]), ToneWarning, 'Use Reparar para renovar.')
    else
      Add('certificate', 'Certificado HTTPS', 'Válido', ToneOk, AState.Certificate.Subject + ' · ' +
        FormatDateTime('dd/mm/yyyy', AState.Certificate.NotAfter));
  end
  else if AState.Installed then
    Add('certificate', 'Certificado HTTPS', 'Ausente', ToneDanger, 'Use Reparar.')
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
begin
  Pages.ActiveCard := CardCheck;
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
  else
    case TSetupEngine.ActionFor(FState) of
      saInstall: LabelSummary.Caption := 'Pronto para instalar a versão ' + FState.Manifest.Version +
        ': serviço do Windows, HTTPS com certificado próprio, firewall e aplicativo dos tablets.';
      saUpdate: LabelSummary.Caption := 'Há uma versão nova (' + FState.Manifest.Version + '). A atualização faz ' +
        'backup do banco e dos programas e volta sozinha para a versão atual se algo falhar.';
      saRepair: LabelSummary.Caption := 'Você está na versão mais nova. "Reparar" reinstala os programas e refaz ' +
        'certificado, firewall e serviço, sem mexer no banco.';
    end;
  ButtonMain.Caption := ActionCaption(FState);
  LabelMessage.Caption := '';
  UpdateButtons;
end;

procedure TSetupForm.UpdateButtons;
var
  OnCheck, OnOptions: Boolean;
begin
  OnCheck := Pages.ActiveCard = CardCheck;
  OnOptions := Pages.ActiveCard = CardOptions;
  ButtonMain.Visible := OnCheck or OnOptions;
  ButtonMain.Enabled := not FBusy and FState.ManifestLoaded;
  ButtonOptions.Visible := OnCheck or OnOptions;
  ButtonOptions.Enabled := not FBusy;
  if OnOptions then ButtonOptions.Caption := 'Voltar' else ButtonOptions.Caption := 'Opções';
  ButtonRemove.Visible := (OnCheck or OnOptions) and FState.Installed;
  ButtonRemove.Enabled := not FBusy;
  ButtonRefresh.Visible := OnCheck;
  ButtonRefresh.Enabled := not FBusy;
  ButtonClose.Enabled := not FBusy;
end;

procedure TSetupForm.WriteOptions(const AOptions: TSetupOptions);
begin
  EditInstallDir.Text := AOptions.InstallDir;
  EditDataDir.Text := AOptions.DataDir;
  EditPort.Text := IntToStr(AOptions.Port);
  EditHttpsPort.Text := IntToStr(AOptions.HttpsPort);
  EditHostNames.Text := AOptions.HostNames;
  EditPublicHost.Text := AOptions.PublicHost;
  EditCertificate.Text := AOptions.CertificateThumbprint;
  EditSource.Text := AOptions.Source;
end;

function TSetupForm.ReadOptions(out AOptions: TSetupOptions): Boolean;
var
  Port, HttpsPort: Integer;
begin
  AOptions := FState.Options;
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
  AOptions.InstallDir := ExcludeTrailingPathDelimiter(Trim(EditInstallDir.Text));
  AOptions.DataDir := ExcludeTrailingPathDelimiter(Trim(EditDataDir.Text));
  AOptions.Port := Port;
  AOptions.HttpsPort := HttpsPort;
  AOptions.HostNames := Trim(EditHostNames.Text);
  AOptions.PublicHost := Trim(EditPublicHost.Text);
  AOptions.CertificateThumbprint := Trim(EditCertificate.Text).Replace(' ', '');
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
          ButtonRefresh.Visible := True;
          ButtonRefresh.Enabled := True;
          ButtonClose.Enabled := True;
        end);
    end).Start;
end;

procedure TSetupForm.FinishInstallation(const AOptions: TSetupOptions);
var
  Urls: TArray<string>;
  Url, Desktop: string;
  Warning: Boolean;

  procedure Open(const ATarget, ADirectory, ADescription: string);
  begin
    try
      TSetupCompletion.OpenInUserSession(ATarget, ADirectory);
      AddLog(ADescription + ': abertura solicitada ao Windows.');
    except
      on E: Exception do
      begin
        Warning := True;
        AddLog('AVISO: não foi possível abrir ' + ADescription + ': ' + E.Message);
        AddLog('Abra manualmente: ' + ATarget);
      end;
    end;
  end;

begin
  Warning := False;
  LabelStep.Caption := 'Instalação concluída';
  Urls := TSetupCompletion.TabletUrls(AOptions.PublicHost, AOptions.HttpsPort,
    TWindowsDeploymentProbe.Addresses, TWindowsDeploymentProbe.HostName);
  AddLog('');
  AddLog('No tablet conectado à mesma rede Wi-Fi, abra um destes endereços:');
  for Url in Urls do AddLog(Url);
  AddLog('Gere o código no Desktop: Salão e mesas > Terminais > Gerar código.');
  AddLog('Rede e tablets mostra o QR Code do endereço e orienta a instalação do certificado HTTPS no tablet.');
  Desktop := TPath.Combine(AOptions.InstallDir, 'RhemAliceFood.Desktop.exe');
  Open(Desktop, AOptions.InstallDir, 'Desktop');
  if Length(Urls) > 0 then
  begin
    Open(Urls[0], '', 'página de pareamento');
    LabelMessage.Caption := 'Concluído. No navegador do tablet: ' + Urls[0];
  end
  else
  begin
    Warning := True;
    AddLog('AVISO: endereço de rede indisponível. Consulte Rede e tablets no Desktop.');
  end;
  if Warning then
    LabelMessage.Caption := 'Instalação concluída. Confira no log as orientações para abrir os aplicativos.';
end;

procedure TSetupForm.ButtonMainClick(Sender: TObject);
var
  Options: TSetupOptions;
  State: TSetupState;
begin
  if FBusy or not ReadOptions(Options) then
    Exit;
  State := FState;
  RunWork(ActionCaption(FState),
    procedure(AEngine: TSetupEngine)
    begin
      AEngine.Install(State, Options);
    end,
    procedure
    begin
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
  if FBusy or not ReadOptions(Options) then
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

procedure TSetupForm.ButtonCloseClick(Sender: TObject);
begin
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
