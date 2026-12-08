unit RhemAliceFood.Desktop.Operations.BackupController;

// Configuração, execução e histórico de backup. O serviço do servidor executa; aqui só se pede.

interface

uses
  System.SysUtils, System.JSON, RhemAliceFood.Desktop.Core.Tasks, RhemAliceFood.Desktop.Operations.Gateway;

type
  TBackupSettings = record
    Enabled, NotifyOnFailure: Boolean;
    Directory, Time, Retention: string;
    Weekly: Boolean;
    // 1 a 7.
    Weekday: Integer;
  end;

  TBackupController = class
  private
    FTasks: ITaskRunner;
    FGateway: TFunc<IOperationsGateway>;
    procedure Request(const ACall: TFunc<IOperationsGateway, TJSONObject>; const AFailed, ADone: string;
      const AStartsJob: Boolean);
    procedure ApplyState(const AState: TJSONObject);
  public
    OnStatus: TProc<string>;
    OnBusy: TProc<Boolean>;
    OnSettings: TProc<TBackupSettings>;
    OnHistory: TProc<TJSONArray>;
    // Há backup ou validação em andamento: a tela consulta periodicamente.
    OnPolling: TProc<Boolean>;
    constructor Create(const ATasks: ITaskRunner; const AGateway: TFunc<IOperationsGateway>);
    destructor Destroy; override;
    procedure Load;
    procedure Save(const ASettings: TBackupSettings);
    procedure RunNow;
    procedure Restore(const AFolder: string);
  end;

function FormatBytes(const AValue: Int64): string;
// Linhas do histórico com rótulos em português. O chamador é dono.
function BackupHistoryRows(const AHistory: TJSONArray): TJSONArray;

implementation

uses
  RhemAliceFood.Desktop.Core.Api;

function FormatBytes(const AValue: Int64): string;
begin
  if AValue < 1024 then Result := IntToStr(AValue) + ' B'
  else if AValue < 1024 * 1024 then Result := FormatFloat('#,##0.0', AValue / 1024) + ' KB'
  else if AValue < Int64(1024) * 1024 * 1024 then Result := FormatFloat('#,##0.0', AValue / 1024 / 1024) + ' MB'
  else Result := FormatFloat('#,##0.0', AValue / 1024 / 1024 / 1024) + ' GB';
end;

function BackupHistoryRows(const AHistory: TJSONArray): TJSONArray;
var
  Value: TJSONValue;
  Item: TJSONObject;
  Status, Trigger: string;
begin
  Result := TJSONArray.Create;
  for Value in AHistory do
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
      Result.AddElement(TJSONObject.Create
        .AddPair('started_at', JsonText(Item, 'started_at'))
        .AddPair('status_label', Status)
        .AddPair('trigger_label', Trigger)
        .AddPair('size_label', FormatBytes(JsonInt(Item, 'size_bytes', 0)))
        .AddPair('message', JsonText(Item, 'message'))
        .AddPair('folder', JsonText(Item, 'folder'))
        .AddPair('status', JsonText(Item, 'status')));
    end;
end;

constructor TBackupController.Create(const ATasks: ITaskRunner; const AGateway: TFunc<IOperationsGateway>);
begin
  inherited Create;
  FTasks := ATasks;
  FGateway := AGateway;
end;

destructor TBackupController.Destroy;
begin
  FTasks := nil;
  inherited;
end;

procedure TBackupController.ApplyState(const AState: TJSONObject);
var
  Value: TJSONValue;
  Item: TJSONObject;
  Settings: TBackupSettings;
  Running: Boolean;
  Rows: TJSONArray;
begin
  Value := AState.GetValue('settings');
  if Value is TJSONObject then
  begin
    Item := TJSONObject(Value);
    Settings.Enabled := JsonBool(Item, 'enabled');
    Settings.Directory := JsonText(Item, 'directory');
    Settings.Weekly := JsonText(Item, 'frequency') = 'weekly';
    Settings.Time := JsonText(Item, 'time');
    Settings.Weekday := JsonInt(Item, 'weekday', 1);
    if (Settings.Weekday < 1) or (Settings.Weekday > 7) then
      Settings.Weekday := 1;
    Settings.Retention := IntToStr(JsonInt(Item, 'retention', 14));
    Settings.NotifyOnFailure := JsonBool(Item, 'notify_on_failure');
    OnSettings(Settings);
  end;
  Running := JsonBool(AState, 'running') or JsonBool(AState, 'restore_running');
  OnPolling(Running);
  Value := AState.GetValue('restore');
  if Running then
    OnStatus('Backup em andamento; o histórico é atualizado automaticamente.')
  else if (Value is TJSONObject) and (JsonText(TJSONObject(Value), 'status') = 'ready') then
    OnStatus('Backup validado. Reinicie o serviço para aplicar a restauração.')
  else if (Value is TJSONObject) and (JsonText(TJSONObject(Value), 'status') = 'failed') then
    OnStatus('Restauração não aplicada: ' + JsonText(TJSONObject(Value), 'message'))
  else
    OnStatus('Configuração carregada.');
  if AState.GetValue('history') is TJSONArray then
  begin
    Rows := BackupHistoryRows(TJSONArray(AState.GetValue('history')));
    try
      OnHistory(Rows);
    finally
      Rows.Free;
    end;
  end;
end;

procedure TBackupController.Request(const ACall: TFunc<IOperationsGateway, TJSONObject>;
  const AFailed, ADone: string; const AStartsJob: Boolean);
var
  Gateway: IOperationsGateway;
  Call: TFunc<IOperationsGateway, TJSONObject>;
  Failed, Done: string;
  StartsJob: Boolean;
  Data: TJSONObject;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Call := ACall;
  Failed := AFailed;
  Done := ADone;
  StartsJob := AStartsJob;
  Data := nil;
  OnBusy(True);
  if not FTasks.Run(
    procedure
    begin
      Data := Call(Gateway);
    end,
    procedure(AError: string)
    begin
      try
        OnBusy(False);
        if AError <> '' then
        begin
          OnStatus(Failed + AError);
          Exit;
        end;
        if StartsJob then
          OnPolling(True);
        ApplyState(Data);
        if Done <> '' then
          OnStatus(Done);
      finally
        FreeAndNil(Data);
      end;
    end) then
    OnBusy(False);
end;

procedure TBackupController.Load;
begin
  Request(
    function(AGateway: IOperationsGateway): TJSONObject
    begin
      Result := AGateway.BackupState;
    end, 'Não foi possível carregar o backup: ', '', False);
end;

procedure TBackupController.Save(const ASettings: TBackupSettings);
var
  Retention: Integer;
  Body: TJSONObject;
  Text, Frequency: string;
begin
  if not TryStrToInt(Trim(ASettings.Retention), Retention) or (Retention < 1) then
  begin
    OnStatus('Informe a retenção em quantidade de backups (mínimo 1).');
    Exit;
  end;
  if ASettings.Weekly then
    Frequency := 'weekly'
  else
    Frequency := 'daily';
  Body := TJSONObject.Create;
  try
    Body.AddPair('enabled', TJSONBool.Create(ASettings.Enabled))
      .AddPair('directory', Trim(ASettings.Directory))
      .AddPair('frequency', Frequency)
      .AddPair('time', Trim(ASettings.Time))
      .AddPair('weekday', TJSONNumber.Create(ASettings.Weekday))
      .AddPair('retention', TJSONNumber.Create(Retention))
      .AddPair('notify_on_failure', TJSONBool.Create(ASettings.NotifyOnFailure));
    Text := Body.ToJSON;
  finally
    Body.Free;
  end;
  Request(
    function(AGateway: IOperationsGateway): TJSONObject
    begin
      Result := AGateway.SaveBackupSettings(Text);
    end, 'Não foi possível salvar: ', 'Configuração salva. O serviço aplica o agendamento sem reiniciar.', False);
end;

procedure TBackupController.RunNow;
begin
  Request(
    function(AGateway: IOperationsGateway): TJSONObject
    begin
      Result := AGateway.RunBackup;
    end, 'Não foi possível iniciar o backup: ', 'Backup iniciado. O andamento aparece no histórico.', True);
end;

procedure TBackupController.Restore(const AFolder: string);
var
  Body: TJSONObject;
  Text: string;
begin
  Body := TJSONObject.Create.AddPair('folder', AFolder);
  try
    Text := Body.ToJSON;
  finally
    Body.Free;
  end;
  Request(
    function(AGateway: IOperationsGateway): TJSONObject
    begin
      Result := AGateway.RestoreBackup(Text);
    end, 'Não foi possível preparar a restauração: ',
    'Validando o backup. Aguarde a conclusão antes de reiniciar o serviço.', True);
end;

end.
