unit RhemAliceFood.Desktop.Operations.BackupFrame;

// Tela "Backup" (administração): diretório, agendamento diário/semanal, retenção, execução
// manual e histórico. O serviço do Windows executa o agendamento; esta tela só consulta e
// grava a configuração, sem acessar arquivos do servidor diretamente.

interface

uses
  System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.UI.Controls, RhemAliceFood.UI.DataGrid, RhemAliceFood.UI.Theme;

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
    FRunner: TApiRunner;
    FHistory: TJSONArray;
    function Path: string;
    procedure Load;
    procedure ShowState(const AState: TJSONObject);
    procedure FillSettings(const ASettings: TJSONObject);
    procedure ShowHistory(const AHistory: TJSONArray);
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
  Winapi.Windows, Winapi.ShellAPI, System.StrUtils, Vcl.FileCtrl, RhemAliceFood.UI.Dialog,
  RhemAliceFood.Desktop.Operations.EmailSettingsForm;

function FormatBytes(const AValue: Int64): string;
begin
  if AValue < 1024 then Result := IntToStr(AValue) + ' B'
  else if AValue < 1024 * 1024 then Result := FormatFloat('#,##0.0', AValue / 1024) + ' KB'
  else if AValue < Int64(1024) * 1024 * 1024 then Result := FormatFloat('#,##0.0', AValue / 1024 / 1024) + ' MB'
  else Result := FormatFloat('#,##0.0', AValue / 1024 / 1024 / 1024) + ' GB';
end;

constructor TBackupFrame.Create(AOwner: TComponent);
begin
  inherited;
  FRunner := TApiRunner.Create(Self);
  FHistory := TJSONArray.Create;
end;

destructor TBackupFrame.Destroy;
begin
  TimerPoll.Enabled := False;
  FHistory.Free;
  inherited;
end;

procedure TBackupFrame.AttachSession(ASession: TDesktopSession);
begin
  FSession := ASession;
end;

function TBackupFrame.Path: string;
begin
  if (FSession = nil) or (FSession.Token = '') or (FSession.EstablishmentId = '') then Exit('');
  Result := '/v1/establishments/' + FSession.EstablishmentId + '/backup';
end;

procedure TBackupFrame.SessionChanged;
begin
  if Path = '' then
  begin
    GridHistory.ClearRows;
    ShowMessage('Entre no sistema para configurar o backup.');
    Exit;
  end;
  Load;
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

procedure TBackupFrame.Load;
var
  Token, Url: string;
  Client: TApiClient;
begin
  Url := Path;
  if Url = '' then Exit;
  Token := FSession.Token;
  Client := FSession.Client;
  SetBusy(True);
  ShowMessage('Consultando a configuração de backup...');
  FRunner.Run(
    function: TJSONValue begin Result := Client.Get(Token, Url); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      SetBusy(False);
      if AError <> '' then
      begin
        ShowMessage('Não foi possível carregar o backup: ' + AError);
        Exit;
      end;
      if AResult is TJSONObject then
      begin
        ShowState(TJSONObject(AResult));
      end;
    end);
end;

procedure TBackupFrame.FillSettings(const ASettings: TJSONObject);
var
  I: Integer;
begin
  CheckEnabled.Checked := JsonBool(ASettings, 'enabled');
  EditDirectory.Text := JsonText(ASettings, 'directory');
  if JsonText(ASettings, 'frequency') = 'weekly' then ComboFrequency.ItemIndex := 1
  else ComboFrequency.ItemIndex := 0;
  EditTime.Text := JsonText(ASettings, 'time');
  I := JsonInt(ASettings, 'weekday', 1);
  if (I < 1) or (I > 7) then I := 1;
  ComboWeekday.ItemIndex := I - 1;
  EditRetention.Text := IntToStr(JsonInt(ASettings, 'retention', 14));
  CheckNotifyFailure.Checked := JsonBool(ASettings, 'notify_on_failure');
end;

procedure TBackupFrame.ShowState(const AState: TJSONObject);
var
  Value: TJSONValue;
  Running: Boolean;
begin
  Value := AState.GetValue('settings');
  if Value is TJSONObject then FillSettings(TJSONObject(Value));
  Running := JsonBool(AState, 'running') or JsonBool(AState, 'restore_running');
  TimerPoll.Enabled := Running;
  Value := AState.GetValue('restore');
  if Value is TJSONObject then
    if JsonText(TJSONObject(Value), 'status') = 'ready' then
      ShowMessage('Backup validado. Reinicie o serviço para aplicar a restauração.')
    else if JsonText(TJSONObject(Value), 'status') = 'failed' then
      ShowMessage('Restauração não aplicada: ' + JsonText(TJSONObject(Value), 'message'))
    else if JsonText(TJSONObject(Value), 'status') = 'validating' then
      ShowMessage('Validando o backup selecionado...');
  if Running then
    ShowMessage('Backup em andamento; o histórico é atualizado automaticamente.')
  else if ButtonRun.Enabled then
    ShowMessage('Configuração carregada.');
  Value := AState.GetValue('history');
  if Value is TJSONArray then ShowHistory(TJSONArray(Value));
end;

procedure TBackupFrame.ShowHistory(const AHistory: TJSONArray);
var
  Rows: TJSONArray;
  Value: TJSONValue;
  Item, Row: TJSONObject;
  Status, Trigger, Folder, Message_: string;
  Size: Int64;
begin
  FHistory.Free;
  FHistory := TJSONArray(AHistory.Clone);
  Rows := TJSONArray.Create;
  try
    for Value in FHistory do
      if Value is TJSONObject then
      begin
        Item := TJSONObject(Value);
        Status := JsonText(Item, 'status');
        if Status = 'success' then Status := 'Concluído'
        else if Status = 'running' then Status := 'Em andamento'
        else if Status = 'failed' then Status := 'Falhou'
        else Status := 'Desconhecido';
        Trigger := JsonText(Item, 'trigger');
        if Trigger = 'manual' then Trigger := 'Manual'
        else if Trigger = 'scheduled' then Trigger := 'Agendado'
        else Trigger := 'Outro';
        Folder := JsonText(Item, 'folder');
        Message_ := JsonText(Item, 'message');
        Size := JsonInt(Item, 'size_bytes', 0);
        Row := TJSONObject.Create;
        Row.AddPair('started_at', JsonText(Item, 'started_at'));
        Row.AddPair('status_label', Status);
        Row.AddPair('trigger_label', Trigger);
        Row.AddPair('size_label', FormatBytes(Size));
        Row.AddPair('message', Message_);
        Row.AddPair('folder', Folder);
        Row.AddPair('status', JsonText(Item, 'status'));
        Rows.AddElement(Row);
      end;
    GridHistory.SetRows(Rows);
  finally
    Rows.Free;
  end;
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
  Load;
end;

procedure TBackupFrame.ButtonSaveClick(Sender: TObject);
var
  Body: TJSONObject;
  Token, Url: string;
  Client: TApiClient;
  Weekday, Retention: Integer;
begin
  Url := Path;
  if Url = '' then Exit;
  if not TryStrToInt(Trim(EditRetention.Text), Retention) or (Retention < 1) then
  begin
    ShowMessage('Informe a retenção em quantidade de backups (mínimo 1).');
    Exit;
  end;
  Weekday := ComboWeekday.ItemIndex + 1;
  Body := TJSONObject.Create;
  try
    Body.AddPair('enabled', TJSONBool.Create(CheckEnabled.Checked));
    Body.AddPair('directory', Trim(EditDirectory.Text));
    Body.AddPair('frequency', IfThen(ComboFrequency.ItemIndex = 1, 'weekly', 'daily'));
    Body.AddPair('time', Trim(EditTime.Text));
    Body.AddPair('weekday', TJSONNumber.Create(Weekday));
    Body.AddPair('retention', TJSONNumber.Create(Retention));
    Body.AddPair('notify_on_failure', TJSONBool.Create(CheckNotifyFailure.Checked));
    Token := FSession.Token;
    Client := FSession.Client;
    SetBusy(True);
    FRunner.Run(
      function: TJSONValue begin Result := Client.PutUpsert(Token, Url + '/settings', Body.ToJSON, 0); end,
      procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
      begin
        SetBusy(False);
        if AError <> '' then ShowMessage('Não foi possível salvar: ' + AError)
        else
        begin
          ShowMessage('Configuração salva. O serviço aplica o agendamento sem reiniciar.');
          if AResult is TJSONObject then ShowState(TJSONObject(AResult));
        end;
      end);
  finally
    Body.Free;
  end;
end;

procedure TBackupFrame.ButtonRunClick(Sender: TObject);
var
  Token, Url: string;
  Client: TApiClient;
begin
  Url := Path;
  if Url = '' then Exit;
  if not TRhemDialog.Confirm('Fazer backup agora',
    'Iniciar um backup completo do banco, imagens, configuração e segredos?', rdkQuestion,
    'Iniciar backup', 'Cancelar') then Exit;
  Token := FSession.Token;
  Client := FSession.Client;
  SetBusy(True);
  FRunner.Run(
    function: TJSONValue begin Result := Client.Post(Token, Url + '/run', '{}'); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      SetBusy(False);
      if AError <> '' then ShowMessage('Não foi possível iniciar o backup: ' + AError)
      else
      begin
        ShowMessage('Backup iniciado. O andamento aparece no histórico.');
        TimerPoll.Enabled := True;
        if AResult is TJSONObject then ShowState(TJSONObject(AResult));
      end;
    end);
end;

procedure TBackupFrame.ButtonRestoreClick(Sender: TObject);
var
  Folder: string;
  Body: TJSONObject;
  Token, Url: string;
  Client: TApiClient;
begin
  Url := Path;
  if Url = '' then Exit;
  Folder := SelectedFolder;
  if Folder = '' then
  begin
    ShowMessage('Selecione um backup no histórico para restaurar.');
    Exit;
  end;
  if not TRhemDialog.Confirm('Restaurar backup',
    'Validar e preparar a restauração de:' + sLineBreak + Folder + sLineBreak + sLineBreak +
    'O banco atual será preservado e substituído somente no próximo reinício do serviço.',
    rdkWarning, 'Preparar restauração', 'Cancelar') then Exit;
  Body := TJSONObject.Create;
  try
    Body.AddPair('folder', Folder);
    Token := FSession.Token;
    Client := FSession.Client;
    SetBusy(True);
    FRunner.Run(
      function: TJSONValue begin Result := Client.Post(Token, Url + '/restore', Body.ToJSON); end,
      procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
      begin
        SetBusy(False);
        if AError <> '' then ShowMessage('Não foi possível preparar a restauração: ' + AError)
        else
        begin
          ShowMessage('Validando o backup. Aguarde a conclusão antes de reiniciar o serviço.');
          TimerPoll.Enabled := True;
          if AResult is TJSONObject then ShowState(TJSONObject(AResult));
        end;
      end);
  finally
    Body.Free;
  end;
end;

procedure TBackupFrame.TimerPollTimer(Sender: TObject);
begin
  if Path <> '' then Load;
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
