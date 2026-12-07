unit RhemAliceFood.Desktop.Identity.PasswordRecoveryForm;

// Recuperação de senha sem sessão: pede o código por e-mail e troca a senha com o código
// de uso único. A resposta do pedido é sempre genérica, sem revelar se o login existe.

interface

uses
  System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Identity.Controllers,
  RhemAliceFood.UI.Controls;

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
    FController: TPasswordRecoveryController;
    procedure SetBusy(const ABusy: Boolean);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    class procedure Execute(AClient: TApiClient);
  end;

implementation

{$R *.dfm}

uses
  Winapi.Windows, RhemAliceFood.Desktop.Core.Tasks, RhemAliceFood.Desktop.Identity.Gateway;

constructor TPasswordRecoveryForm.Create(AOwner: TComponent);
begin
  inherited;
  FController := TPasswordRecoveryController.Create(NewTaskRunner,
    function: IIdentityGateway
    begin
      Result := NewIdentityGateway(FClient);
    end);
  FController.OnStatus := procedure(AText: string) begin LabelMessage.Caption := AText; end;
  FController.OnBusy := procedure(ABusy: Boolean) begin SetBusy(ABusy); end;
  FController.OnReset := procedure
    begin
      EditPassword.Text := '';
      EditConfirm.Text := '';
      EditToken.Text := '';
    end;
end;

destructor TPasswordRecoveryForm.Destroy;
begin
  FreeAndNil(FController);
  inherited;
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

procedure TPasswordRecoveryForm.SetBusy(const ABusy: Boolean);
begin
  ButtonRequest.Enabled := not ABusy;
  ButtonReset.Enabled := not ABusy;
  if ABusy then Screen.Cursor := crHourGlass else Screen.Cursor := crDefault;
end;

procedure TPasswordRecoveryForm.ButtonRequestClick(Sender: TObject);
begin
  FController.RequestCode(EditLogin.Text);
end;

procedure TPasswordRecoveryForm.ButtonResetClick(Sender: TObject);
begin
  FController.Reset(EditToken.Text, EditPassword.Text, EditConfirm.Text);
end;

end.
