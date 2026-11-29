unit FoodSystem.Desktop.Access;

// Tela de acesso administrativo: login, consulta da sessão e logout pela API local.
// Layout e eventos estão no .dfm. O token fica somente em memória (FToken);
// nunca grave token ou senha em disco.

interface

uses
  System.SysUtils, System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls,
  FoodSystem.Desktop.SessionClient;

type
  TAccessAction = (aaSignIn, aaCurrent, aaSignOut);

  // Executa a chamada HTTP fora da thread principal. Não toca em controles VCL.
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

  TAccessFrame = class(TFrame)
    PanelHeader: TPanel;
    LabelTitle: TLabel;
    LabelDescription: TLabel;
    PanelContent: TPanel;
    GroupBoxIdentification: TGroupBox;
    LabelLogin: TLabel;
    EditLogin: TEdit;
    LabelPassword: TLabel;
    EditPassword: TEdit;
    ButtonSignIn: TButton;
    ButtonCurrent: TButton;
    ButtonSignOut: TButton;
    LabelIdentity: TLabel;
    LabelMessage: TLabel;
    TimerPoll: TTimer;
    procedure ButtonSignInClick(Sender: TObject);
    procedure ButtonCurrentClick(Sender: TObject);
    procedure ButtonSignOutClick(Sender: TObject);
    procedure EditPasswordKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure TimerPollTimer(Sender: TObject);
  private
    FClient: IIdentityClient;
    FWorker: TAccessThread;
    FToken: string;
    FOnSignedIn: TProc<string>;
    FOnSignedOut: TProc;
    procedure Perform(const AAction: TAccessAction);
    procedure UpdateControls;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure SetClient(const AClient: IIdentityClient);
    property SessionToken: string read FToken;
    // Avisos para o formulário principal (carregar contextos / limpar telas).
    property OnSignedIn: TProc<string> read FOnSignedIn write FOnSignedIn;
    property OnSignedOut: TProc read FOnSignedOut write FOnSignedOut;
  end;

implementation

{$R *.dfm}

uses
  Winapi.Windows;

const
  NoSessionText = 'Nenhuma sessão local.';

constructor TAccessThread.Create(const AClient: IIdentityClient; const AAction: TAccessAction;
  const ALogin, APassword, AToken: string);
begin
  inherited Create(True);
  FreeOnTerminate := False;
  FClient := AClient;
  Action := AAction;
  FLogin := ALogin;
  FPassword := APassword;
  FToken := AToken;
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
      on E: EAdminApiError do
      begin
        Error := E.Message;
        StatusCode := E.StatusCode;
      end;
      on E: Exception do
        Error := E.Message;
    end;
  finally
    FPassword := '';
    FToken := '';
  end;
end;

constructor TAccessFrame.Create(AOwner: TComponent);
begin
  inherited;
  UpdateControls;
end;

destructor TAccessFrame.Destroy;
begin
  TimerPoll.Enabled := False;
  if FWorker <> nil then
  begin
    FWorker.WaitFor;
    FreeAndNil(FWorker);
  end;
  FToken := '';
  inherited;
end;

procedure TAccessFrame.SetClient(const AClient: IIdentityClient);
begin
  FClient := AClient;
  UpdateControls;
end;

procedure TAccessFrame.UpdateControls;
var
  Ready: Boolean;
begin
  Ready := (FClient <> nil) and (FWorker = nil);
  ButtonSignIn.Enabled := Ready and (FToken = '');
  ButtonCurrent.Enabled := Ready and (FToken <> '');
  ButtonSignOut.Enabled := ButtonCurrent.Enabled;
  EditLogin.Enabled := Ready and (FToken = '');
  EditPassword.Enabled := EditLogin.Enabled;
end;

procedure TAccessFrame.ButtonSignInClick(Sender: TObject);
begin
  Perform(aaSignIn);
end;

procedure TAccessFrame.ButtonCurrentClick(Sender: TObject);
begin
  Perform(aaCurrent);
end;

procedure TAccessFrame.ButtonSignOutClick(Sender: TObject);
begin
  Perform(aaSignOut);
end;

procedure TAccessFrame.EditPasswordKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if (Key = VK_RETURN) and ButtonSignIn.Enabled then
  begin
    Perform(aaSignIn);
    Key := 0;
  end;
end;

procedure TAccessFrame.Perform(const AAction: TAccessAction);
begin
  if (FWorker <> nil) or (FClient = nil) then Exit;
  if (AAction = aaSignIn) and ((Trim(EditLogin.Text) = '') or (EditPassword.Text = '')) then
  begin
    LabelMessage.Caption := 'Informe usuário e senha para entrar.';
    Exit;
  end;
  FWorker := TAccessThread.Create(FClient, AAction, EditLogin.Text, EditPassword.Text, FToken);
  EditPassword.Clear;
  if AAction = aaSignOut then
  begin
    FToken := '';
    LabelIdentity.Caption := NoSessionText;
    if Assigned(FOnSignedOut) then FOnSignedOut();
  end;
  LabelMessage.Caption := 'Aguardando resposta da API local...';
  FWorker.Start;
  TimerPoll.Enabled := True;
  UpdateControls;
end;

procedure TAccessFrame.TimerPollTimer(Sender: TObject);
begin
  if (FWorker = nil) or not FWorker.Finished then Exit;
  TimerPoll.Enabled := False;
  FWorker.WaitFor;
  if FWorker.Error <> '' then
  begin
    if (FWorker.StatusCode = 401) and (FToken <> '') then
    begin
      FToken := '';
      LabelIdentity.Caption := NoSessionText;
      if Assigned(FOnSignedOut) then FOnSignedOut();
    end;
    LabelMessage.Caption := FWorker.Error;
    if FWorker.Action = aaSignOut then
      LabelMessage.Caption := 'Token local descartado; a API não confirmou a revogação. ' + FWorker.Error;
  end
  else
    case FWorker.Action of
      aaSignIn:
        begin
          FToken := FWorker.Session.Token;
          LabelIdentity.Caption := 'Sessão autenticada. Token somente em memória.';
          if Assigned(FOnSignedIn) then FOnSignedIn(FToken);
          LabelMessage.Caption := 'Limite absoluto UTC: ' + FWorker.Session.ExpiresAt +
            '. Use Verificar sessão para consultar sua identidade.';
        end;
      aaCurrent:
        begin
          LabelIdentity.Caption := FWorker.Identity.DisplayName + ' (' + FWorker.Identity.Login + ')';
          LabelMessage.Caption := 'Sessão validada pela API. Esta consulta não concede acesso a outros usuários ou empresas.';
        end;
      aaSignOut:
        LabelMessage.Caption := 'Sessão revogada pela API. Nenhum token salvo neste terminal.';
    end;
  FreeAndNil(FWorker);
  UpdateControls;
end;

end.
