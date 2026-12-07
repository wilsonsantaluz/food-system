unit RhemAliceFood.Desktop.Operations.BackupFrame;

// Tela "Backup" (administração): diretório, agendamento diário/semanal, retenção, execução
// manual e histórico. O serviço do Windows executa o agendamento; esta tela só consulta e
// grava a configuração, sem acessar arquivos do servidor diretamente.

interface

uses
  System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Operations.BackupController, RhemAliceFood.UI.Controls,
  RhemAliceFood.UI.DataGrid, RhemAliceFood.UI.Theme;

type
  TBackupFrame = class(TFrame, IDesktopPage)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    ButtonRun: TRhemButton;
    ButtonRestore: TRhemButton;
    ButtonEmail: TRhemButton;
    ButtonRefresh: TRhemButton;
    SettingsCard: TRhemCard;
    CheckEnabled: TCheckBox;
    FieldDirectory: TRhemFormField;
    EditDirectory: TEdit;
    ButtonBrowse: TRhemButton;
    FieldFrequency: TRhemFormField;
    ComboFrequency: TComboBox;
    FieldTime: TRhemFormField;
    EditTime: TEdit;
    FieldWeekday: TRhemFormField;
    ComboWeekday: TComboBox;
    FieldRetention: TRhemFormField;
    EditRetention: TEdit;
    CheckNotifyFailure: TCheckBox;
    ButtonSave: TRhemButton;
    HistoryCard: TRhemCard;
    GridHistory: TRhemDataGrid;
    FooterCard: TRhemCard;
    LabelMessage: TLabel;
    ButtonOpenFolder: TRhemButton;
    TimerPoll: TTimer;
    procedure ButtonRefreshClick(Sender: TObject);
    procedure ButtonSaveClick(Sender: TObject);
    procedure ButtonRunClick(Sender: TObject);
    procedure ButtonRestoreClick(Sender: TObject);
    procedure ButtonEmailClick(Sender: TObject);
    procedure ButtonBrowseClick(Sender: TObject);
    procedure ButtonOpenFolderClick(Sender: TObject);
    procedure TimerPollTimer(Sender: TObject);
    procedure GridHistoryGetCellTone(Sender: TObject; ARow: TJSONObject; AColumn: TRhemGridColumn;
      var ATone: TRhemTone);
  private
    FSession: TDesktopSession;
    FController: TBackupController;
    procedure ShowSettings(const ASettings: TBackupSettings);
    procedure ShowMessage(const AText: string);
    function SelectedFolder: string;
    procedure SetBusy(const ABusy: Boolean);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure AttachSession(ASession: TDesktopSession);
    procedure SessionChanged;
  end;

implementation

{$R *.dfm}

uses
  Winapi.Windows, Winapi.ShellAPI, Vcl.FileCtrl, RhemAliceFood.UI.Dialog,
  RhemAliceFood.Desktop.Operations.EmailSettingsForm, RhemAliceFood.Desktop.Operations.Gateway,
  RhemAliceFood.Desktop.Core.Tasks;

constructor TBackupFrame.Create(AOwner: TComponent);
begin
  inherited;
  FController := TBackupController.Create(NewTaskRunner,
    function: IOperationsGateway
    begin
      Result := NewOperationsGateway(FSession);
    end);
  FController.OnStatus := procedure(AText: string) begin ShowMessage(AText); end;
  FController.OnBusy := procedure(ABusy: Boolean) begin SetBusy(ABusy); end;
  FController.OnSettings := procedure(ASettings: TBackupSettings) begin ShowSettings(ASettings); end;
  FController.OnHistory := procedure(ARows: TJSONArray) begin GridHistory.SetRows(ARows); end;
  FController.OnPolling := procedure(ARunning: Boolean) begin TimerPoll.Enabled := ARunning; end;
end;

destructor TBackupFrame.Destroy;
begin
  TimerPoll.Enabled := False;
  FreeAndNil(FController);
  inherited;
end;

procedure TBackupFrame.AttachSession(ASession: TDesktopSession);
begin
  FSession := ASession;
end;

procedure TBackupFrame.SessionChanged;
begin
  if NewOperationsGateway(FSession) = nil then
  begin
    GridHistory.ClearRows;
    ShowMessage('Entre no sistema para configurar o backup.');
    Exit;
  end;
  FController.Load;
end;

procedure TBackupFrame.ShowMessage(const AText: string);
begin
  LabelMessage.Caption := AText;
end;

procedure TBackupFrame.SetBusy(const ABusy: Boolean);
begin
  ButtonRun.Enabled := not ABusy;
  ButtonRestore.Enabled := not ABusy;
  ButtonEmail.Enabled := not ABusy;
  ButtonSave.Enabled := not ABusy;
  ButtonRefresh.Enabled := not ABusy;
  if ABusy then Screen.Cursor := crHourGlass else Screen.Cursor := crDefault;
end;

procedure TBackupFrame.ShowSettings(const ASettings: TBackupSettings);
begin
  CheckEnabled.Checked := ASettings.Enabled;
  EditDirectory.Text := ASettings.Directory;
  ComboFrequency.ItemIndex := Ord(ASettings.Weekly);
  EditTime.Text := ASettings.Time;
  ComboWeekday.ItemIndex := ASettings.Weekday - 1;
  EditRetention.Text := ASettings.Retention;
  CheckNotifyFailure.Checked := ASettings.NotifyOnFailure;
end;

function TBackupFrame.SelectedFolder: string;
var
  Row: TJSONObject;
begin
  Result := '';
  if Length(GridHistory.SelectedRows) > 0 then
  begin
    Row := GridHistory.SelectedRows[0];
    Result := JsonText(Row, 'folder');
  end;
  if Result = '' then Result := Trim(EditDirectory.Text);
end;

procedure TBackupFrame.ButtonRefreshClick(Sender: TObject);
begin
  FController.Load;
end;

procedure TBackupFrame.ButtonSaveClick(Sender: TObject);
var
  Settings: TBackupSettings;
begin
  Settings.Enabled := CheckEnabled.Checked;
  Settings.Directory := EditDirectory.Text;
  Settings.Weekly := ComboFrequency.ItemIndex = 1;
  Settings.Time := EditTime.Text;
  Settings.Weekday := ComboWeekday.ItemIndex + 1;
  Settings.Retention := EditRetention.Text;
  Settings.NotifyOnFailure := CheckNotifyFailure.Checked;
  FController.Save(Settings);
end;

procedure TBackupFrame.ButtonRunClick(Sender: TObject);
begin
  if TRhemDialog.Confirm('Fazer backup agora',
    'Iniciar um backup completo do banco, imagens, configuração e segredos?', rdkQuestion,
    'Iniciar backup', 'Cancelar') then
    FController.RunNow;
end;

procedure TBackupFrame.ButtonRestoreClick(Sender: TObject);
var
  Folder: string;
begin
  Folder := SelectedFolder;
  if Folder = '' then
  begin
    ShowMessage('Selecione um backup no histórico para restaurar.');
    Exit;
  end;
  if TRhemDialog.Confirm('Restaurar backup',
    'Validar e preparar a restauração de:' + sLineBreak + Folder + sLineBreak + sLineBreak +
    'O banco atual será preservado e substituído somente no próximo reinício do serviço.',
    rdkWarning, 'Preparar restauração', 'Cancelar') then
    FController.Restore(Folder);
end;

procedure TBackupFrame.TimerPollTimer(Sender: TObject);
begin
  FController.Load;
end;

procedure TBackupFrame.ButtonEmailClick(Sender: TObject);
begin
  if FSession = nil then Exit;
  TEmailSettingsForm.Execute(FSession);
end;

procedure TBackupFrame.ButtonBrowseClick(Sender: TObject);
var
  Directory: string;
begin
  Directory := Trim(EditDirectory.Text);
  if Directory = '' then Directory := ExtractFileDir(ParamStr(0));
  if SelectDirectory('Diretório dos backups', '', Directory) then
    EditDirectory.Text := Directory;
end;

procedure TBackupFrame.ButtonOpenFolderClick(Sender: TObject);
var
  Folder: string;
begin
  Folder := SelectedFolder;
  if Folder = '' then
  begin
    ShowMessage('Nenhuma pasta de backup selecionada.');
    Exit;
  end;
  ShellExecute(0, 'open', PChar(Folder), nil, nil, SW_SHOWNORMAL);
end;

procedure TBackupFrame.GridHistoryGetCellTone(Sender: TObject; ARow: TJSONObject;
  AColumn: TRhemGridColumn; var ATone: TRhemTone);
var
  Status: string;
begin
  Status := JsonText(ARow, 'status');
  if Status = 'success' then ATone := rtSuccess
  else if Status = 'running' then ATone := rtWarning
  else if Status = 'failed' then ATone := rtDanger
  else ATone := rtNeutral;
end;

end.
