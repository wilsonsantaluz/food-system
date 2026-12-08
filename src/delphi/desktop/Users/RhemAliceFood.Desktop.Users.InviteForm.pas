unit RhemAliceFood.Desktop.Users.InviteForm;

// Convite de primeiro acesso: cria o usuário com senha interna aleatória e envia um código
// de uso único. Nenhuma senha é exibida ou transmitida em texto.

interface

uses
  System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Users.AccessController, RhemAliceFood.UI.Controls;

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
    FController: TAccessController;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    class function Execute(ASession: TDesktopSession): Boolean;
  end;

implementation

{$R *.dfm}

uses
  Winapi.Windows, RhemAliceFood.Desktop.Core.Tasks, RhemAliceFood.Desktop.Users.Gateway;

constructor TInviteUserForm.Create(AOwner: TComponent);
begin
  inherited;
  FController := TAccessController.Create(NewTaskRunner,
    function: IUsersGateway
    begin
      Result := NewUsersGateway(FSession);
    end);
  FController.OnStatus := procedure(AText: string) begin LabelMessage.Caption := AText; end;
  FController.OnBusy := procedure(ABusy: Boolean) begin ButtonInvite.Enabled := not ABusy; end;
  FController.OnInvited := procedure begin ModalResult := mrOk; end;
end;

destructor TInviteUserForm.Destroy;
begin
  FreeAndNil(FController);
  inherited;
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

procedure TInviteUserForm.ButtonInviteClick(Sender: TObject);
begin
  FController.Invite(EditLogin.Text, EditName.Text, EditEmail.Text);
end;

end.
