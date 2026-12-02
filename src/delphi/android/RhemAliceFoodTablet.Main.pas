unit RhemAliceFoodTablet.Main;

// Container Android (Fase 9.8): WebView exibindo a PWA/React do RhemAlice-Food.
// O app não implementa regras, autenticação nem HTTPS: apenas abre a URL completa configurada
// pelo proprietário (http:// ou https://) e preserva a credencial de pareamento no WebView.
// A tela de configuração guarda a URL em arquivo INI privado do aplicativo.

interface

uses
  System.SysUtils, System.Classes, System.UITypes, System.IOUtils, System.IniFiles,
  FMX.Types, FMX.Controls, FMX.Forms, FMX.StdCtrls, FMX.Edit, FMX.WebBrowser,
  FMX.Controls.Presentation;

type
  TTabletForm = class(TForm)
    Toolbar: TToolBar;
    ButtonSettings: TButton;
    LabelStatus: TLabel;
    WebBrowser1: TWebBrowser;
    ConfigPanel: TPanel;
    LabelTitle: TLabel;
    LabelHint: TLabel;
    EditUrl: TEdit;
    ButtonOpen: TButton;
    LabelError: TLabel;
    procedure FormCreate(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; var KeyChar: Char; Shift: TShiftState);
    procedure ButtonSettingsClick(Sender: TObject);
    procedure ButtonOpenClick(Sender: TObject);
    procedure EditUrlKeyDown(Sender: TObject; var Key: Word; var KeyChar: Char; Shift: TShiftState);
  private
    FUrl: string;
    function SettingsFile: string;
    procedure LoadUrl;
    procedure SaveUrl(const AUrl: string);
    procedure ShowConfig;
    function ValidUrl(const AValue: string; out AUrl, AError: string): Boolean;
    procedure OpenServer(const AValue: string);
  public
  end;

var
  TabletForm: TTabletForm;

implementation

{$R *.fmx}

{$IFDEF ANDROID}
uses
  Androidapi.Helpers, Androidapi.JNI.App, Androidapi.JNI.GraphicsContentViewText;
{$ENDIF}

function TTabletForm.SettingsFile: string;
begin
  Result := TPath.Combine(TPath.GetDocumentsPath, 'rhemalice-food.ini');
end;

procedure TTabletForm.LoadUrl;
var
  Ini: TIniFile;
begin
  Ini := TIniFile.Create(SettingsFile);
  try
    FUrl := Trim(Ini.ReadString('server', 'url', ''));
  finally
    Ini.Free;
  end;
end;

procedure TTabletForm.SaveUrl(const AUrl: string);
var
  Ini: TIniFile;
begin
  Ini := TIniFile.Create(SettingsFile);
  try
    Ini.WriteString('server', 'url', AUrl);
  finally
    Ini.Free;
  end;
end;

function TTabletForm.ValidUrl(const AValue: string; out AUrl, AError: string): Boolean;
begin
  AUrl := Trim(AValue);
  AError := '';
  Result := AUrl <> '';
  if not Result then
    AError := 'Informe a URL completa do servidor.'
  else if not (AUrl.StartsWith('http://', True) or AUrl.StartsWith('https://', True)) then
  begin
    Result := False;
    AError := 'A URL deve começar com http:// ou https://.';
  end;
end;

procedure TTabletForm.ShowConfig;
begin
  ConfigPanel.Visible := True;
  ConfigPanel.BringToFront;
  EditUrl.Text := FUrl;
  LabelError.Text := '';
  LabelError.Visible := False;
  LabelStatus.Text := 'Configurar servidor';
  if EditUrl.CanFocus then
    EditUrl.SetFocus;
end;

procedure TTabletForm.OpenServer(const AValue: string);
var
  Url, Error: string;
begin
  if not ValidUrl(AValue, Url, Error) then
  begin
    ShowConfig;
    LabelError.Text := Error;
    LabelError.Visible := True;
    Exit;
  end;
  FUrl := Url;
  SaveUrl(FUrl);
  LabelError.Visible := False;
  EditUrl.Text := FUrl;
  ConfigPanel.Visible := False;
  WebBrowser1.Visible := True;
  WebBrowser1.URL := FUrl;
  LabelStatus.Text := FUrl;
end;

procedure TTabletForm.FormCreate(Sender: TObject);
begin
  LabelHint.TextSettings.WordWrap := True;
  LabelError.TextSettings.WordWrap := True;
  LabelError.TextSettings.FontColor := TAlphaColors.Red;
  LabelError.Visible := False;
  LoadUrl;
  if FUrl = '' then
    ShowConfig
  else
    OpenServer(FUrl);
  {$IFDEF ANDROID}
  try
    // Mantém a tela ligada durante o atendimento.
    TAndroidHelper.Activity.getWindow.addFlags(
      TJWindowManager_LayoutParams.JavaClass.FLAG_KEEP_SCREEN_ON);
  except
    // Sem a flag o app continua funcionando; o sistema pode apagar a tela.
  end;
  {$ENDIF}
end;

procedure TTabletForm.FormKeyDown(Sender: TObject; var Key: Word; var KeyChar: Char; Shift: TShiftState);
begin
  // Voltar nunca fecha o app: volta no histórico do WebView ou reabre a configuração.
  if Key <> vkHardwareBack then
    Exit;
  Key := 0;
  KeyChar := #0;
  if ConfigPanel.Visible then
  begin
    if FUrl <> '' then
      OpenServer(FUrl);
  end
  else if WebBrowser1.CanGoBack then
    WebBrowser1.GoBack
  else
    ShowConfig;
end;

procedure TTabletForm.ButtonSettingsClick(Sender: TObject);
begin
  if ConfigPanel.Visible then
  begin
    if FUrl <> '' then
      OpenServer(FUrl);
  end
  else
    ShowConfig;
end;

procedure TTabletForm.ButtonOpenClick(Sender: TObject);
begin
  OpenServer(EditUrl.Text);
end;

procedure TTabletForm.EditUrlKeyDown(Sender: TObject; var Key: Word; var KeyChar: Char; Shift: TShiftState);
begin
  if Key = vkReturn then
  begin
    Key := 0;
    OpenServer(EditUrl.Text);
  end;
end;

end.
