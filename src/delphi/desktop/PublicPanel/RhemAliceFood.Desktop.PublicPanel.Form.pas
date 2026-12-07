unit RhemAliceFood.Desktop.PublicPanel.Form;

// Configuração do painel público (Fase G). Tela pontual aberta em Salão e mesas > Terminais.
// Reutiliza o cadastro de terminais com kind=display para pareamento, renovação e revogação;
// a configuração em si é um recurso por filial (GET/PUT public-panel/settings, If-Match).
// O Desktop não acessa banco nem decide a projeção pública: só envia os campos e traduz a API.

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.Math, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  Vcl.ExtCtrls, Vcl.Graphics, RhemAliceFood.Desktop.Core.Api, RhemAliceFood.UI.Controls;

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
    FLoadRunner: TApiRunner;
    FActionRunner: TApiRunner;
    FVersion: Integer;
    FInitialState: string;
    FLoaded: Boolean;
    FBusy: Boolean;
    FPanelUrl: string;
    FDisplayIds, FDisplayNames, FDisplayStatus, FDisplayVersions: TStringList;
    function SettingsPath: string;
    function TerminalsPath: string;
    function EstablishmentPath(const AResource: string): string;
    function CaptureState: string;
    function SelectedTerminalId: string;
    function SelectedTerminalName: string;
    function SelectedTerminalStatus: string;
    function SelectedTerminalVersion: Integer;
    procedure Load;
    procedure ShowCombined(const AResult: TJSONObject);
    procedure ShowSettings(const ASettings: TJSONObject);
    procedure ShowTerminals(const ATerminals: TJSONArray);
    procedure ShowLogo(const ALogoBase64: string);
    procedure ShowPanelAddress(const ADeployment: TJSONObject);
    function BuildBody(out AError: string): string;
    procedure UpdateActions;
    procedure SetBusy(const ABusy: Boolean; const AMessage: string);
    procedure ShowMessage(const AText: string);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    class procedure Execute(ASession: TDesktopSession);
  end;

implementation

{$R *.dfm}

uses
  System.NetEncoding, System.StrUtils, Vcl.Clipbrd, Vcl.Dialogs,
  RhemAliceFood.Desktop.SelfService.PairingForm, RhemAliceFood.UI.Dialog, Winapi.Windows, Winapi.ShellAPI;

const
  ModeCodes: array[0..1] of string = ('pickup', 'tracking');
  ModeLabels: array[0..1] of string = ('Retirada e acompanhamento', 'Acompanhamento do pedido');
  ThemeCodes: array[0..1] of string = ('dark', 'light');
  ThemeLabels: array[0..1] of string = ('Escuro', 'Claro');

function JsonArrayOf(const AObject: TJSONObject; const AName: string): TJSONArray;
var Value: TJSONValue;
begin
  Result := nil;
  if AObject = nil then Exit;
  Value := AObject.GetValue(AName);
  if Value is TJSONArray then Result := TJSONArray(Value);
end;

function JsonObjectOf(const AObject: TJSONObject; const AName: string): TJSONObject;
var Value: TJSONValue;
begin
  Result := nil;
  if AObject = nil then Exit;
  Value := AObject.GetValue(AName);
  if Value is TJSONObject then Result := TJSONObject(Value);
end;

function FirstText(const AArray: TJSONArray): string;
begin
  Result := '';
  if (AArray <> nil) and (AArray.Count > 0) then Result := AArray.Items[0].Value;
end;

// Reduz "http://host:porta/setup" a "http://host:porta".
function UrlOrigin(const AUrl: string): string;
var I: Integer;
begin
  Result := Trim(AUrl);
  I := Pos('://', Result);
  if I = 0 then Exit('');
  I := Pos('/', Result, I + 3);
  if I > 0 then Result := Copy(Result, 1, I - 1);
end;

function IndexOfCode(const ACodes: array of string; const ACode: string): Integer;
var I: Integer;
begin
  for I := Low(ACodes) to High(ACodes) do
    if SameText(ACodes[I], ACode) then Exit(I);
  Result := 0;
end;

function StatusText(const AStatus: string): string;
begin
  if AStatus = 'paired' then Result := 'Pareado'
  else if AStatus = 'pending' then Result := 'Aguardando pareamento'
  else if AStatus = 'inactive' then Result := 'Inativo'
  else Result := 'Não pareado';
end;

constructor TPublicPanelForm.Create(AOwner: TComponent);
begin
  inherited;
  FLoadRunner := TApiRunner.Create(Self);
  FActionRunner := TApiRunner.Create(Self);
  FDisplayIds := TStringList.Create;
  FDisplayNames := TStringList.Create;
  FDisplayStatus := TStringList.Create;
  FDisplayVersions := TStringList.Create;
  FVersion := 0;
end;

destructor TPublicPanelForm.Destroy;
begin
  FDisplayIds.Free;
  FDisplayNames.Free;
  FDisplayStatus.Free;
  FDisplayVersions.Free;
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

function TPublicPanelForm.EstablishmentPath(const AResource: string): string;
begin
  if (FSession = nil) or (FSession.EstablishmentId = '') then Exit('');
  Result := '/v1/establishments/' + FSession.EstablishmentId + '/' + AResource;
end;

function TPublicPanelForm.SettingsPath: string;
begin
  Result := EstablishmentPath('public-panel/settings');
end;

function TPublicPanelForm.TerminalsPath: string;
begin
  Result := EstablishmentPath('table-terminals?page_size=100');
end;

procedure TPublicPanelForm.FormShow(Sender: TObject);
begin
  if FSession <> nil then
    HeaderCard.Description := 'TVs e navegadores da filial ' + FSession.EstablishmentName +
      '. O painel é somente leitura e usa a credencial de um terminal de exibição.';
  ComboMode.Items.Clear;
  for var I := Low(ModeLabels) to High(ModeLabels) do ComboMode.Items.Add(ModeLabels[I]);
  ComboTheme.Items.Clear;
  for var I := Low(ThemeLabels) to High(ThemeLabels) do ComboTheme.Items.Add(ThemeLabels[I]);
  if (FSession = nil) or (FSession.Token = '') then
  begin
    ShowMessage('Entre no sistema para configurar o painel.');
    Exit;
  end;
  Load;
end;

procedure TPublicPanelForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  case Key of
    VK_ESCAPE: ModalResult := mrCancel;
    VK_F5: Load;
    VK_F9:
      if ButtonSave.Enabled then ButtonSaveClick(nil);
  else
    Exit;
  end;
  Key := 0;
end;

procedure TPublicPanelForm.Load;
var Token, Path, CompanyId: string; Client: TApiClient; Session_: TDesktopSession;
begin
  if (FSession = nil) or FLoadRunner.Busy then Exit;
  Session_ := FSession;
  Token := Session_.Token;
  Client := Session_.Client;
  Path := SettingsPath;
  CompanyId := Session_.CompanyId;
  ShowMessage('Consultando a configuração...');
  FLoadRunner.Run(
    function: TJSONValue
    var Combined, Deployment: TJSONObject; Terminals: TJSONArray; Logo: TBytes; Data: TJSONValue;
    begin
      Combined := TJSONObject.Create;
      try
        Combined.AddPair('settings', Client.Get(Token, Path));
        Data := Client.Get(Token, EstablishmentPath('table-terminals?page_size=100'));
        if (Data is TJSONObject) and (TJSONObject(Data).GetValue('data') is TJSONArray) then
          Combined.AddPair('terminals', TJSONArray(TJSONObject(Data).GetValue('data').Clone))
        else
          Combined.AddPair('terminals', TJSONArray.Create);
        try
          Deployment := Client.Get(Token, EstablishmentPath('deployment'));
          Combined.AddPair('deployment', Deployment);
        except
          Combined.AddPair('deployment', TJSONNull.Create);
        end;
        try
          if (CompanyId <> '') and Client.TryGetBytes(Token, '/v1/companies/' + CompanyId + '/logo', Logo) then
            Combined.AddPair('logo', TNetEncoding.Base64.EncodeBytesToString(Logo));
        except
          // Sem logotipo não impede configurar o painel.
        end;
        Result := Combined;
      except
        Combined.Free;
        raise;
      end;
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then
      begin
        ShowMessage('Configuração indisponível: ' + AError);
        Exit;
      end;
      ShowCombined(AResult as TJSONObject);
    end);
end;

procedure TPublicPanelForm.ShowCombined(const AResult: TJSONObject);
begin
  if AResult = nil then Exit;
  FLoaded := False;
  ShowSettings(JsonObjectOf(AResult, 'settings'));
  ShowTerminals(JsonArrayOf(AResult, 'terminals'));
  ShowLogo(JsonText(AResult, 'logo'));
  ShowPanelAddress(JsonObjectOf(AResult, 'deployment'));
  FInitialState := CaptureState;
  FLoaded := True;
  ShowMessage('Configuração carregada.');
  UpdateActions;
end;

procedure TPublicPanelForm.ShowSettings(const ASettings: TJSONObject);
var Mode, Theme: Integer;
begin
  if ASettings = nil then Exit;
  FVersion := JsonInt(ASettings, 'version');
  EditDisplayName.Text := JsonText(ASettings, 'display_name');
  Mode := IndexOfCode(ModeCodes, JsonText(ASettings, 'mode'));
  ComboMode.ItemIndex := Mode;
  Theme := IndexOfCode(ThemeCodes, JsonText(ASettings, 'theme'));
  ComboTheme.ItemIndex := Theme;
  EditMessage.Text := JsonText(ASettings, 'institutional_message');
  CheckCounter.Checked := JsonBool(ASettings, 'show_counter');
  CheckPickup.Checked := JsonBool(ASettings, 'show_pickup');
  CheckDelivery.Checked := JsonBool(ASettings, 'show_delivery');
  CheckAudio.Checked := JsonBool(ASettings, 'audio_enabled');
  EditRefresh.Text := IntToStr(JsonInt(ASettings, 'refresh_seconds'));
  EditHighlight.Text := IntToStr(JsonInt(ASettings, 'highlight_seconds'));
  EditRemain.Text := IntToStr(JsonInt(ASettings, 'remain_seconds'));
  EditCredential.Text := IntToStr(JsonInt(ASettings, 'credential_days'));
  EditAfter.Text := IntToStr(JsonInt(ASettings, 'tracking_after_hours'));
  EditAbsolute.Text := IntToStr(JsonInt(ASettings, 'tracking_absolute_hours'));
end;

procedure TPublicPanelForm.ShowTerminals(const ATerminals: TJSONArray);
var Previous, Id, Kind: string; Row: TJSONObject; Value: TJSONValue; Index: Integer;
begin
  Previous := SelectedTerminalId;
  FDisplayIds.Clear; FDisplayNames.Clear; FDisplayStatus.Clear; FDisplayVersions.Clear;
  ComboDisplay.Items.Clear;
  if ATerminals <> nil then
    for Value in ATerminals do
      if Value is TJSONObject then
      begin
        Row := TJSONObject(Value);
        Kind := JsonText(Row, 'kind');
        if (Kind <> '') and (Kind <> 'display') then Continue;
        Id := JsonText(Row, 'id');
        if Id = '' then Continue;
        FDisplayIds.Add(Id);
        FDisplayNames.Add(JsonText(Row, 'name'));
        FDisplayStatus.Add(JsonText(Row, 'status'));
        FDisplayVersions.Add(IntToStr(JsonInt(Row, 'version')));
        ComboDisplay.Items.Add(JsonText(Row, 'name'));
      end;
  ComboDisplay.Enabled := FDisplayIds.Count > 0;
  Index := FDisplayIds.IndexOf(Previous);
  if (Index < 0) and (FDisplayIds.Count > 0) then Index := 0;
  if ComboDisplay.Items.Count > 0 then ComboDisplay.ItemIndex := Index
  else ComboDisplay.ItemIndex := -1;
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

procedure TPublicPanelForm.ShowPanelAddress(const ADeployment: TJSONObject);
var Url: string; Http: TJSONObject; Port: Integer;
begin
  FPanelUrl := '';
  if ADeployment <> nil then
    Url := UrlOrigin(FirstText(JsonArrayOf(ADeployment, 'setup_urls')));
  if (Url = '') and (ADeployment <> nil) then
    Url := UrlOrigin(FirstText(JsonArrayOf(ADeployment, 'tablet_urls')));
  if Url = '' then
  begin
    Http := JsonObjectOf(ADeployment, 'http');
    Port := 0;
    if Http <> nil then Port := JsonInt(Http, 'port');
    if Port = 0 then Port := 8090;
    Url := 'http://127.0.0.1:' + IntToStr(Port);
    LabelPanelUrl.Caption := Url + '/painel (só neste computador; use o endereço da rede para as TVs)';
  end
  else
    LabelPanelUrl.Caption := Url + '/painel';
  FPanelUrl := Url + '/painel';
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

function TPublicPanelForm.SelectedTerminalId: string;
begin
  Result := '';
  if (ComboDisplay.ItemIndex >= 0) and (ComboDisplay.ItemIndex < FDisplayIds.Count) then
    Result := FDisplayIds[ComboDisplay.ItemIndex];
end;

function TPublicPanelForm.SelectedTerminalName: string;
begin
  Result := '';
  if (ComboDisplay.ItemIndex >= 0) and (ComboDisplay.ItemIndex < FDisplayNames.Count) then
    Result := FDisplayNames[ComboDisplay.ItemIndex];
end;

function TPublicPanelForm.SelectedTerminalStatus: string;
begin
  Result := '';
  if (ComboDisplay.ItemIndex >= 0) and (ComboDisplay.ItemIndex < FDisplayStatus.Count) then
    Result := FDisplayStatus[ComboDisplay.ItemIndex];
end;

function TPublicPanelForm.SelectedTerminalVersion: Integer;
begin
  Result := 0;
  if (ComboDisplay.ItemIndex >= 0) and (ComboDisplay.ItemIndex < FDisplayVersions.Count) then
    Result := StrToIntDef(FDisplayVersions[ComboDisplay.ItemIndex], 0);
end;

function TPublicPanelForm.BuildBody(out AError: string): string;
var Refresh, Highlight, Remain, Credential, After, Absolute: Integer;
begin
  AError := '';
  Result := '';
  if Trim(EditDisplayName.Text) = '' then
  begin
    AError := 'Informe o nome de exibição do painel.';
    Exit;
  end;
  if not (CheckCounter.Checked or CheckPickup.Checked or CheckDelivery.Checked) then
  begin
    AError := 'Selecione ao menos um canal exibido no painel.';
    Exit;
  end;
  if not TryStrToInt(Trim(EditRefresh.Text), Refresh) or (Refresh < 2) or (Refresh > 60) then
  begin
    AError := 'A atualização deve estar entre 2 e 60 segundos.';
    Exit;
  end;
  if not TryStrToInt(Trim(EditHighlight.Text), Highlight) or (Highlight < 0) or (Highlight > 300) then
  begin
    AError := 'O destaque deve estar entre 0 e 300 segundos.';
    Exit;
  end;
  if not TryStrToInt(Trim(EditRemain.Text), Remain) or (Remain < 0) or (Remain > 600) then
  begin
    AError := 'A permanência após a entrega deve estar entre 0 e 600 segundos.';
    Exit;
  end;
  if not TryStrToInt(Trim(EditCredential.Text), Credential) or (Credential < 1) or (Credential > 365) then
  begin
    AError := 'A validade da credencial deve estar entre 1 e 365 dias.';
    Exit;
  end;
  if not TryStrToInt(Trim(EditAfter.Text), After) or (After < 1) or (After > 168) then
  begin
    AError := 'A janela após a entrega deve estar entre 1 e 168 horas.';
    Exit;
  end;
  if not TryStrToInt(Trim(EditAbsolute.Text), Absolute) or (Absolute < 1) or (Absolute > 720) then
  begin
    AError := 'A validade do link deve estar entre 1 e 720 horas.';
    Exit;
  end;
  Result := TJSONObject.Create
    .AddPair('display_name', Trim(EditDisplayName.Text))
    .AddPair('mode', ModeCodes[Max(0, ComboMode.ItemIndex)])
    .AddPair('theme', ThemeCodes[Max(0, ComboTheme.ItemIndex)])
    .AddPair('show_counter', TJSONBool.Create(CheckCounter.Checked))
    .AddPair('show_pickup', TJSONBool.Create(CheckPickup.Checked))
    .AddPair('show_delivery', TJSONBool.Create(CheckDelivery.Checked))
    .AddPair('refresh_seconds', Refresh)
    .AddPair('highlight_seconds', Highlight)
    .AddPair('remain_seconds', Remain)
    .AddPair('credential_days', Credential)
    .AddPair('tracking_after_hours', After)
    .AddPair('tracking_absolute_hours', Absolute)
    .AddPair('audio_enabled', TJSONBool.Create(CheckAudio.Checked))
    .AddPair('institutional_message', Trim(EditMessage.Text)).ToJSON;
end;

procedure TPublicPanelForm.UpdateActions;
var CanWrite, HasDisplay, HasChanges: Boolean; Status: string;
begin
  CanWrite := (FSession <> nil) and FSession.HasPermission('terminals.write');
  HasDisplay := ComboDisplay.Enabled and (SelectedTerminalId <> '');
  Status := SelectedTerminalStatus;
  HasChanges := FLoaded and (CaptureState <> FInitialState);
  ButtonSave.Enabled := FLoaded and CanWrite and HasChanges and not FBusy;
  ButtonSave.Caption := 'Salvar';
  ButtonDisplayNew.Enabled := FLoaded and CanWrite and not FBusy;
  ButtonDisplayRefresh.Enabled := FLoaded and not FBusy;
  ButtonDisplayActivate.Enabled := HasDisplay and CanWrite and not FBusy;
  ButtonDisplayActivate.Caption := IfThen(Status = 'inactive', 'Ativar', 'Inativar');
  ButtonDisplayPair.Enabled := HasDisplay and CanWrite and not FBusy and (Status <> 'inactive');
  ButtonDisplayRevoke.Enabled := HasDisplay and CanWrite and not FBusy and
    ((Status = 'paired') or (Status = 'pending'));
  if not HasDisplay then
    LabelDisplayStatus.Caption := 'Nenhum terminal de exibição cadastrado. Use "Novo painel" para criar.'
  else
    LabelDisplayStatus.Caption := 'Situação: ' + StatusText(Status) + '.';
end;

procedure TPublicPanelForm.SetBusy(const ABusy: Boolean; const AMessage: string);
begin
  FBusy := ABusy;
  ShowMessage(AMessage);
  UpdateActions;
  if ABusy then Screen.Cursor := crHourGlass else Screen.Cursor := crDefault;
end;

procedure TPublicPanelForm.ShowMessage(const AText: string);
begin
  LabelMessage.Caption := AText;
end;

procedure TPublicPanelForm.EditorChanged(Sender: TObject);
begin
  if FLoaded then UpdateActions;
end;

procedure TPublicPanelForm.ComboDisplayChange(Sender: TObject);
begin
  UpdateActions;
end;

procedure TPublicPanelForm.ButtonSaveClick(Sender: TObject);
var Token, Path, Body, Error_: string; Client: TApiClient; Session_: TDesktopSession;
begin
  if (FSession = nil) or not FLoaded or FBusy then Exit;
  Body := BuildBody(Error_);
  if Error_ <> '' then
  begin
    ShowMessage(Error_);
    Exit;
  end;
  Session_ := FSession;
  Token := Session_.Token;
  Client := Session_.Client;
  Path := SettingsPath;
  SetBusy(True, 'Gravando a configuração...');
  FActionRunner.Run(
    function: TJSONValue begin Result := Client.Put(Token, Path, Body, FVersion); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      SetBusy(False, '');
      if AError <> '' then
      begin
        if AStatus = 412 then ShowMessage('Configuração alterada por outra pessoa. Recarregue antes de salvar.')
        else ShowMessage('Configuração não gravada: ' + AError);
        Exit;
      end;
      if AResult is TJSONObject then ShowSettings(TJSONObject(AResult));
      FInitialState := CaptureState;
      ShowMessage('Configuração do painel salva.');
      UpdateActions;
    end);
end;

procedure TPublicPanelForm.ButtonDisplayNewClick(Sender: TObject);
var Name, DataJson: string; Token, Path: string; Client: TApiClient; Session_: TDesktopSession;
  Data: TJSONObject;
begin
  if (FSession = nil) or FBusy or not FSession.HasPermission('terminals.write') then Exit;
  Name := 'Painel público';
  if not TRhemDialog.AskText('Novo painel', 'Nome do terminal de exibição.', Name, Name, False,
    'Criar painel', 'Nome do painel') then Exit;
  if Trim(Name) = '' then
  begin
    ShowMessage('Informe o nome do painel.');
    Exit;
  end;
  Session_ := FSession;
  Token := Session_.Token;
  Client := Session_.Client;
  Path := EstablishmentPath('table-terminals');
  Data := TJSONObject.Create;
  try
    Data.AddPair('name', Trim(Name));
    Data.AddPair('kind', 'display');
    DataJson := Data.ToJSON;
  finally
    Data.Free;
  end;
  SetBusy(True, 'Criando o terminal de exibição...');
  FActionRunner.Run(
    function: TJSONValue
    begin
      Result := Client.Post(Token, Path, DataJson);
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      SetBusy(False, '');
      if AError <> '' then
      begin
        ShowMessage('Painel não criado: ' + AError);
        Exit;
      end;
      ShowMessage('Terminal de exibição criado. Gere o código para parear a TV.');
      Load;
    end);
end;

procedure TPublicPanelForm.ButtonDisplayActivateClick(Sender: TObject);
var Id, Name, Path, DataJson: string; Version_: Integer; Active: Boolean;
  Token: string; Client: TApiClient; Session_: TDesktopSession; Data: TJSONObject;
begin
  Id := SelectedTerminalId;
  if (FSession = nil) or (Id = '') or FBusy then Exit;
  Name := SelectedTerminalName;
  Version_ := SelectedTerminalVersion;
  Active := SelectedTerminalStatus = 'inactive';
  Session_ := FSession;
  Token := Session_.Token;
  Client := Session_.Client;
  Path := EstablishmentPath('table-terminals/' + Id);
  Data := TJSONObject.Create;
  try
    Data.AddPair('name', Name);
    Data.AddPair('active', TJSONBool.Create(Active));
    DataJson := Data.ToJSON;
  finally
    Data.Free;
  end;
  SetBusy(True, 'Atualizando o terminal...');
  FActionRunner.Run(
    function: TJSONValue
    begin
      Result := Client.Put(Token, Path, DataJson, Version_);
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      SetBusy(False, '');
      if AError <> '' then
      begin
        ShowMessage('Terminal não atualizado: ' + AError);
        Exit;
      end;
      ShowMessage(IfThen(Active, 'Terminal ativado.', 'Terminal inativado.'));
      Load;
    end);
end;

procedure TPublicPanelForm.ButtonDisplayPairClick(Sender: TObject);
var Id, Name: string;
begin
  Id := SelectedTerminalId;
  if (FSession = nil) or (Id = '') or FBusy then Exit;
  Name := SelectedTerminalName;
  TPairingForm.Execute(FSession, EstablishmentPath('table-terminals'), Id, Name);
  Load;
end;

procedure TPublicPanelForm.ButtonDisplayRevokeClick(Sender: TObject);
var Id, Path: string; Token: string; Client: TApiClient; Session_: TDesktopSession;
begin
  Id := SelectedTerminalId;
  if (FSession = nil) or (Id = '') or FBusy then Exit;
  if not TRhemDialog.Confirm('Revogar credencial do painel',
    'Revogar a credencial desta TV? Ela volta à tela de pareamento na próxima leitura.',
    rdkWarning, 'Revogar', 'Cancelar') then Exit;
  Session_ := FSession;
  Token := Session_.Token;
  Client := Session_.Client;
  Path := EstablishmentPath('table-terminals/' + Id + '/revoke');
  SetBusy(True, 'Revogando a credencial...');
  FActionRunner.Run(
    function: TJSONValue begin Result := Client.PostAction(Token, Path, '{}', 0); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      SetBusy(False, '');
      if AError <> '' then
      begin
        ShowMessage('Credencial não revogada: ' + AError);
        Exit;
      end;
      ShowMessage('Credencial revogada. Gere um novo código para parear a TV.');
      Load;
    end);
end;

procedure TPublicPanelForm.ButtonDisplayRefreshClick(Sender: TObject);
begin
  Load;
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
