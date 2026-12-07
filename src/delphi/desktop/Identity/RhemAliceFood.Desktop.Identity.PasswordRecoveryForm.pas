unit RhemAliceFood.Desktop.Identity.PasswordRecoveryForm;

// Recuperação de senha sem sessão: pede o código por e-mail e troca a senha com o código
// de uso único. A resposta do pedido é sempre genérica, sem revelar se o login existe.

interface

uses
  System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.UI.Controls;

type
  TPasswordRecoveryForm = class(TForm)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    RequestCard: TRhemCard;
    FieldLogin: TRhemFormField;
    EditLogin: TEdit;
    ButtonRequest: TRhemButton;
    ResetCard: TRhemCard;
    FieldToken: TRhemFormField;
    EditToken: TEdit;
    FieldPassword: TRhemFormField;
    EditPassword: TEdit;
    FieldConfirm: TRhemFormField;
    EditConfirm: TEdit;
    ButtonReset: TRhemButton;
    FooterCard: TRhemCard;
    LabelMessage: TLabel;
    ButtonClose: TRhemButton;
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ButtonRequestClick(Sender: TObject);
    procedure ButtonResetClick(Sender: TObject);
  private
    FClient: TApiClient;
    FRunner: TApiRunner;
    procedure SetBusy(const ABusy: Boolean);
    procedure Message_(const AText: string);
  public
    constructor Create(AOwner: TComponent); override;
    class procedure Execute(AClient: TApiClient);
  end;

implementation

{$R *.dfm}

uses
  Winapi.Windows;

constructor TPasswordRecoveryForm.Create(AOwner: TComponent);
begin
  inherited;
  FRunner := TApiRunner.Create(Self);
end;

class procedure TPasswordRecoveryForm.Execute(AClient: TApiClient);
var
  Form: TPasswordRecoveryForm;
begin
  Form := TPasswordRecoveryForm.Create(nil);
  try
    Form.FClient := AClient;
    Form.ShowModal;
  finally
    Form.Free;
  end;
end;

procedure TPasswordRecoveryForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then ModalResult := mrCancel;
end;

procedure TPasswordRecoveryForm.Message_(const AText: string);
begin
  LabelMessage.Caption := AText;
end;

procedure TPasswordRecoveryForm.SetBusy(const ABusy: Boolean);
begin
  ButtonRequest.Enabled := not ABusy;
  ButtonReset.Enabled := not ABusy;
  if ABusy then Screen.Cursor := crHourGlass else Screen.Cursor := crDefault;
end;

procedure TPasswordRecoveryForm.ButtonRequestClick(Sender: TObject);
var
  Body: TJSONObject;
begin
  if FClient = nil then Exit;
  if Trim(EditLogin.Text) = '' then
  begin
    Message_('Informe seu login.');
    Exit;
  end;
  Body := TJSONObject.Create;
  try
    Body.AddPair('login', Trim(EditLogin.Text));
    SetBusy(True);
    Message_('Solicitando o código...');
    FRunner.Run(
      function: TJSONValue begin Result := FClient.Post('', '/v1/password/forgot', Body.ToJSON); end,
      procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
      begin
        SetBusy(False);
        if AError <> '' then Message_('Não foi possível solicitar: ' + AError)
        else Message_('Se o usuário existir e tiver e-mail cadastrado, o código será enviado. ' +
          'Peça ao administrador se não houver e-mail.');
      end);
  finally
    Body.Free;
  end;
end;

procedure TPasswordRecoveryForm.ButtonResetClick(Sender: TObject);
var
  Body: TJSONObject;
begin
  if FClient = nil then Exit;
  if Trim(EditToken.Text) = '' then
  begin
    Message_('Informe o código recebido por e-mail.');
    Exit;
  end;
  if EditPassword.Text <> EditConfirm.Text then
  begin
    Message_('As senhas não coincidem.');
    Exit;
  end;
  Body := TJSONObject.Create;
  try
    Body.AddPair('token', Trim(EditToken.Text));
    Body.AddPair('new_password', EditPassword.Text);
    SetBusy(True);
    Message_('Alterando a senha...');
    FRunner.Run(
      function: TJSONValue begin Result := FClient.Post('', '/v1/password/reset', Body.ToJSON); end,
      procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
      begin
        SetBusy(False);
        if AError <> '' then Message_('Não foi possível alterar: ' + AError)
        else
        begin
          Message_('Senha alterada. Feche esta janela e entre com a nova senha.');
          EditPassword.Text := '';
          EditConfirm.Text := '';
          EditToken.Text := '';
        end;
      end);
  finally
    Body.Free;
  end;
end;

end.
