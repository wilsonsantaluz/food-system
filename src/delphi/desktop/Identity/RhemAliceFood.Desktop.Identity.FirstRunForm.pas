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
  RhemAliceFood.Desktop.Core.Http, RhemAliceFood.Desktop.Core.Api, RhemAliceFood.UI.Controls;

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
    FRunner: TApiRunner;
    FLogin: string;
  public
    constructor Create(AOwner: TComponent); override;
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
  Winapi.WinSvc, System.StrUtils;

const
  ServiceName = 'RhemAliceFoodServer';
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

// Serviço instalado: tenta iniciar. True se o serviço existe (mesmo sem permissão de iniciar).
function StartService(out AMessage: string): Boolean;
var
  Manager, Service: SC_HANDLE;
  Arguments: PChar;
begin
  AMessage := '';
  Result := False;
  Manager := OpenSCManager(nil, nil, SC_MANAGER_CONNECT);
  if Manager = 0 then
    Exit;
  try
    Service := OpenService(Manager, ServiceName, SERVICE_START or SERVICE_QUERY_STATUS);
    if Service = 0 then
    begin
      // Existe mas sem permissão para iniciar: avisa em vez de abrir outro servidor.
      Service := OpenService(Manager, ServiceName, SERVICE_QUERY_STATUS);
      Result := Service <> 0;
      if Result then
      begin
        CloseServiceHandle(Service);
        AMessage := 'O serviço do servidor está parado. Peça ao responsável para iniciá-lo ' +
          '(sc start ' + ServiceName + ').';
      end;
      Exit;
    end;
    try
      Result := True;
      Arguments := nil;
      if not Winapi.WinSvc.StartService(Service, 0, Arguments) and (GetLastError <> ERROR_SERVICE_ALREADY_RUNNING) then
        AMessage := 'Não foi possível iniciar o serviço do servidor: ' + SysErrorMessage(GetLastError);
    finally
      CloseServiceHandle(Service);
    end;
  finally
    CloseServiceHandle(Manager);
  end;
end;

function StartBackgroundServer(out AMessage: string): Boolean;
var
  Exe, Command: string;
  Startup: TStartupInfo;
  Info: TProcessInformation;
begin
  AMessage := '';
  Exe := ExtractFilePath(ParamStr(0)) + 'RhemAliceFood.Server.exe';
  Result := FileExists(Exe);
  if not Result then
  begin
    AMessage := 'Servidor não encontrado ao lado do Desktop (' + Exe + ').';
    Exit;
  end;
  Command := '"' + Exe + '" --background';
  UniqueString(Command);
  FillChar(Startup, SizeOf(Startup), 0);
  Startup.cb := SizeOf(Startup);
  Result := CreateProcess(nil, PChar(Command), nil, nil, False, CREATE_NO_WINDOW, nil,
    PChar(ExtractFilePath(Exe)), Startup, Info);
  if Result then
  begin
    CloseHandle(Info.hThread);
    CloseHandle(Info.hProcess);
  end
  else
    AMessage := 'Não foi possível iniciar o servidor: ' + SysErrorMessage(GetLastError);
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
    if not StartService(Message) then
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
  Status: TJSONObject;
  Required: Boolean;
  Form: TFirstAdminForm;
begin
  Result := '';
  if (AClient = nil) or not IsLocalApi then
    Exit;
  try
    Status := AClient.Get('', '/v1/setup');
    try
      Required := JsonBool(Status, 'administrator_required');
    finally
      Status.Free;
    end;
  except
    Exit; // servidor antigo ou indisponível: segue para a tela de acesso, que mostra o problema
  end;
  if not Required then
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
  FRunner := TApiRunner.Create(Self);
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
var
  Body: TJSONObject;
  Text, Login: string;
  Client: TApiClient;
begin
  if FRunner.Busy then
    Exit;
  FieldLogin.ErrorText := '';
  FieldName.ErrorText := '';
  FieldPassword.ErrorText := '';
  FieldRepeat.ErrorText := '';
  if Trim(EditLogin.Text) = '' then begin FieldLogin.ErrorText := 'Informe o login.'; Exit; end;
  if Trim(EditName.Text) = '' then begin FieldName.ErrorText := 'Informe o nome.'; Exit; end;
  if Length(EditPassword.Text) < 6 then begin FieldPassword.ErrorText := 'Mínimo de 6 caracteres.'; Exit; end;
  if EditPassword.Text <> EditRepeat.Text then begin FieldRepeat.ErrorText := 'As senhas não conferem.'; Exit; end;
  Login := Trim(EditLogin.Text);
  Body := TJSONObject.Create;
  try
    Body.AddPair('login', Login);
    Body.AddPair('display_name', Trim(EditName.Text));
    Body.AddPair('password', EditPassword.Text);
    Text := Body.ToJSON;
  finally
    Body.Free;
  end;
  Client := FClient;
  LabelMessage.Caption := 'Criando o administrador...';
  ButtonCreate.Enabled := False;
  FRunner.Run(
    function: TJSONValue begin Result := Client.Post('', '/v1/setup/administrator', Text); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      ButtonCreate.Enabled := True;
      if AError <> '' then
      begin
        LabelMessage.Caption := AError;
        Exit;
      end;
      FLogin := Login;
      ModalResult := mrOk;
    end);
end;

end.
