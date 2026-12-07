unit RhemAliceFood.Desktop.Identity.FirstRunForm;

// Primeira execução do Desktop, como no Consumer: o sistema se prepara sozinho.
//  1. Servidor local: se a API não responde e o endereço é desta máquina, inicia o serviço do
//     Windows (se instalado e o usuário puder) ou o RhemAliceFood.Server.exe ao lado do Desktop em
//     segundo plano (--background). O servidor cria e migra o banco ao iniciar.
//  2. Sem nenhum usuário: janela "Criar administrador" (POST /v1/setup/administrator, aceito só
//     na máquina do servidor). Depois segue para a tela de acesso normal.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  RhemAliceFood.Desktop.Core.Http, RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Identity.Controllers,
  RhemAliceFood.UI.Controls;

type
  TFirstAdminForm = class(TForm)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    FieldLogin: TRhemFormField;
    EditLogin: TEdit;
    FieldName: TRhemFormField;
    EditName: TEdit;
    FieldPassword: TRhemFormField;
    EditPassword: TEdit;
    FieldRepeat: TRhemFormField;
    EditRepeat: TEdit;
    FooterCard: TRhemCard;
    LabelMessage: TLabel;
    ButtonCancel: TRhemButton;
    ButtonCreate: TRhemButton;
    procedure FormShow(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ButtonCreateClick(Sender: TObject);
  private
    FClient: TApiClient;
    FController: TFirstAdminController;
    FLogin: string;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  end;

  TFirstRun = class
  public
    // Garante a API respondendo (inicia o servidor local se preciso). '' = ok; senão o motivo.
    class function EnsureServer(const AHealth: IHealthClient): string; static;
    // Sem usuário cadastrado: pede o administrador. Devolve o login criado ('' se não precisou
    // ou se o usuário cancelou).
    class function EnsureAdministrator(const AClient: TApiClient): string; static;
  end;

implementation

{$R *.dfm}

uses
  RhemAliceFood.Desktop.Core.Fields, RhemAliceFood.Desktop.Core.Tasks, RhemAliceFood.Desktop.Identity.Gateway,
  RhemAliceFood.Desktop.Identity.ServerProcess;

const
  StartTimeoutMs = 30000;

function IsLocalApi: Boolean;
begin
  Result := ApiIsLocal(TApiHealthClient.PortFromEnvironment);
end;

function Responds(const AHealth: IHealthClient): Boolean;
begin
  try
    AHealth.Check;
    Result := True;
  except
    Result := False;
  end;
end;

class function TFirstRun.EnsureServer(const AHealth: IHealthClient): string;
var
  Started: Cardinal;
  Message: string;
begin
  Result := '';
  if Responds(AHealth) or not IsLocalApi then
    Exit;
  Screen.Cursor := crHourGlass;
  try
    if not StartServerService(Message) then
      StartBackgroundServer(Message);
    if Message <> '' then
      Exit(Message);
    // O servidor cria/migra o banco ao iniciar: aguarda a API responder.
    Started := GetTickCount;
    while GetTickCount - Started < StartTimeoutMs do
    begin
      Sleep(250);
      Application.ProcessMessages;
      if Responds(AHealth) then
        Exit('');
    end;
    Result := 'O servidor local não respondeu em 30 segundos. Veja o log em %LOCALAPPDATA%\RhemAliceFood\logs.';
  finally
    Screen.Cursor := crDefault;
  end;
end;

class function TFirstRun.EnsureAdministrator(const AClient: TApiClient): string;
var
  Form: TFirstAdminForm;
begin
  Result := '';
  if (AClient = nil) or not IsLocalApi or not AdministratorRequired(NewIdentityGateway(AClient)) then
    Exit;
  Form := TFirstAdminForm.Create(nil);
  try
    Form.FClient := AClient;
    if Form.ShowModal = mrOk then
      Result := Form.FLogin;
  finally
    Form.Free;
  end;
end;

{ TFirstAdminForm }

constructor TFirstAdminForm.Create(AOwner: TComponent);
begin
  inherited;
  FController := TFirstAdminController.Create(NewTaskRunner,
    function: IIdentityGateway
    begin
      Result := NewIdentityGateway(FClient);
    end);
  FController.OnStatus := procedure(AText: string) begin LabelMessage.Caption := AText; end;
  FController.OnBusy := procedure(ABusy: Boolean) begin ButtonCreate.Enabled := not ABusy; end;
  FController.OnCreated := procedure(ALogin: string) begin FLogin := ALogin; ModalResult := mrOk; end;
end;

destructor TFirstAdminForm.Destroy;
begin
  FreeAndNil(FController);
  inherited;
end;

procedure TFirstAdminForm.FormShow(Sender: TObject);
begin
  EditLogin.SetFocus;
end;

procedure TFirstAdminForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    ModalResult := mrCancel;
  end
  else if Key = VK_RETURN then
  begin
    Key := 0;
    ButtonCreateClick(nil);
  end;
end;

procedure TFirstAdminForm.ButtonCreateClick(Sender: TObject);
begin
  FieldLogin.ErrorText := '';
  FieldName.ErrorText := '';
  FieldPassword.ErrorText := '';
  FieldRepeat.ErrorText := '';
  try
    FController.CreateAdministrator(EditLogin.Text, EditName.Text, EditPassword.Text, EditRepeat.Text);
  except
    on E: EFieldError do
    begin
      FieldLogin.ErrorText := E.HintFor('login');
      FieldName.ErrorText := E.HintFor('name');
      FieldPassword.ErrorText := E.HintFor('password');
      FieldRepeat.ErrorText := E.HintFor('repeat');
    end;
  end;
end;

end.
