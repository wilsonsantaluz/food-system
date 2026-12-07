unit RhemAliceFood.Desktop.Shell.Login;

// Tela de acesso exibida antes do formulário principal (layout no .dfm).
// Autentica pela API local em segundo plano; o token devolvido fica somente em
// memória e é entregue ao formulário principal. A senha é apagada da tela ao enviar.

interface

uses
  System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.BaseImageCollection,
  Vcl.ImageCollection, Vcl.VirtualImage, RhemAliceFood.Desktop.Core.Http, RhemAliceFood.Desktop.Core.SessionClient,
  RhemAliceFood.Desktop.Core.Api;

type
  TLoginTask = (ltHealth, ltSignIn);

  TLoginThread = class(TThread)
  private
    FIdentity: IIdentityClient;
    FHealth: IHealthClient;
    FLogin, FPassword: string;
  protected
    procedure Execute; override;
  public
    Task: TLoginTask;
    Session: TClientSession;
    Error: string;
    constructor Create(const ATask: TLoginTask; const AIdentity: IIdentityClient;
      const AHealth: IHealthClient; const ALogin, APassword: string);
  end;

  TLoginForm = class(TForm)
    PanelBackground: TPanel;
    PanelCenter: TPanel;
    PanelLogo: TPanel;
    VirtualImageLogo: TVirtualImage;
    LabelAppName: TLabel;
    LabelTagline: TLabel;
    PanelCardBorder: TPanel;
    PanelCard: TPanel;
    LabelCardTitle: TLabel;
    LabelCardHint: TLabel;
    LabelLogin: TLabel;
    EditLogin: TEdit;
    LabelPassword: TLabel;
    EditPassword: TEdit;
    ButtonSignIn: TButton;
    LabelMessage: TLabel;
    LabelForgot: TLabel;
    BevelSeparator: TBevel;
    VirtualImageStatus: TVirtualImage;
    LabelServerStatus: TLabel;
    LabelVersion: TLabel;
    LabelStation: TLabel;
    TimerWorker: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormResize(Sender: TObject);
    procedure ButtonSignInClick(Sender: TObject);
    procedure LabelStationClick(Sender: TObject);
    procedure LabelForgotClick(Sender: TObject);
    procedure TimerWorkerTimer(Sender: TObject);
  private
    FIdentity: IIdentityClient;
    FHealth: IHealthClient;
    FClient: TApiClient;
    FWorker: TLoginThread;
    FToken: string;
    procedure Start(const ATask: TLoginTask; const ALogin, APassword: string);
    procedure ApplyPalette;
  public
    // Mostra a tela; devolve True e o token quando o login é aceito pela API.
    class function Execute(const AIdentity: IIdentityClient; const AHealth: IHealthClient;
      out AToken: string; const AMessage: string = ''; AClient: TApiClient = nil): Boolean;
    property Token: string read FToken;
  end;

const
  AppVersion = '0.9.28';

implementation

{$R *.dfm}

uses
  Winapi.Windows, System.SysUtils, Vcl.Graphics, RhemAliceFood.Desktop.Core.Palette, RhemAliceFood.Desktop.Core.Icons,
  RhemAliceFood.Desktop.Printing.StationForm, RhemAliceFood.Desktop.Identity.PasswordRecoveryForm;

constructor TLoginThread.Create(const ATask: TLoginTask; const AIdentity: IIdentityClient;
  const AHealth: IHealthClient; const ALogin, APassword: string);
begin
  inherited Create(True);
  FreeOnTerminate := False;
  Task := ATask; FIdentity := AIdentity; FHealth := AHealth;
  FLogin := ALogin; FPassword := APassword;
end;

procedure TLoginThread.Execute;
begin
  try
    try
      if Task = ltHealth then FHealth.Check
      else Session := FIdentity.SignIn(FLogin, FPassword);
    except
      on E: Exception do Error := E.Message;
    end;
  finally
    FPassword := '';
  end;
end;

class function TLoginForm.Execute(const AIdentity: IIdentityClient; const AHealth: IHealthClient;
  out AToken: string; const AMessage: string; AClient: TApiClient): Boolean;
var Form: TLoginForm;
begin
  Form := TLoginForm.Create(nil);
  try
    Form.FIdentity := AIdentity; Form.FHealth := AHealth; Form.FClient := AClient;
    Form.LabelMessage.Caption := AMessage;
    Result := Form.ShowModal = mrOk;
    AToken := Form.FToken;
  finally
    Form.Free;
  end;
end;

procedure TLoginForm.FormCreate(Sender: TObject);
begin
  LabelVersion.Caption := 'RhemAlice-Food · Versão ' + AppVersion;
end;

procedure TLoginForm.FormDestroy(Sender: TObject);
begin
  TimerWorker.Enabled := False;
  if FWorker <> nil then
  begin
    FWorker.WaitFor;
    FreeAndNil(FWorker);
  end;
end;

procedure TLoginForm.FormShow(Sender: TObject);
begin
  ApplyPalette;
  FormResize(nil);
  if FHealth <> nil then Start(ltHealth, '', '');
  if EditLogin.CanFocus then EditLogin.SetFocus;
end;

procedure TLoginForm.FormResize(Sender: TObject);
begin
  // Mantém o bloco central centralizado em qualquer tamanho de janela.
  PanelCenter.Left := (PanelBackground.ClientWidth - PanelCenter.Width) div 2;
  PanelCenter.Top := (PanelBackground.ClientHeight - PanelCenter.Height) div 2;
end;

procedure TLoginForm.ApplyPalette;
var P: TUiPalette;
begin
  P := TUiPalette.Current;
  PaintSurface(PanelBackground, P.Background);
  PaintSurface(PanelCenter, P.Background);
  PaintCard(PanelCardBorder, PanelCard, P);
  PaintSurface(PanelLogo, P.SidebarActive);
  LabelTagline.Font.Color := P.Muted; LabelTagline.StyleElements := [];
  LabelCardHint.Font.Color := P.Muted; LabelCardHint.StyleElements := [];
  LabelVersion.Font.Color := P.Muted; LabelVersion.StyleElements := [];
  LabelMessage.Font.Color := P.Danger; LabelMessage.StyleElements := [];
end;

procedure TLoginForm.Start(const ATask: TLoginTask; const ALogin, APassword: string);
begin
  if FWorker <> nil then Exit;
  FWorker := TLoginThread.Create(ATask, FIdentity, FHealth, ALogin, APassword);
  FWorker.Start;
  TimerWorker.Enabled := True;
  ButtonSignIn.Enabled := False;
end;

procedure TLoginForm.LabelForgotClick(Sender: TObject);
begin
  if FClient <> nil then TPasswordRecoveryForm.Execute(FClient);
end;

procedure TLoginForm.LabelStationClick(Sender: TObject);
var
  Command: string;
  Startup: TStartupInfo;
  Info: TProcessInformation;
begin
  if not TStationForm.Execute then
    Exit;
  // Servidor mudou: o Desktop reinicia para conectar no novo endereço.
  Command := '"' + ParamStr(0) + '"';
  UniqueString(Command);
  FillChar(Startup, SizeOf(Startup), 0);
  Startup.cb := SizeOf(Startup);
  if CreateProcess(nil, PChar(Command), nil, nil, False, 0, nil, nil, Startup, Info) then
  begin
    CloseHandle(Info.hThread);
    CloseHandle(Info.hProcess);
  end;
  Application.Terminate;
  ModalResult := mrCancel;
end;

procedure TLoginForm.ButtonSignInClick(Sender: TObject);
var Password: string;
begin
  if (FIdentity = nil) or (FWorker <> nil) then Exit;
  if (Trim(EditLogin.Text) = '') or (EditPassword.Text = '') then
  begin
    LabelMessage.Caption := 'Informe usuário e senha.';
    Exit;
  end;
  Password := EditPassword.Text;
  EditPassword.Clear;
  LabelMessage.Caption := 'Verificando credenciais...';
  Start(ltSignIn, Trim(EditLogin.Text), Password);
  Password := '';
end;

procedure TLoginForm.TimerWorkerTimer(Sender: TObject);
var Worker: TLoginThread;
begin
  if (FWorker = nil) or not FWorker.Finished then Exit;
  TimerWorker.Enabled := False;
  Worker := FWorker; FWorker := nil;
  try
    Worker.WaitFor;
    ButtonSignIn.Enabled := True;
    if Worker.Task = ltHealth then
    begin
      if Worker.Error = '' then
      begin
        LabelServerStatus.Caption := 'Servidor local conectado';
        VirtualImageStatus.ImageName := 'check';
      end
      else
      begin
        LabelServerStatus.Caption := 'Servidor local indisponível. Inicie o RhemAliceFood.Server.';
        VirtualImageStatus.ImageName := 'alert';
      end;
    end
    else if Worker.Error <> '' then
    begin
      LabelMessage.Caption := Worker.Error;
      if EditPassword.CanFocus then EditPassword.SetFocus;
    end
    else
    begin
      FToken := Worker.Session.Token;
      ModalResult := mrOk;
    end;
  finally
    Worker.Free;
  end;
end;

end.
