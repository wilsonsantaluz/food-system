unit FoodSystem.Desktop.Access;

interface

uses
  System.Classes, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Controls,
  FoodSystem.Desktop.Pages, FoodSystem.Desktop.Components, FoodSystem.Desktop.SessionClient;

type
  TAccessAction = (aaSignIn, aaCurrent, aaSignOut);

  TAccessThread = class(TThread)
  private
    FClient: IIdentityClient;
    FLogin, FPassword, FToken: string;
  protected
    procedure Execute; override;
  public
    Action: TAccessAction;
    Session: TClientSession;
    Identity: TClientIdentity;
    Error: string;
    StatusCode: Integer;
    constructor Create(const AClient: IIdentityClient; const AAction: TAccessAction;
      const ALogin, APassword, AToken: string);
  end;

  TAccessFrame = class(TPageFrame)
  private
    FClient: IIdentityClient;
    FLogin, FPassword: TEdit;
    FSignIn, FCurrent, FSignOut: TButton;
    FMessage, FIdentityLabel: TLabel;
    FLoginLabel, FPasswordLabel: TLabel;
    FSurface: TSurfacePanel;
    FGroup: TGroupBox;
    FWorker: TAccessThread;
    FPoll: TTimer;
    FToken: string;
    procedure Perform(Sender: TObject);
    procedure Poll(Sender: TObject);
    procedure UpdateControls;
    procedure LayoutContent(Sender: TObject);
    procedure PasswordKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure SetClient(const AClient: IIdentityClient);
    property SessionToken: string read FToken;
  end;

implementation

uses
  System.SysUtils, System.Math, Winapi.Windows;

constructor TAccessThread.Create(const AClient: IIdentityClient; const AAction: TAccessAction;
  const ALogin, APassword, AToken: string);
begin
  inherited Create(True); FreeOnTerminate := False;
  FClient := AClient; Action := AAction;
  FLogin := ALogin; FPassword := APassword; FToken := AToken;
end;

procedure TAccessThread.Execute;
begin
  try
    try
      case Action of
        aaSignIn: Session := FClient.SignIn(FLogin, FPassword);
        aaCurrent: Identity := FClient.Current(FToken);
        aaSignOut: FClient.SignOut(FToken);
      end;
    except
      on E: EAdminApiError do begin Error := E.Message; StatusCode := E.StatusCode; end;
      on E: Exception do Error := E.Message;
    end;
  finally FPassword := ''; FToken := ''; end;
end;

constructor TAccessFrame.Create(AOwner: TComponent);
var Surface: TSurfacePanel; Group: TGroupBox; LabelControl: TLabel;
begin
  inherited;
  SetHeading('Acesso administrativo', 'Esta página usa a API real local. O dashboard permanece demonstrativo. Sem credenciais padrão.');
  Surface := TSurfacePanel.Create(Self); Surface.Parent := Body;
  FSurface := Surface;
  Surface.Align := alTop; Surface.Height := 460;
  Surface.AlignWithMargins := True; Surface.Margins.SetBounds(24, 16, 24, 16);
  Group := TGroupBox.Create(Self); Group.Parent := Surface;
  FGroup := Group;
  Group.SetBounds(24, 16, 640, 224); Group.Caption := 'Identificação';
  LabelControl := AddLabel(Self, Group, 'Usuário', 20, 32, 10);
  FLoginLabel := LabelControl;
  FLogin := TEdit.Create(Self); FLogin.Parent := Group;
  FLogin.Name := 'AccessLogin'; FLogin.Text := ''; FLogin.TextHint := 'Login configurado pelo responsável local';
  FLogin.SetBounds(20, 58, 580, 32); FLogin.MaxLength := 80;
  LabelControl.FocusControl := FLogin;
  LabelControl := AddLabel(Self, Group, 'Senha', 20, 106, 10);
  FPasswordLabel := LabelControl;
  FPassword := TEdit.Create(Self); FPassword.Parent := Group;
  FPassword.Name := 'AccessPassword'; FPassword.Text := ''; FPassword.PasswordChar := '*';
  FPassword.SetBounds(20, 132, 580, 32); FPassword.MaxLength := 1024;
  LabelControl.FocusControl := FPassword;
  FPassword.OnKeyDown := PasswordKeyDown;
  FSignIn := TButton.Create(Self); FSignIn.Parent := Surface;
  FSignIn.Caption := 'Entrar'; FSignIn.Name := 'SignIn'; FSignIn.SetBounds(24, 260, 130, 44);
  FSignIn.Tag := Ord(aaSignIn); FSignIn.OnClick := Perform;
  FCurrent := TButton.Create(Self); FCurrent.Parent := Surface;
  FCurrent.Caption := 'Verificar sessão'; FCurrent.Name := 'CurrentSession'; FCurrent.SetBounds(170, 260, 190, 44);
  FCurrent.Tag := Ord(aaCurrent); FCurrent.OnClick := Perform;
  FSignOut := TButton.Create(Self); FSignOut.Parent := Surface;
  FSignOut.Caption := 'Sair'; FSignOut.Name := 'SignOut'; FSignOut.SetBounds(376, 260, 130, 44);
  FSignOut.Tag := Ord(aaSignOut); FSignOut.OnClick := Perform;
  FIdentityLabel := AddLabel(Self, Surface, 'Nenhuma sessão local.', 24, 324, 11);
  FMessage := AddLabel(Self, Surface, 'Configure o primeiro administrador pela ferramenta local de console.', 24, 360, 10);
  FMessage.AutoSize := False; FMessage.WordWrap := True;
  FMessage.SetBounds(24, 360, 660, 84);
  FPoll := TTimer.Create(Self); FPoll.Enabled := False; FPoll.Interval := 100; FPoll.OnTimer := Poll;
  Body.OnResize := LayoutContent; OnResize := LayoutContent;
  UpdateControls;
end;

procedure TAccessFrame.LayoutContent(Sender: TObject);
var W, IdentityY, MessageY: Integer;
  function S(const AValue: Integer): Integer;
  begin Result := MulDiv(AValue, CurrentPPI, 96); end;
begin
  if (Parent = nil) or (FSurface = nil) or (FMessage = nil) then Exit;
  W := Max(S(360), Body.ClientWidth - S(48));
  FSurface.Margins.SetBounds(S(24), S(16), S(24), S(16));
  FGroup.SetBounds(S(24), S(16), W - S(48), S(224));
  FLoginLabel.SetBounds(S(20), S(32), 100, 24);
  FPasswordLabel.SetBounds(S(20), S(106), 100, 24);
  FLogin.SetBounds(S(20), S(58), FGroup.Width - S(40), S(32));
  FPassword.SetBounds(S(20), S(132), FGroup.Width - S(40), S(32));
  FSignIn.SetBounds(S(24), S(260), S(130), S(44));
  FCurrent.SetBounds(S(170), S(260), S(190), S(44));
  if W < S(560) then
  begin
    FSignOut.SetBounds(S(24), S(320), S(130), S(44));
    IdentityY := S(384); MessageY := S(420); FSurface.Height := S(520);
  end
  else
  begin
    FSignOut.SetBounds(S(376), S(260), S(130), S(44));
    IdentityY := S(324); MessageY := S(360); FSurface.Height := S(460);
  end;
  FIdentityLabel.Left := S(24); FIdentityLabel.Top := IdentityY;
  FMessage.SetBounds(S(24), MessageY, W - S(48), S(84));
end;

destructor TAccessFrame.Destroy;
begin
  if FPoll <> nil then FPoll.Enabled := False;
  if FWorker <> nil then begin FWorker.WaitFor; FWorker.Free; end;
  FToken := '';
  inherited;
end;

procedure TAccessFrame.SetClient(const AClient: IIdentityClient);
begin FClient := AClient; UpdateControls; end;

procedure TAccessFrame.UpdateControls;
var Ready: Boolean;
begin
  Ready := (FClient <> nil) and (FWorker = nil);
  FSignIn.Enabled := Ready and (FToken = '');
  FCurrent.Enabled := Ready and (FToken <> ''); FSignOut.Enabled := FCurrent.Enabled;
  FLogin.Enabled := Ready and (FToken = ''); FPassword.Enabled := FLogin.Enabled;
end;

procedure TAccessFrame.PasswordKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_RETURN) and FSignIn.Enabled then begin Perform(FSignIn); Key := 0; end;
end;

procedure TAccessFrame.Perform(Sender: TObject);
var Action: TAccessAction;
begin
  if (FWorker <> nil) or (FClient = nil) then Exit;
  Action := TAccessAction(TControl(Sender).Tag);
  if (Action = aaSignIn) and ((Trim(FLogin.Text) = '') or (FPassword.Text = '')) then
  begin FMessage.Caption := 'Informe usuário e senha para entrar.'; Exit; end;
  FWorker := TAccessThread.Create(FClient, Action, FLogin.Text, FPassword.Text, FToken);
  FPassword.Clear;
  if Action = aaSignOut then begin FToken := ''; FIdentityLabel.Caption := 'Nenhuma sessão local.'; end;
  FMessage.Caption := 'Aguardando resposta da API local...';
  FWorker.Start; FPoll.Enabled := True; UpdateControls;
end;

procedure TAccessFrame.Poll(Sender: TObject);
begin
  if (FWorker = nil) or not FWorker.Finished then Exit;
  FPoll.Enabled := False; FWorker.WaitFor;
  if FWorker.Error <> '' then
  begin
    if FWorker.StatusCode = 401 then begin FToken := ''; FIdentityLabel.Caption := 'Nenhuma sessão local.'; end;
    FMessage.Caption := FWorker.Error;
    if FWorker.Action = aaSignOut then
      FMessage.Caption := 'Token local descartado; a API não confirmou a revogação. ' + FWorker.Error;
  end
  else
    case FWorker.Action of
      aaSignIn:
        begin
          FToken := FWorker.Session.Token;
          FIdentityLabel.Caption := 'Sessão autenticada. Token somente em memória.';
          FMessage.Caption := 'Limite absoluto UTC: ' + FWorker.Session.ExpiresAt + '. Use Verificar sessão para consultar sua identidade.';
        end;
      aaCurrent:
        begin
          FIdentityLabel.Caption := FWorker.Identity.DisplayName + ' (' + FWorker.Identity.Login + ')';
          FMessage.Caption := 'Sessão validada pela API. Esta consulta não concede acesso a outros usuários ou empresas.';
        end;
      aaSignOut: FMessage.Caption := 'Sessão revogada pela API. Nenhum token salvo neste terminal.';
    end;
  FreeAndNil(FWorker); UpdateControls;
end;

end.
