unit RhemAliceFood.Desktop.PublicPanel.Form;

// Configuração do painel público (Fase G). Tela pontual aberta em Salão e mesas > Terminais.
// Reutiliza o cadastro de terminais com kind=display para pareamento, renovação e revogação;
// a configuração em si é um recurso por filial (GET/PUT public-panel/settings, If-Match).
// O Desktop não acessa banco nem decide a projeção pública: só envia os campos e traduz a API.

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.Math, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  Vcl.ExtCtrls, Vcl.Graphics, RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.PublicPanel.Controller,
  RhemAliceFood.UI.Controls;

type
  TPublicPanelForm = class(TForm)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    ContentScroll: TScrollBox;
    SettingsCard: TRhemCard;
    FieldDisplayName: TRhemFormField;
    EditDisplayName: TEdit;
    FieldMode: TRhemFormField;
    ComboMode: TComboBox;
    FieldTheme: TRhemFormField;
    ComboTheme: TComboBox;
    FieldMessage: TRhemFormField;
    EditMessage: TEdit;
    ChannelsCard: TRhemCard;
    CheckCounter: TCheckBox;
    CheckPickup: TCheckBox;
    CheckDelivery: TCheckBox;
    CheckAudio: TCheckBox;
    FieldRefresh: TRhemFormField;
    EditRefresh: TEdit;
    FieldHighlight: TRhemFormField;
    EditHighlight: TEdit;
    FieldRemain: TRhemFormField;
    EditRemain: TEdit;
    TrackingCard: TRhemCard;
    FieldCredential: TRhemFormField;
    EditCredential: TEdit;
    FieldAfter: TRhemFormField;
    EditAfter: TEdit;
    FieldAbsolute: TRhemFormField;
    EditAbsolute: TEdit;
    DisplayCard: TRhemCard;
    FieldDisplay: TRhemFormField;
    ComboDisplay: TComboBox;
    LabelDisplayStatus: TLabel;
    LabelLogo: TLabel;
    ImageLogo: TImage;
    LabelPanelUrl: TLabel;
    ButtonDisplayNew: TRhemButton;
    ButtonDisplayActivate: TRhemButton;
    ButtonDisplayPair: TRhemButton;
    ButtonDisplayRevoke: TRhemButton;
    ButtonPanelCopy: TRhemButton;
    ButtonPanelPreview: TRhemButton;
    ButtonDisplayRefresh: TRhemButton;
    FooterCard: TRhemCard;
    LabelMessage: TLabel;
    ButtonSave: TRhemButton;
    ButtonClose: TRhemButton;
    procedure FormShow(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure EditorChanged(Sender: TObject);
    procedure ButtonSaveClick(Sender: TObject);
    procedure ButtonDisplayNewClick(Sender: TObject);
    procedure ButtonDisplayActivateClick(Sender: TObject);
    procedure ButtonDisplayPairClick(Sender: TObject);
    procedure ButtonDisplayRevokeClick(Sender: TObject);
    procedure ButtonDisplayRefreshClick(Sender: TObject);
    procedure ButtonPanelCopyClick(Sender: TObject);
    procedure ButtonPanelPreviewClick(Sender: TObject);
    procedure ComboDisplayChange(Sender: TObject);
  private
    FSession: TDesktopSession;
    FController: TPublicPanelController;
    FInitialState: string;
    FPanelUrl: string;
    FDisplays: TArray<TDisplayTerminal>;
    function CaptureState: string;
    function Selected: TDisplayTerminal;
    function Typed: TPanelSettings;
    procedure ShowSettings(const ASettings: TPanelSettings);
    procedure ShowDisplays(const ADisplays: TArray<TDisplayTerminal>);
    procedure ShowLogo(const ALogoBase64: string);
    procedure ShowPanelAddress(const AAddress: TPanelAddress);
    procedure UpdateActions;
    procedure ShowMessage(const AText: string);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    class procedure Execute(ASession: TDesktopSession);
  end;

implementation

{$R *.dfm}

uses
  System.NetEncoding, System.StrUtils, Vcl.Clipbrd,
  RhemAliceFood.Desktop.SelfService.PairingForm, RhemAliceFood.UI.Dialog, Winapi.Windows, Winapi.ShellAPI,
  RhemAliceFood.Desktop.Core.Tasks, RhemAliceFood.Desktop.PublicPanel.Gateway;

constructor TPublicPanelForm.Create(AOwner: TComponent);
begin
  inherited;
  FController := TPublicPanelController.Create(NewTaskRunner, NewTaskRunner,
    function: IPublicPanelGateway
    begin
      Result := NewPublicPanelGateway(FSession);
    end);
  FController.OnStatus := procedure(AText: string) begin ShowMessage(AText); end;
  FController.OnSettings := procedure(ASettings: TPanelSettings) begin ShowSettings(ASettings); end;
  FController.OnDisplays := procedure(ADisplays: TArray<TDisplayTerminal>) begin ShowDisplays(ADisplays); end;
  FController.OnLogo := procedure(ALogo: string) begin ShowLogo(ALogo); end;
  FController.OnAddress := procedure(AAddress: TPanelAddress) begin ShowPanelAddress(AAddress); end;
  FController.OnClean := procedure begin FInitialState := CaptureState; end;
  FController.OnState := procedure
    begin
      UpdateActions;
      if FController.Busy then Screen.Cursor := crHourGlass else Screen.Cursor := crDefault;
    end;
end;

destructor TPublicPanelForm.Destroy;
begin
  FreeAndNil(FController);
  inherited;
end;

class procedure TPublicPanelForm.Execute(ASession: TDesktopSession);
var Form: TPublicPanelForm;
begin
  Form := TPublicPanelForm.Create(nil);
  try
    Form.FSession := ASession;
    Form.ShowModal;
  finally
    Form.Free;
  end;
end;

procedure TPublicPanelForm.FormShow(Sender: TObject);
begin
  if FSession <> nil then
    HeaderCard.Description := 'TVs e navegadores da filial ' + FSession.EstablishmentName +
      '. O painel é somente leitura e usa a credencial de um terminal de exibição.';
  ComboMode.Items.Clear;
  for var I := Low(PanelModeLabels) to High(PanelModeLabels) do ComboMode.Items.Add(PanelModeLabels[I]);
  ComboTheme.Items.Clear;
  for var I := Low(PanelThemeLabels) to High(PanelThemeLabels) do ComboTheme.Items.Add(PanelThemeLabels[I]);
  if (FSession = nil) or (FSession.Token = '') then
  begin
    ShowMessage('Entre no sistema para configurar o painel.');
    Exit;
  end;
  FController.Load;
end;

procedure TPublicPanelForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  case Key of
    VK_ESCAPE: ModalResult := mrCancel;
    VK_F5: FController.Load;
    VK_F9:
      if ButtonSave.Enabled then ButtonSaveClick(nil);
  else
    Exit;
  end;
  Key := 0;
end;

procedure TPublicPanelForm.ShowSettings(const ASettings: TPanelSettings);
begin
  EditDisplayName.Text := ASettings.DisplayName;
  ComboMode.ItemIndex := PanelCodeIndex(PanelModeCodes, ASettings.Mode);
  ComboTheme.ItemIndex := PanelCodeIndex(PanelThemeCodes, ASettings.Theme);
  EditMessage.Text := ASettings.InstitutionalMessage;
  CheckCounter.Checked := ASettings.ShowCounter;
  CheckPickup.Checked := ASettings.ShowPickup;
  CheckDelivery.Checked := ASettings.ShowDelivery;
  CheckAudio.Checked := ASettings.AudioEnabled;
  EditRefresh.Text := ASettings.Refresh;
  EditHighlight.Text := ASettings.Highlight;
  EditRemain.Text := ASettings.Remain;
  EditCredential.Text := ASettings.Credential;
  EditAfter.Text := ASettings.After;
  EditAbsolute.Text := ASettings.Absolute;
end;

function TPublicPanelForm.Typed: TPanelSettings;
begin
  Result.DisplayName := EditDisplayName.Text;
  Result.Mode := PanelModeCodes[Max(0, ComboMode.ItemIndex)];
  Result.Theme := PanelThemeCodes[Max(0, ComboTheme.ItemIndex)];
  Result.InstitutionalMessage := EditMessage.Text;
  Result.ShowCounter := CheckCounter.Checked;
  Result.ShowPickup := CheckPickup.Checked;
  Result.ShowDelivery := CheckDelivery.Checked;
  Result.AudioEnabled := CheckAudio.Checked;
  Result.Refresh := EditRefresh.Text;
  Result.Highlight := EditHighlight.Text;
  Result.Remain := EditRemain.Text;
  Result.Credential := EditCredential.Text;
  Result.After := EditAfter.Text;
  Result.Absolute := EditAbsolute.Text;
end;

procedure TPublicPanelForm.ShowDisplays(const ADisplays: TArray<TDisplayTerminal>);
var
  Previous: string;
  Index, I: Integer;
begin
  Previous := Selected.Id;
  FDisplays := ADisplays;
  ComboDisplay.Items.Clear;
  Index := -1;
  for I := 0 to High(FDisplays) do
  begin
    ComboDisplay.Items.Add(FDisplays[I].Name);
    if FDisplays[I].Id = Previous then Index := I;
  end;
  ComboDisplay.Enabled := Length(FDisplays) > 0;
  if (Index < 0) and (Length(FDisplays) > 0) then Index := 0;
  ComboDisplay.ItemIndex := Index;
  UpdateActions;
end;

procedure TPublicPanelForm.ShowLogo(const ALogoBase64: string);
var Bytes: TBytes; Stream: TBytesStream;
begin
  ImageLogo.Picture.Graphic := nil;
  if Trim(ALogoBase64) = '' then
  begin
    LabelLogo.Caption := 'Sem logotipo da empresa. O painel usa o nome do estabelecimento.';
    Exit;
  end;
  try
    Bytes := TNetEncoding.Base64.DecodeStringToBytes(ALogoBase64);
    Stream := TBytesStream.Create(Bytes);
    try
      ImageLogo.Picture.LoadFromStream(Stream);
      LabelLogo.Caption := 'Logotipo da empresa (gerenciado em Organização).';
    finally
      Stream.Free;
    end;
  except
    ImageLogo.Picture.Graphic := nil;
    LabelLogo.Caption := 'Logotipo indisponível. Gerencie em Organização.';
  end;
end;

procedure TPublicPanelForm.ShowPanelAddress(const AAddress: TPanelAddress);
begin
  FPanelUrl := AAddress.Url;
  if AAddress.LocalOnly then
    LabelPanelUrl.Caption := AAddress.Url + ' (só neste computador; use o endereço da rede para as TVs)'
  else
    LabelPanelUrl.Caption := AAddress.Url;
  ButtonPanelCopy.Enabled := FPanelUrl <> '';
  ButtonPanelPreview.Enabled := FPanelUrl <> '';
end;

function TPublicPanelForm.CaptureState: string;
begin
  Result := EditDisplayName.Text + #0 + IntToStr(ComboMode.ItemIndex) + #0 +
    IntToStr(ComboTheme.ItemIndex) + #0 + EditMessage.Text + #0 +
    BoolToStr(CheckCounter.Checked, True) + #0 + BoolToStr(CheckPickup.Checked, True) + #0 +
    BoolToStr(CheckDelivery.Checked, True) + #0 + BoolToStr(CheckAudio.Checked, True) + #0 +
    EditRefresh.Text + #0 + EditHighlight.Text + #0 + EditRemain.Text + #0 +
    EditCredential.Text + #0 + EditAfter.Text + #0 + EditAbsolute.Text;
end;

function TPublicPanelForm.Selected: TDisplayTerminal;
begin
  Result := Default(TDisplayTerminal);
  if (ComboDisplay.ItemIndex >= 0) and (ComboDisplay.ItemIndex < Length(FDisplays)) then
    Result := FDisplays[ComboDisplay.ItemIndex];
end;

procedure TPublicPanelForm.UpdateActions;
var
  CanWrite, HasDisplay, Ready: Boolean;
  Status: string;
begin
  CanWrite := (FSession <> nil) and FSession.HasPermission('terminals.write');
  HasDisplay := ComboDisplay.Enabled and (Selected.Id <> '');
  Status := Selected.Status;
  Ready := not FController.Busy;
  ButtonSave.Enabled := FController.Loaded and CanWrite and Ready and (CaptureState <> FInitialState);
  ButtonSave.Caption := 'Salvar';
  ButtonDisplayNew.Enabled := FController.Loaded and CanWrite and Ready;
  ButtonDisplayRefresh.Enabled := FController.Loaded and Ready;
  ButtonDisplayActivate.Enabled := HasDisplay and CanWrite and Ready;
  ButtonDisplayActivate.Caption := IfThen(Status = 'inactive', 'Ativar', 'Inativar');
  ButtonDisplayPair.Enabled := HasDisplay and CanWrite and Ready and (Status <> 'inactive');
  ButtonDisplayRevoke.Enabled := HasDisplay and CanWrite and Ready and
    ((Status = 'paired') or (Status = 'pending'));
  if not HasDisplay then
    LabelDisplayStatus.Caption := 'Nenhum terminal de exibição cadastrado. Use "Novo painel" para criar.'
  else
    LabelDisplayStatus.Caption := 'Situação: ' + DisplayStatusText(Status) + '.';
end;

procedure TPublicPanelForm.ShowMessage(const AText: string);
begin
  LabelMessage.Caption := AText;
end;

procedure TPublicPanelForm.EditorChanged(Sender: TObject);
begin
  if (FController <> nil) and FController.Loaded then UpdateActions;
end;

procedure TPublicPanelForm.ComboDisplayChange(Sender: TObject);
begin
  UpdateActions;
end;

procedure TPublicPanelForm.ButtonSaveClick(Sender: TObject);
begin
  FController.Save(Typed);
end;

procedure TPublicPanelForm.ButtonDisplayNewClick(Sender: TObject);
var
  Name: string;
begin
  if (FSession = nil) or FController.Busy or not FSession.HasPermission('terminals.write') then Exit;
  Name := 'Painel público';
  if TRhemDialog.AskText('Novo painel', 'Nome do terminal de exibição.', Name, Name, False,
    'Criar painel', 'Nome do painel') then
    FController.CreateDisplay(Name);
end;

procedure TPublicPanelForm.ButtonDisplayActivateClick(Sender: TObject);
begin
  FController.ToggleDisplay(Selected);
end;

procedure TPublicPanelForm.ButtonDisplayPairClick(Sender: TObject);
begin
  if (FSession = nil) or (Selected.Id = '') or FController.Busy then Exit;
  TPairingForm.Execute(FSession, Selected.Id, Selected.Name);
  FController.Load;
end;

procedure TPublicPanelForm.ButtonDisplayRevokeClick(Sender: TObject);
var
  Id: string;
begin
  Id := Selected.Id;
  if (Id = '') or FController.Busy then Exit;
  if TRhemDialog.Confirm('Revogar credencial do painel',
    'Revogar a credencial desta TV? Ela volta à tela de pareamento na próxima leitura.',
    rdkWarning, 'Revogar', 'Cancelar') then
    FController.Revoke(Id);
end;

procedure TPublicPanelForm.ButtonDisplayRefreshClick(Sender: TObject);
begin
  FController.Load;
end;

procedure TPublicPanelForm.ButtonPanelCopyClick(Sender: TObject);
begin
  if FPanelUrl = '' then Exit;
  Clipboard.AsText := FPanelUrl;
  ShowMessage('Endereço do painel copiado: ' + FPanelUrl);
end;

procedure TPublicPanelForm.ButtonPanelPreviewClick(Sender: TObject);
begin
  if FPanelUrl = '' then Exit;
  ShellExecute(0, 'open', PChar(FPanelUrl), nil, nil, SW_SHOWNORMAL);
end;

end.
