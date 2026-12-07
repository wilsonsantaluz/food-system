unit RhemAliceFood.Desktop.Users.InviteForm;

// Convite de primeiro acesso: cria o usuário com senha interna aleatória e envia um código
// de uso único. Nenhuma senha é exibida ou transmitida em texto.

interface

uses
  System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.UI.Controls;

type
  TInviteUserForm = class(TForm)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    FormCard: TRhemCard;
    FieldLogin: TRhemFormField;
    EditLogin: TEdit;
    FieldName: TRhemFormField;
    EditName: TEdit;
    FieldEmail: TRhemFormField;
    EditEmail: TEdit;
    FooterCard: TRhemCard;
    LabelMessage: TLabel;
    ButtonInvite: TRhemButton;
    ButtonClose: TRhemButton;
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ButtonInviteClick(Sender: TObject);
  private
    FSession: TDesktopSession;
    FRunner: TApiRunner;
    procedure Message_(const AText: string);
  public
    constructor Create(AOwner: TComponent); override;
    class function Execute(ASession: TDesktopSession): Boolean;
  end;

implementation

{$R *.dfm}

uses
  Winapi.Windows;

constructor TInviteUserForm.Create(AOwner: TComponent);
begin
  inherited;
  FRunner := TApiRunner.Create(Self);
end;

class function TInviteUserForm.Execute(ASession: TDesktopSession): Boolean;
var
  Form: TInviteUserForm;
begin
  Form := TInviteUserForm.Create(nil);
  try
    Form.FSession := ASession;
    Result := Form.ShowModal = mrOk;
  finally
    Form.Free;
  end;
end;

procedure TInviteUserForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then ModalResult := mrCancel;
end;

procedure TInviteUserForm.Message_(const AText: string);
begin
  LabelMessage.Caption := AText;
end;

procedure TInviteUserForm.ButtonInviteClick(Sender: TObject);
var
  Body: TJSONObject;
  Token: string;
  Client: TApiClient;
begin
  if (FSession = nil) or (FSession.Token = '') then Exit;
  if (Trim(EditLogin.Text) = '') or (Trim(EditName.Text) = '') or (Pos('@', EditEmail.Text) = 0) then
  begin
    Message_('Informe login, nome e um e-mail válido.');
    Exit;
  end;
  Body := TJSONObject.Create;
  try
    Body.AddPair('login', Trim(EditLogin.Text));
    Body.AddPair('display_name', Trim(EditName.Text));
    Body.AddPair('email', Trim(EditEmail.Text));
    Token := FSession.Token;
    Client := FSession.Client;
    ButtonInvite.Enabled := False;
    Message_('Criando o convite...');
    FRunner.Run(
      function: TJSONValue begin Result := Client.Post(Token, '/v1/users/invite', Body.ToJSON); end,
      procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
      begin
        ButtonInvite.Enabled := True;
        if AError <> '' then Message_('Não foi possível convidar: ' + AError)
        else
        begin
          Message_('Convite criado. O código foi colocado na fila de e-mail; confira o SMTP se não chegar.');
          ModalResult := mrOk;
        end;
      end);
  finally
    Body.Free;
  end;
end;

end.
