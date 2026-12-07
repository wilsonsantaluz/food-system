unit RhemAliceFood.Desktop.Operations.EmailSettingsForm;

// Configuração de SMTP e teste de envio. A senha nunca é devolvida pelo servidor; deixar o
// campo vazio mantém a senha atual. O teste usa a configuração já salva.

interface

uses
  System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.UI.Controls;

type
  TEmailSettingsForm = class(TForm)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    SettingsCard: TRhemCard;
    CheckEnabled: TCheckBox;
    FieldHost: TRhemFormField;
    EditHost: TEdit;
    FieldPort: TRhemFormField;
    EditPort: TEdit;
    FieldSecurity: TRhemFormField;
    ComboSecurity: TComboBox;
    FieldUsername: TRhemFormField;
    EditUsername: TEdit;
    FieldPassword: TRhemFormField;
    EditPassword: TEdit;
    FieldFromName: TRhemFormField;
    EditFromName: TEdit;
    FieldFromEmail: TRhemFormField;
    EditFromEmail: TEdit;
    FieldNotify: TRhemFormField;
    EditNotify: TEdit;
    LabelHint: TLabel;
    FooterCard: TRhemCard;
    LabelMessage: TLabel;
    ButtonTest: TRhemButton;
    ButtonSave: TRhemButton;
    ButtonClose: TRhemButton;
    procedure FormShow(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ButtonSaveClick(Sender: TObject);
    procedure ButtonTestClick(Sender: TObject);
  private
    FSession: TDesktopSession;
    FRunner: TApiRunner;
    function Path: string;
    procedure Load;
    procedure ShowState(const AState: TJSONObject);
    procedure SetBusy(const ABusy: Boolean);
    procedure Message_(const AText: string);
  public
    constructor Create(AOwner: TComponent); override;
    class procedure Execute(ASession: TDesktopSession);
  end;

implementation

{$R *.dfm}

uses
  Winapi.Windows, RhemAliceFood.UI.Dialog;

constructor TEmailSettingsForm.Create(AOwner: TComponent);
begin
  inherited;
  FRunner := TApiRunner.Create(Self);
end;

class procedure TEmailSettingsForm.Execute(ASession: TDesktopSession);
var
  Form: TEmailSettingsForm;
begin
  Form := TEmailSettingsForm.Create(nil);
  try
    Form.FSession := ASession;
    Form.ShowModal;
  finally
    Form.Free;
  end;
end;

function TEmailSettingsForm.Path: string;
begin
  if (FSession = nil) or (FSession.Token = '') or (FSession.EstablishmentId = '') then Exit('');
  Result := '/v1/establishments/' + FSession.EstablishmentId + '/notifications/smtp';
end;

procedure TEmailSettingsForm.FormShow(Sender: TObject);
begin
  Load;
end;

procedure TEmailSettingsForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then ModalResult := mrCancel;
end;

procedure TEmailSettingsForm.Message_(const AText: string);
begin
  LabelMessage.Caption := AText;
end;

procedure TEmailSettingsForm.SetBusy(const ABusy: Boolean);
begin
  ButtonSave.Enabled := not ABusy;
  ButtonTest.Enabled := not ABusy;
  if ABusy then Screen.Cursor := crHourGlass else Screen.Cursor := crDefault;
end;

procedure TEmailSettingsForm.Load;
var
  Token, Url: string;
  Client: TApiClient;
begin
  Url := Path;
  if Url = '' then
  begin
    Message_('Entre e selecione o estabelecimento para configurar o e-mail.');
    Exit;
  end;
  Token := FSession.Token;
  Client := FSession.Client;
  SetBusy(True);
  FRunner.Run(
    function: TJSONValue begin Result := Client.Get(Token, Url); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      SetBusy(False);
      if AError <> '' then Message_('Não foi possível carregar: ' + AError)
      else if AResult is TJSONObject then ShowState(TJSONObject(AResult));
    end);
end;

procedure TEmailSettingsForm.ShowState(const AState: TJSONObject);
begin
  CheckEnabled.Checked := JsonBool(AState, 'enabled');
  EditHost.Text := JsonText(AState, 'host');
  EditPort.Text := IntToStr(JsonInt(AState, 'port', 587));
  if JsonText(AState, 'security') = 'tls' then ComboSecurity.ItemIndex := 1
  else if JsonText(AState, 'security') = 'none' then ComboSecurity.ItemIndex := 2
  else ComboSecurity.ItemIndex := 0;
  EditUsername.Text := JsonText(AState, 'username');
  EditPassword.Text := '';
  if JsonBool(AState, 'has_password') then
    EditPassword.TextHint := 'Senha atual preservada; preencha para trocar'
  else
    EditPassword.TextHint := 'Senha ou senha de aplicativo';
  EditFromName.Text := JsonText(AState, 'from_name');
  EditFromEmail.Text := JsonText(AState, 'from_email');
  EditNotify.Text := JsonText(AState, 'notify_email');
  Message_('Configuração carregada. A senha armazenada nunca é exibida.');
end;

procedure TEmailSettingsForm.ButtonSaveClick(Sender: TObject);
var
  Body: TJSONObject;
  Token, Url, Security: string;
  Client: TApiClient;
  Port: Integer;
begin
  Url := Path;
  if Url = '' then Exit;
  if not TryStrToInt(Trim(EditPort.Text), Port) then
  begin
    Message_('Porta SMTP inválida.');
    Exit;
  end;
  case ComboSecurity.ItemIndex of
    1: Security := 'tls';
    2: Security := 'none';
  else
    Security := 'starttls';
  end;
  Body := TJSONObject.Create;
  try
    Body.AddPair('enabled', TJSONBool.Create(CheckEnabled.Checked));
    Body.AddPair('host', Trim(EditHost.Text));
    Body.AddPair('port', TJSONNumber.Create(Port));
    Body.AddPair('security', Security);
    Body.AddPair('username', Trim(EditUsername.Text));
    Body.AddPair('password', EditPassword.Text);
    Body.AddPair('from_name', Trim(EditFromName.Text));
    Body.AddPair('from_email', Trim(EditFromEmail.Text));
    Body.AddPair('notify_email', Trim(EditNotify.Text));
    Token := FSession.Token;
    Client := FSession.Client;
    SetBusy(True);
    FRunner.Run(
      function: TJSONValue begin Result := Client.PutUpsert(Token, Url, Body.ToJSON, 0); end,
      procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
      begin
        SetBusy(False);
        if AError <> '' then Message_('Não foi possível salvar: ' + AError)
        else
        begin
          Message_('Configuração de e-mail salva.');
          if AResult is TJSONObject then ShowState(TJSONObject(AResult));
        end;
      end);
  finally
    Body.Free;
  end;
end;

procedure TEmailSettingsForm.ButtonTestClick(Sender: TObject);
var
  ToEmail: string;
  Body: TJSONObject;
  Token, Url: string;
  Client: TApiClient;
begin
  Url := Path;
  if Url = '' then Exit;
  ToEmail := Trim(EditNotify.Text);
  if ToEmail = '' then ToEmail := Trim(EditFromEmail.Text);
  if ToEmail = '' then
  begin
    Message_('Informe o e-mail de notificação ou o remetente para testar.');
    Exit;
  end;
  Body := TJSONObject.Create;
  try
    Body.AddPair('to_email', ToEmail);
    Token := FSession.Token;
    Client := FSession.Client;
    SetBusy(True);
    Message_('Enviando mensagem de teste para ' + ToEmail + '...');
    FRunner.Run(
      function: TJSONValue begin
        Result := Client.Post(Token, Url + '/test', Body.ToJSON);
      end,
      procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
      begin
        SetBusy(False);
        if AError <> '' then Message_('Teste falhou: ' + AError)
        else if (AResult is TJSONObject) and JsonBool(TJSONObject(AResult), 'ok') then
          Message_('Mensagem de teste enviada para ' + ToEmail + '.')
        else if AResult is TJSONObject then
          Message_('Teste falhou: ' + JsonText(TJSONObject(AResult), 'message'));
      end);
  finally
    Body.Free;
  end;
end;

end.
