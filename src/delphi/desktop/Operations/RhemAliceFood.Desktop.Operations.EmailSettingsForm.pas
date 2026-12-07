unit RhemAliceFood.Desktop.Operations.EmailSettingsForm;

// Configuração de SMTP e teste de envio. A senha nunca é devolvida pelo servidor; deixar o
// campo vazio mantém a senha atual. O teste usa a configuração já salva.

interface

uses
  System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Operations.EmailController,
  RhemAliceFood.UI.Controls;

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
    FController: TEmailController;
    procedure ShowSettings(const ASettings: TEmailSettings);
    procedure SetBusy(const ABusy: Boolean);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    class procedure Execute(ASession: TDesktopSession);
  end;

implementation

{$R *.dfm}

uses
  Winapi.Windows, RhemAliceFood.Desktop.Core.Tasks, RhemAliceFood.Desktop.Operations.Gateway;

constructor TEmailSettingsForm.Create(AOwner: TComponent);
begin
  inherited;
  FController := TEmailController.Create(NewTaskRunner,
    function: IOperationsGateway
    begin
      Result := NewOperationsGateway(FSession);
    end);
  FController.OnStatus := procedure(AText: string) begin LabelMessage.Caption := AText; end;
  FController.OnBusy := procedure(ABusy: Boolean) begin SetBusy(ABusy); end;
  FController.OnSettings := procedure(ASettings: TEmailSettings) begin ShowSettings(ASettings); end;
end;

destructor TEmailSettingsForm.Destroy;
begin
  FreeAndNil(FController);
  inherited;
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

procedure TEmailSettingsForm.FormShow(Sender: TObject);
begin
  FController.Load;
end;

procedure TEmailSettingsForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then ModalResult := mrCancel;
end;

procedure TEmailSettingsForm.SetBusy(const ABusy: Boolean);
begin
  ButtonSave.Enabled := not ABusy;
  ButtonTest.Enabled := not ABusy;
  if ABusy then Screen.Cursor := crHourGlass else Screen.Cursor := crDefault;
end;

procedure TEmailSettingsForm.ShowSettings(const ASettings: TEmailSettings);
var
  I: Integer;
begin
  CheckEnabled.Checked := ASettings.Enabled;
  EditHost.Text := ASettings.Host;
  EditPort.Text := ASettings.Port;
  ComboSecurity.ItemIndex := 0;
  for I := 0 to High(SecurityCodes) do
    if SecurityCodes[I] = ASettings.Security then ComboSecurity.ItemIndex := I;
  EditUsername.Text := ASettings.Username;
  EditPassword.Text := '';
  if ASettings.HasPassword then
    EditPassword.TextHint := 'Senha atual preservada; preencha para trocar'
  else
    EditPassword.TextHint := 'Senha ou senha de aplicativo';
  EditFromName.Text := ASettings.FromName;
  EditFromEmail.Text := ASettings.FromEmail;
  EditNotify.Text := ASettings.NotifyEmail;
end;

procedure TEmailSettingsForm.ButtonSaveClick(Sender: TObject);
var
  Settings: TEmailSettings;
begin
  Settings := Default(TEmailSettings);
  Settings.Enabled := CheckEnabled.Checked;
  Settings.Host := EditHost.Text;
  Settings.Port := EditPort.Text;
  Settings.Security := SecurityCodes[0];
  if ComboSecurity.ItemIndex > 0 then
    Settings.Security := SecurityCodes[ComboSecurity.ItemIndex];
  Settings.Username := EditUsername.Text;
  Settings.Password := EditPassword.Text;
  Settings.FromName := EditFromName.Text;
  Settings.FromEmail := EditFromEmail.Text;
  Settings.NotifyEmail := EditNotify.Text;
  FController.Save(Settings);
end;

procedure TEmailSettingsForm.ButtonTestClick(Sender: TObject);
begin
  FController.Test(EditNotify.Text, EditFromEmail.Text);
end;

end.
