unit RhemAliceFood.Desktop.Shell.Login;

// Tela de acesso exibida antes do formulário principal (layout no .dfm).
// Autentica pela API local em segundo plano; o token devolvido fica somente em
// memória e é entregue ao formulário principal. A senha é apagada da tela ao enviar.

interface

uses
  System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.BaseImageCollection,
  Vcl.ImageCollection, Vcl.VirtualImage, RhemAliceFood.Desktop.Core.Http, RhemAliceFood.Desktop.Core.SessionClient,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Shell.Controllers;

type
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
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormResize(Sender: TObject);
    procedure ButtonSignInClick(Sender: TObject);
    procedure LabelStationClick(Sender: TObject);
    procedure LabelForgotClick(Sender: TObject);
  private
    FIdentity: IIdentityClient;
    FHealth: IHealthClient;
    FClient: TApiClient;
    FController: TLoginController;
    FToken: string;
    procedure Bind;
    procedure ShowServer(const AOnline: Boolean);
    procedure ApplyPalette;
  public
    // Mostra a tela; devolve True e o token quando o login é aceito pela API.
    class function Execute(const AIdentity: IIdentityClient; const AHealth: IHealthClient;
      out AToken: string; const AMessage: string = ''; AClient: TApiClient = nil): Boolean;
    property Token: string read FToken;
  end;

// Versão instalada (version.txt ao lado do executável, gravado pelo build e pela publicação).
function AppVersion: string;

implementation

{$R *.dfm}

uses
  Winapi.Windows, System.SysUtils, System.IOUtils, Vcl.Graphics, RhemAliceFood.Desktop.Core.Palette, RhemAliceFood.Desktop.Core.Icons,
  RhemAliceFood.Desktop.Printing.StationForm, RhemAliceFood.Desktop.Identity.PasswordRecoveryForm,
  RhemAliceFood.Desktop.Core.Tasks;

class function TLoginForm.Execute(const AIdentity: IIdentityClient; const AHealth: IHealthClient;
  out AToken: string; const AMessage: string; AClient: TApiClient): Boolean;
var Form: TLoginForm;
begin
  Form := TLoginForm.Create(nil);
  try
    Form.FIdentity := AIdentity; Form.FHealth := AHealth; Form.FClient := AClient;
    Form.LabelMessage.Caption := AMessage;
    Form.Bind;
    Result := Form.ShowModal = mrOk;
    AToken := Form.FToken;
  finally
    Form.Free;
  end;
end;

function AppVersion: string;
var FileName: string;
begin
  FileName := ExtractFilePath(ParamStr(0)) + 'version.txt';
  if FileExists(FileName) then
    Result := Trim(TFile.ReadAllText(FileName))
  else
    Result := 'de desenvolvimento';
end;

procedure TLoginForm.FormCreate(Sender: TObject);
begin
  LabelVersion.Caption := 'RhemAlice-Food · Versão ' + AppVersion;
end;

procedure TLoginForm.FormDestroy(Sender: TObject);
begin
  // O controller espera a chamada em andamento antes de os controles sumirem.
  FreeAndNil(FController);
end;

procedure TLoginForm.Bind;
begin
  FController := TLoginController.Create(NewTaskRunner, FIdentity, FHealth);
  FController.OnMessage := procedure(AText: string) begin LabelMessage.Caption := AText; end;
  FController.OnBusy := procedure(ABusy: Boolean) begin ButtonSignIn.Enabled := not ABusy; end;
  FController.OnServer := procedure(AOnline: Boolean) begin ShowServer(AOnline); end;
  FController.OnSignedIn := procedure(AToken: string) begin FToken := AToken; ModalResult := mrOk; end;
  FController.OnRejected := procedure begin if EditPassword.CanFocus then EditPassword.SetFocus; end;
end;

procedure TLoginForm.ShowServer(const AOnline: Boolean);
begin
  if AOnline then
  begin
    LabelServerStatus.Caption := 'Servidor local conectado';
    VirtualImageStatus.ImageName := 'check';
  end
  else
  begin
    LabelServerStatus.Caption := 'Servidor local indisponível. Inicie o RhemAliceFood.Server.';
    VirtualImageStatus.ImageName := 'alert';
  end;
end;

procedure TLoginForm.FormShow(Sender: TObject);
begin
  ApplyPalette;
  FormResize(nil);
  if FController <> nil then FController.CheckServer;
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
var
  Password: string;
begin
  if (FController = nil) or FController.Busy then Exit;
  Password := EditPassword.Text;
  if (Trim(EditLogin.Text) <> '') and (Password <> '') then
    EditPassword.Clear; // a senha sai da tela ao enviar
  FController.SignIn(EditLogin.Text, Password);
end;

end.
