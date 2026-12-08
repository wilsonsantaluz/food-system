unit RhemAliceFood.Infrastructure.Backup.LocalBackup;

// Backup local consistente do Firebird (gbak) + arquivos externos (imagens, segredos e
// configuração). A configuração e o histórico ficam em JSON no diretório de dados; o
// agendamento roda na thread do servidor/serviço, independente do Desktop.
//
// O backup NUNCA copia o .fdb em uso: gbak gera uma cópia lógica consistente. O diretório
// escolhido deve ser protegido pelo administrador (contém segredos/configuração).

interface

uses
  RhemAliceFood.Application.Operations.Ports,
  System.SysUtils, System.Classes, System.JSON, System.SyncObjs;

type
  TBackupContext = record
    DataDirectory: string;
    DatabasePath: string;
    ConfigFile: string;
    FirebirdDirectory: string;
  end;


  TLocalBackup = class
  public
    class function LoadSettings: TBackupSettings; static;
    class procedure SaveSettings(const ASettings: TBackupSettings); static;
    class function DefaultDirectory: string; static;
    class function ValidateSettings(const ASettings: TBackupSettings; out AError: string): Boolean; static;
    class function StateJson: TJSONObject; static;
    // Inicia em segundo plano; False quando já existe um backup em andamento.
    class function StartBackup(const ATrigger: string; out AError: string): Boolean; static;
    class function Running: Boolean; static;
    class procedure StartScheduler; static;
    // Restauração em duas etapas: valida em segundo plano, grava um pedido e o servidor aplica
    // antes de abrir o banco no próximo início (o banco em uso nunca é substituído ao vivo).
    class function StartRestore(const AFolder: string; out AError: string): Boolean; static;
    class function RestoreRunning: Boolean; static;
    class function RestoreStateJson: TJSONObject; static;
    class function ApplyPendingRestore(const ADataDirectory, ADatabasePath, AConfigFile: string;
      out AError: string): Boolean; static;
  end;

var
  // Definido pelo Composition Root antes de StartScheduler.
  BackupContext: TBackupContext;

implementation

uses
  System.IOUtils, System.DateUtils, System.StrUtils, System.Generics.Collections, Winapi.Windows;

const
  SettingsFileName = 'backup-settings.json';
  HistoryFileName = 'backup-history.json';
  FolderPrefix = 'RhemAliceFood-';
  MaxHistory = 200;

var
  GLock: TCriticalSection;
  FWorker: TThread;
  FRestoreWorker: TThread;
  FScheduler: TThread;
  FStopEvent: TEvent;

// version.txt ao lado do executável (vazio em build sem o arquivo).
function InstalledVersion: string;
var
  FileName: string;
begin
  FileName := ExtractFilePath(ParamStr(0)) + 'version.txt';
  Result := '';
  if TFile.Exists(FileName) then
    Result := Trim(TFile.ReadAllText(FileName));
end;

function NowText: string;
begin
  Result := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"',
    TTimeZone.Local.ToUniversalTime(Now));
end;

function StampText: string;
begin
  Result := FormatDateTime('yyyy-mm-dd_HH-nn-ss', Now);
end;

function NewId: string;
var
  Guid: TGUID;
begin
  CreateGUID(Guid);
  Result := GUIDToString(Guid);
  Result := StringReplace(Result, '{', '', [rfReplaceAll]);
  Result := StringReplace(Result, '}', '', [rfReplaceAll]);
  Result := LowerCase(Result);
end;

function FilePath(const AName: string): string;
begin
  Result := TPath.Combine(BackupContext.DataDirectory, AName);
end;

function JsonText(const AObject: TJSONObject; const AName: string): string;
var
  Value: TJSONValue;
begin
  Result := '';
  if AObject = nil then Exit;
  Value := AObject.GetValue(AName);
  if Value is TJSONString then Result := Value.Value;
end;

function JsonInt(const AObject: TJSONObject; const AName: string; const ADefault: Integer): Integer;
var
  Value: TJSONValue;
begin
  Result := ADefault;
  if AObject = nil then Exit;
  Value := AObject.GetValue(AName);
  if Value is TJSONNumber then Result := TJSONNumber(Value).AsInt;
end;

function JsonBool(const AObject: TJSONObject; const AName: string): Boolean;
var
  Value: TJSONValue;
begin
  Result := False;
  if AObject = nil then Exit;
  Value := AObject.GetValue(AName);
  if Value is TJSONBool then Result := TJSONBool(Value).AsBoolean;
end;

procedure WriteAtomic(const APath, AContent: string);
var
  Temp: string;
begin
  TDirectory.CreateDirectory(ExtractFileDir(APath));
  Temp := APath + '.tmp';
  TFile.WriteAllText(Temp, AContent, TEncoding.UTF8);
  if TFile.Exists(APath) then TFile.Delete(APath);
  TFile.Move(Temp, APath);
end;

function ReadArrayFile(const APath: string): TJSONArray;
var
  Value: TJSONValue;
begin
  Result := TJSONArray.Create;
  if not TFile.Exists(APath) then Exit;
  try
    Value := TJSONObject.ParseJSONValue(TFile.ReadAllText(APath, TEncoding.UTF8));
    if Value is TJSONArray then
    begin
      Result.Free;
      Result := TJSONArray(Value);
    end
    else
      Value.Free;
  except
    // Histórico corrompido não impede um novo backup.
  end;
end;

function LoadHistory: TJSONArray;
begin
  Result := ReadArrayFile(FilePath(HistoryFileName));
end;

procedure SaveHistory(const AHistory: TJSONArray);
begin
  WriteAtomic(FilePath(HistoryFileName), AHistory.ToJSON);
end;

function FindEntry(const AHistory: TJSONArray; const AId: string): TJSONObject;
var
  I: Integer;
begin
  Result := nil;
  for I := 0 to AHistory.Count - 1 do
    if (AHistory.Items[I] is TJSONObject) and
      SameText(JsonText(TJSONObject(AHistory.Items[I]), 'id'), AId) then
      Exit(TJSONObject(AHistory.Items[I]));
end;

procedure AddEntry(const AStatus, ATrigger, AFolder, AMessage: string; ASize: Int64;
  out AId: string);
var
  History: TJSONArray;
  Obj: TJSONObject;
begin
  AId := NewId;
  History := LoadHistory;
  try
    Obj := TJSONObject.Create;
    Obj.AddPair('id', AId);
    Obj.AddPair('trigger', ATrigger);
    Obj.AddPair('status', AStatus);
    Obj.AddPair('started_at', NowText);
    Obj.AddPair('finished_at', TJSONNull.Create);
    Obj.AddPair('folder', AFolder);
    Obj.AddPair('size_bytes', TJSONNumber.Create(ASize));
    Obj.AddPair('message', AMessage);
    History.AddElement(Obj);
    // Mantém o arquivo pequeno; o mais novo fica no fim.
    while History.Count > MaxHistory do
      History.Remove(0).Free;
    SaveHistory(History);
  finally
    History.Free;
  end;
end;

procedure FinishEntry(const AId, AStatus, AMessage, AFolder: string; ASize: Int64);
var
  History: TJSONArray;
  Entry: TJSONObject;
begin
  History := LoadHistory;
  try
    Entry := FindEntry(History, AId);
    if Entry = nil then Exit;
    Entry.RemovePair('status').Free;
    Entry.AddPair('status', AStatus);
    Entry.RemovePair('finished_at').Free;
    Entry.AddPair('finished_at', NowText);
    Entry.RemovePair('message').Free;
    Entry.AddPair('message', AMessage);
    if AFolder <> '' then
    begin
      Entry.RemovePair('folder').Free;
      Entry.AddPair('folder', AFolder);
    end;
    if ASize >= 0 then
    begin
      Entry.RemovePair('size_bytes').Free;
      Entry.AddPair('size_bytes', TJSONNumber.Create(ASize));
    end;
    SaveHistory(History);
  finally
    History.Free;
  end;
end;

function GbakPath: string;
var
  Directory: string;
begin
  Directory := BackupContext.FirebirdDirectory;
  if Directory = '' then
    Directory := TPath.Combine(ExtractFilePath(ParamStr(0)), 'firebird');
  Result := TPath.Combine(Directory, 'gbak.exe');
end;

function RunGbak(const ADatabase, ATarget: string; out AError: string): Boolean;
var
  CommandLine, WorkDir: string;
  Startup: TStartupInfo;
  Process: TProcessInformation;
  ExitCode: DWORD;
begin
  Result := False;
  AError := '';
  WorkDir := ExtractFileDir(GbakPath);
  if not TFile.Exists(GbakPath) then
  begin
    AError := 'gbak.exe não encontrado em ' + WorkDir;
    Exit;
  end;
  CommandLine := '"' + GbakPath + '" -b -g -user SYSDBA "' + ADatabase + '" "' + ATarget + '"';
  FillChar(Startup, SizeOf(Startup), 0);
  Startup.cb := SizeOf(Startup);
  Startup.dwFlags := STARTF_USESHOWWINDOW;
  Startup.wShowWindow := SW_HIDE;
  if not CreateProcess(nil, PChar(CommandLine), nil, nil, False, CREATE_NO_WINDOW, nil,
    PChar(WorkDir), Startup, Process) then
  begin
    AError := SysErrorMessage(GetLastError);
    Exit;
  end;
  try
    if WaitForSingleObject(Process.hProcess, 30 * 60 * 1000) = WAIT_TIMEOUT then
    begin
      TerminateProcess(Process.hProcess, 1);
      AError := 'gbak excedeu 30 minutos.';
      Exit;
    end;
    GetExitCodeProcess(Process.hProcess, ExitCode);
    if ExitCode <> 0 then
    begin
      AError := Format('gbak terminou com o código %d.', [ExitCode]);
      Exit;
    end;
    Result := TFile.Exists(ATarget);
    if not Result then AError := 'gbak não gerou o arquivo de backup.';
  finally
    CloseHandle(Process.hThread);
    CloseHandle(Process.hProcess);
  end;
end;

function DirectorySize(const ADirectory: string): Int64;
var
  FileName: string;
begin
  Result := 0;
  if not TDirectory.Exists(ADirectory) then Exit;
  for FileName in TDirectory.GetFiles(ADirectory, '*', TSearchOption.soAllDirectories) do
    try
      Result := Result + TFile.GetSize(FileName);
    except
      // Arquivo removido durante a cópia: o tamanho é apenas informativo.
    end;
end;

procedure CopyTree(const ASource, ADestination: string);
var
  FileName, Relative, Target: string;
begin
  if not TDirectory.Exists(ASource) then Exit;
  TDirectory.CreateDirectory(ADestination);
  for FileName in TDirectory.GetFiles(ASource, '*', TSearchOption.soAllDirectories) do
  begin
    Relative := FileName.Substring(Length(ASource));
    if Relative.StartsWith(PathDelim) then Relative := Relative.Substring(1);
    Target := TPath.Combine(ADestination, Relative);
    TDirectory.CreateDirectory(ExtractFileDir(Target));
    TFile.Copy(FileName, Target, True);
  end;
end;

procedure ApplyRetention(const ADirectory: string; ARetention: Integer);
var
  Directories: TArray<string>;
  I: Integer;
begin
  if ARetention < 1 then Exit;
  Directories := TDirectory.GetDirectories(ADirectory, FolderPrefix + '*');
  TArray.Sort<string>(Directories);
  I := 0;
  while Length(Directories) - I > ARetention do
  begin
    try
      TDirectory.Delete(Directories[I], True);
    except
      // Um backup em uso/aberto não pode ser removido; mantém para a próxima execução.
    end;
    Inc(I);
  end;
end;

procedure ExecuteBackup(const ATrigger: string);
var
  Settings: TBackupSettings;
  EntryId, Folder, Error, InfoFile: string;
  TargetDb, Images, Secrets: string;
  Info: TJSONObject;
  Total: Int64;
begin
  Settings := TLocalBackup.LoadSettings;
  Folder := '';
  AddEntry('running', ATrigger, '', '', -1, EntryId);
  try
    TDirectory.CreateDirectory(Settings.Directory);
    Folder := TPath.Combine(Settings.Directory, FolderPrefix + StampText);
    if TDirectory.Exists(Folder) then Folder := Folder + '-' + Copy(EntryId, 1, 6);
    TDirectory.CreateDirectory(Folder);
    TargetDb := TPath.Combine(Folder, 'database.fbk');
    if not RunGbak(BackupContext.DatabasePath, TargetDb, Error) then
      raise Exception.Create(Error);

    Images := TPath.Combine(BackupContext.DataDirectory, 'images');
    CopyTree(Images, TPath.Combine(Folder, 'images'));
    Secrets := TPath.Combine(BackupContext.DataDirectory, 'secrets');
    CopyTree(Secrets, TPath.Combine(Folder, 'secrets'));
    if (BackupContext.ConfigFile <> '') and TFile.Exists(BackupContext.ConfigFile) then
      TFile.Copy(BackupContext.ConfigFile, TPath.Combine(Folder, ExtractFileName(BackupContext.ConfigFile)), True);

    InfoFile := TPath.Combine(Folder, 'backup-info.json');
    Info := TJSONObject.Create;
    try
      Info.AddPair('format', 'rhemalice-food-backup-1');
      Info.AddPair('created_at', NowText);
      Info.AddPair('trigger', ATrigger);
      Info.AddPair('database', ExtractFileName(BackupContext.DatabasePath));
      Info.AddPair('version', InstalledVersion);
      WriteAtomic(InfoFile, Info.ToJSON);
    finally
      Info.Free;
    end;

    Total := DirectorySize(Folder);
    FinishEntry(EntryId, 'success', 'Backup concluído.', Folder, Total);
    ApplyRetention(Settings.Directory, Settings.Retention);
  except
    on E: Exception do
    begin
      FinishEntry(EntryId, 'failed', E.Message, Folder, -1);
    end;
  end;
end;

type
  TBackupThread = class(TThread)
  private
    FTrigger: string;
  protected
    procedure Execute; override;
  public
    constructor Create(const ATrigger: string);
  end;

constructor TBackupThread.Create(const ATrigger: string);
begin
  FTrigger := ATrigger;
  inherited Create(True);
  FreeOnTerminate := True;
end;

procedure TBackupThread.Execute;
begin
  try
    ExecuteBackup(FTrigger);
  finally
    GLock.Enter;
    try
      FWorker := nil;
    finally
      GLock.Leave;
    end;
  end;
end;

function SettingsPath: string;
begin
  Result := FilePath(SettingsFileName);
end;

class function TLocalBackup.DefaultDirectory: string;
begin
  Result := TPath.Combine(BackupContext.DataDirectory, 'backups');
end;

class function TLocalBackup.LoadSettings: TBackupSettings;
var
  Value: TJSONValue;
  Obj: TJSONObject;
begin
  Result.Enabled := False;
  Result.Directory := DefaultDirectory;
  Result.Frequency := 'daily';
  Result.Time := '02:00';
  Result.Weekday := 1;
  Result.Retention := 14;
  Result.NotifyOnFailure := True;
  if not TFile.Exists(SettingsPath) then Exit;
  try
    Value := TJSONObject.ParseJSONValue(TFile.ReadAllText(SettingsPath, TEncoding.UTF8));
    try
      if Value is TJSONObject then
      begin
        Obj := TJSONObject(Value);
        Result.Enabled := JsonBool(Obj, 'enabled');
        if JsonText(Obj, 'directory') <> '' then Result.Directory := JsonText(Obj, 'directory');
        if JsonText(Obj, 'frequency') <> '' then Result.Frequency := JsonText(Obj, 'frequency');
        if JsonText(Obj, 'time') <> '' then Result.Time := JsonText(Obj, 'time');
        Result.Weekday := JsonInt(Obj, 'weekday', 1);
        Result.Retention := JsonInt(Obj, 'retention', 14);
        Result.NotifyOnFailure := JsonBool(Obj, 'notify_on_failure');
      end;
    finally
      Value.Free;
    end;
  except
    // Configuração ilegível volta aos padrões; o backup manual continua disponível.
  end;
  if not Result.Enabled and not TFile.Exists(SettingsPath) then Result.Directory := DefaultDirectory;
end;

class procedure TLocalBackup.SaveSettings(const ASettings: TBackupSettings);
var
  Obj: TJSONObject;
begin
  TDirectory.CreateDirectory(BackupContext.DataDirectory);
  Obj := TJSONObject.Create;
  try
    Obj.AddPair('enabled', TJSONBool.Create(ASettings.Enabled));
    Obj.AddPair('directory', ASettings.Directory);
    Obj.AddPair('frequency', ASettings.Frequency);
    Obj.AddPair('time', ASettings.Time);
    Obj.AddPair('weekday', TJSONNumber.Create(ASettings.Weekday));
    Obj.AddPair('retention', TJSONNumber.Create(ASettings.Retention));
    Obj.AddPair('notify_on_failure', TJSONBool.Create(ASettings.NotifyOnFailure));
    WriteAtomic(SettingsPath, Obj.ToJSON);
  finally
    Obj.Free;
  end;
end;

class function TLocalBackup.ValidateSettings(const ASettings: TBackupSettings; out AError: string): Boolean;
var
  Hours, Minutes: Integer;
begin
  AError := '';
  Result := False;
  if ASettings.Directory.Trim = '' then
  begin
    AError := 'Informe o diretório dos backups.';
    Exit;
  end;
  if not TPath.IsPathRooted(ASettings.Directory) then
  begin
    AError := 'O diretório dos backups deve ser um caminho absoluto.';
    Exit;
  end;
  if (ASettings.Frequency <> 'daily') and (ASettings.Frequency <> 'weekly') then
  begin
    AError := 'Frequência inválida.';
    Exit;
  end;
  if not TryStrToInt(Copy(ASettings.Time, 1, 2), Hours) or
     not TryStrToInt(Copy(ASettings.Time, 4, 2), Minutes) or
     (Length(ASettings.Time) <> 5) or (ASettings.Time[3] <> ':') or
     (Hours < 0) or (Hours > 23) or (Minutes < 0) or (Minutes > 59) then
  begin
    AError := 'Horário inválido; use HH:MM.';
    Exit;
  end;
  if (ASettings.Weekday < 1) or (ASettings.Weekday > 7) then
  begin
    AError := 'Dia da semana inválido.';
    Exit;
  end;
  if (ASettings.Retention < 1) or (ASettings.Retention > 3650) then
  begin
    AError := 'Retenção deve ficar entre 1 e 3650 backups.';
    Exit;
  end;
  Result := True;
end;

class function TLocalBackup.Running: Boolean;
begin
  GLock.Enter;
  try
    Result := FWorker <> nil;
  finally
    GLock.Leave;
  end;
end;

class function TLocalBackup.StartBackup(const ATrigger: string; out AError: string): Boolean;
var
  Settings: TBackupSettings;
begin
  AError := '';
  Settings := LoadSettings;
  if not TLocalBackup.ValidateSettings(Settings, AError) then Exit(False);
  GLock.Enter;
  try
    if FWorker <> nil then
    begin
      AError := 'Já existe um backup em andamento.';
      Exit(False);
    end;
    FWorker := TBackupThread.Create(ATrigger);
    FWorker.Start;
    Result := True;
  finally
    GLock.Leave;
  end;
end;

class function TLocalBackup.StateJson: TJSONObject;
var
  History, ResultHistory: TJSONArray;
  Obj: TJSONObject;
  I: Integer;
begin
  Result := TJSONObject.Create;
  Obj := TJSONObject.Create;
  try
    with LoadSettings do
    begin
      Obj.AddPair('enabled', TJSONBool.Create(Enabled));
      Obj.AddPair('directory', Directory);
      Obj.AddPair('frequency', Frequency);
      Obj.AddPair('time', Time);
      Obj.AddPair('weekday', TJSONNumber.Create(Weekday));
      Obj.AddPair('retention', TJSONNumber.Create(Retention));
      Obj.AddPair('notify_on_failure', TJSONBool.Create(NotifyOnFailure));
    end;
    Result.AddPair('settings', Obj);
  except
    Obj.Free;
    raise;
  end;
  Result.AddPair('running', TJSONBool.Create(Running));
  Result.AddPair('restore_running', TJSONBool.Create(RestoreRunning));
  Result.AddPair('restore', RestoreStateJson);
  Result.AddPair('default_directory', DefaultDirectory);
  History := LoadHistory;
  try
    ResultHistory := TJSONArray.Create;
    // Mais recente primeiro para a tela.
    for I := History.Count - 1 downto 0 do
      ResultHistory.AddElement(TJSONValue(History.Items[I].Clone));
    Result.AddPair('history', ResultHistory);
  finally
    History.Free;
  end;
end;

function IsDue(const ASettings: TBackupSettings; out ADateKey: string): Boolean;
var
  Y, M, D, H, Min, Sec, MSec: Word;
  TargetHour, TargetMinute, IsoDay: Integer;
  NowLocal: TDateTime;
begin
  Result := False;
  if not ASettings.Enabled then Exit;
  NowLocal := Now;
  DecodeDate(NowLocal, Y, M, D);
  DecodeTime(NowLocal, H, Min, Sec, MSec);
  ADateKey := FormatDateTime('yyyy-mm-dd', NowLocal);
  if not TryStrToInt(Copy(ASettings.Time, 1, 2), TargetHour) then Exit;
  if not TryStrToInt(Copy(ASettings.Time, 4, 2), TargetMinute) then Exit;
  if (H < TargetHour) or ((H = TargetHour) and (Min < TargetMinute)) then Exit;
  if ASettings.Frequency = 'weekly' then
  begin
    IsoDay := ((DayOfWeek(NowLocal) + 5) mod 7) + 1;
    if IsoDay <> ASettings.Weekday then Exit;
  end;
  Result := True;
end;

function ReadLastScheduled: string;
var
  Value: TJSONValue;
begin
  Result := '';
  if not TFile.Exists(SettingsPath) then Exit;
  try
    Value := TJSONObject.ParseJSONValue(TFile.ReadAllText(SettingsPath, TEncoding.UTF8));
    try
      if Value is TJSONObject then Result := JsonText(TJSONObject(Value), 'last_scheduled');
    finally
      Value.Free;
    end;
  except
  end;
end;

procedure SaveLastScheduled(const AValue: string);
var
  Obj: TJSONObject;
  Value: TJSONValue;
begin
  Obj := nil;
  if TFile.Exists(SettingsPath) then
  begin
    try
      Value := TJSONObject.ParseJSONValue(TFile.ReadAllText(SettingsPath, TEncoding.UTF8));
      if Value is TJSONObject then Obj := TJSONObject(Value);
    except
      Obj := nil;
    end;
  end;
  if Obj = nil then Obj := TJSONObject.Create;
  try
    Obj.RemovePair('last_scheduled').Free;
    Obj.AddPair('last_scheduled', AValue);
    WriteAtomic(SettingsPath, Obj.ToJSON);
  finally
    Obj.Free;
  end;
end;

{ Restauração }

function RestoreStatePath: string;
begin
  Result := FilePath('restore-state.json');
end;

function RestoreMarkerPath: string;
begin
  Result := FilePath('restore-request.json');
end;

procedure WriteRestoreState(const AStatus, AMessage, AFolder: string);
var
  Obj: TJSONObject;
begin
  Obj := TJSONObject.Create;
  try
    Obj.AddPair('status', AStatus);
    Obj.AddPair('message', AMessage);
    Obj.AddPair('folder', AFolder);
    Obj.AddPair('updated_at', NowText);
    WriteAtomic(RestoreStatePath, Obj.ToJSON);
  finally
    Obj.Free;
  end;
end;

function RunGbakRestore(const ABackup, ATarget: string; out AError: string): Boolean;
var
  CommandLine, WorkDir: string;
  Startup: TStartupInfo;
  Process: TProcessInformation;
  ExitCode: DWORD;
begin
  Result := False;
  AError := '';
  WorkDir := ExtractFileDir(GbakPath);
  if not TFile.Exists(GbakPath) then
  begin
    AError := 'gbak.exe não encontrado em ' + WorkDir;
    Exit;
  end;
  if TFile.Exists(ATarget) then TFile.Delete(ATarget);
  CommandLine := '"' + GbakPath + '" -c -user SYSDBA "' + ABackup + '" "' + ATarget + '"';
  FillChar(Startup, SizeOf(Startup), 0);
  Startup.cb := SizeOf(Startup);
  Startup.dwFlags := STARTF_USESHOWWINDOW;
  Startup.wShowWindow := SW_HIDE;
  if not CreateProcess(nil, PChar(CommandLine), nil, nil, False, CREATE_NO_WINDOW, nil,
    PChar(WorkDir), Startup, Process) then
  begin
    AError := SysErrorMessage(GetLastError);
    Exit;
  end;
  try
    if WaitForSingleObject(Process.hProcess, 30 * 60 * 1000) = WAIT_TIMEOUT then
    begin
      TerminateProcess(Process.hProcess, 1);
      AError := 'gbak excedeu 30 minutos.';
      Exit;
    end;
    GetExitCodeProcess(Process.hProcess, ExitCode);
    if (ExitCode <> 0) or not TFile.Exists(ATarget) or (TFile.GetSize(ATarget) = 0) then
    begin
      AError := Format('A validação do backup falhou (código %d).', [ExitCode]);
      Exit;
    end;
    Result := True;
  finally
    CloseHandle(Process.hThread);
    CloseHandle(Process.hProcess);
  end;
end;

function FolderInside(const AFolder, ARoot: string): Boolean;
var
  Full, Base: string;
begin
  Full := TPath.GetFullPath(AFolder).TrimRight([PathDelim]);
  Base := TPath.GetFullPath(ARoot).TrimRight([PathDelim]);
  Result := SameText(Copy(Full, 1, Length(Base)), Base) and
    ((Length(Full) = Length(Base)) or (Full[Length(Base) + 1] = PathDelim));
end;

procedure ExecuteRestore(const AFolder: string);
var
  Staging, Target, Error: string;
  Settings: TBackupSettings;
  Marker: TJSONObject;
begin
  Settings := TLocalBackup.LoadSettings;
  if not FolderInside(AFolder, Settings.Directory) then
  begin
    WriteRestoreState('failed', 'A pasta não pertence ao diretório de backups configurado.', AFolder);
    Exit;
  end;
  if not TFile.Exists(TPath.Combine(AFolder, 'database.fbk')) then
  begin
    WriteRestoreState('failed', 'O backup selecionado não contém database.fbk.', AFolder);
    Exit;
  end;
  WriteRestoreState('validating', 'Validando o backup em uma cópia temporária...', AFolder);
  try
    Staging := TPath.Combine(BackupContext.DataDirectory, 'restore-staging');
    if TDirectory.Exists(Staging) then TDirectory.Delete(Staging, True);
    TDirectory.CreateDirectory(Staging);
    Target := TPath.Combine(Staging, 'rhemalice-food.fdb');
    if not RunGbakRestore(TPath.Combine(AFolder, 'database.fbk'), Target, Error) then
      raise Exception.Create(Error);
    Marker := TJSONObject.Create;
    try
      Marker.AddPair('folder', AFolder);
      Marker.AddPair('staged_database', Target);
      Marker.AddPair('created_at', NowText);
      WriteAtomic(RestoreMarkerPath, Marker.ToJSON);
    finally
      Marker.Free;
    end;
    WriteRestoreState('ready',
      'Backup validado. Reinicie o serviço para aplicar; um backup preventivo será criado antes.',
      AFolder);
  except
    on E: Exception do
      WriteRestoreState('failed', 'A validação falhou: ' + E.Message, AFolder);
  end;
end;

type
  TRestoreThread = class(TThread)
  private
    FFolder: string;
  protected
    procedure Execute; override;
  public
    constructor Create(const AFolder: string);
  end;

constructor TRestoreThread.Create(const AFolder: string);
begin
  FFolder := AFolder;
  inherited Create(True);
  FreeOnTerminate := True;
end;

procedure TRestoreThread.Execute;
begin
  try
    ExecuteRestore(FFolder);
  finally
    GLock.Enter;
    try
      FRestoreWorker := nil;
    finally
      GLock.Leave;
    end;
  end;
end;

class function TLocalBackup.RestoreRunning: Boolean;
begin
  GLock.Enter;
  try
    Result := FRestoreWorker <> nil;
  finally
    GLock.Leave;
  end;
end;

class function TLocalBackup.StartRestore(const AFolder: string; out AError: string): Boolean;
var
  Settings: TBackupSettings;
begin
  Result := False;
  AError := '';
  Settings := TLocalBackup.LoadSettings;
  if (AFolder = '') or not FolderInside(AFolder, Settings.Directory) then
  begin
    AError := 'Selecione um backup do diretório configurado.';
    Exit;
  end;
  if not TFile.Exists(TPath.Combine(AFolder, 'database.fbk')) then
  begin
    AError := 'O backup selecionado não contém database.fbk.';
    Exit;
  end;
  GLock.Enter;
  try
    if (FWorker <> nil) or (FRestoreWorker <> nil) then
    begin
      AError := 'Já existe uma operação de backup/restauração em andamento.';
      Exit(False);
    end;
    WriteRestoreState('validating', 'Preparando a validação...', AFolder);
    FRestoreWorker := TRestoreThread.Create(AFolder);
    FRestoreWorker.Start;
    Result := True;
  finally
    GLock.Leave;
  end;
end;

class function TLocalBackup.RestoreStateJson: TJSONObject;
var
  Value: TJSONValue;
begin
  Result := TJSONObject.Create;
  Result.AddPair('status', 'idle');
  Result.AddPair('message', '');
  Result.AddPair('folder', '');
  Result.AddPair('updated_at', TJSONNull.Create);
  if not TFile.Exists(RestoreStatePath) then Exit;
  try
    Value := TJSONObject.ParseJSONValue(TFile.ReadAllText(RestoreStatePath, TEncoding.UTF8));
    try
      if Value is TJSONObject then
      begin
        Result.Free;
        Result := TJSONObject(Value);
      end
      else
        Value.Free;
    except
      Value.Free;
    end;
  except
  end;
end;

class function TLocalBackup.ApplyPendingRestore(const ADataDirectory, ADatabasePath,
  AConfigFile: string; out AError: string): Boolean;
var
  MarkerPath, Folder, Staged, Preventive, ConfigInBackup: string;
  Marker: TJSONValue;
  Obj: TJSONObject;
  BackupSettings: TBackupSettings;
begin
  Result := True;
  AError := '';
  // O host aplica antes do Composition Root: configura o contexto para config/histórico.
  BackupContext.DataDirectory := ADataDirectory;
  BackupContext.DatabasePath := ADatabasePath;
  BackupContext.ConfigFile := AConfigFile;
  MarkerPath := TPath.Combine(ADataDirectory, 'restore-request.json');
  if not TFile.Exists(MarkerPath) then Exit;
  Marker := nil;
  try
    try
      Marker := TJSONObject.ParseJSONValue(TFile.ReadAllText(MarkerPath, TEncoding.UTF8));
      if not (Marker is TJSONObject) then
        raise Exception.Create('Pedido de restauração inválido.');
      Obj := TJSONObject(Marker);
      Folder := JsonText(Obj, 'folder');
      Staged := JsonText(Obj, 'staged_database');
      if (Folder = '') or (Staged = '') or not TFile.Exists(Staged) or
         not TFile.Exists(TPath.Combine(Folder, 'database.fbk')) then
        raise Exception.Create('Backup validado não está mais disponível.');
      BackupSettings := TLocalBackup.LoadSettings;
      if not FolderInside(Folder, BackupSettings.Directory) then
        raise Exception.Create('Pasta de backup fora do diretório configurado.');

      // Preventivo: o banco atual é copiado com o servidor parado, antes de qualquer troca.
      Preventive := TPath.Combine(ADataDirectory, 'restore-preventive');
      Preventive := TPath.Combine(Preventive, FormatDateTime('yyyy-mm-dd_HH-nn-ss', Now));
      TDirectory.CreateDirectory(Preventive);
      if TFile.Exists(ADatabasePath) then
        TFile.Copy(ADatabasePath, TPath.Combine(Preventive, ExtractFileName(ADatabasePath)), True);

      // Arquivos externos do backup, antes do banco.
      CopyTree(TPath.Combine(Folder, 'images'), TPath.Combine(ADataDirectory, 'images'));
      CopyTree(TPath.Combine(Folder, 'secrets'), TPath.Combine(ADataDirectory, 'secrets'));
      if AConfigFile <> '' then
      begin
        ConfigInBackup := TPath.Combine(Folder, ExtractFileName(AConfigFile));
        if TFile.Exists(ConfigInBackup) then
          TFile.Copy(ConfigInBackup, AConfigFile, True);
      end;
      // O banco validado substitui o atual por último.
      TFile.Copy(Staged, ADatabasePath, True);
      TFile.Delete(MarkerPath);
      WriteRestoreState('applied', 'Restauração aplicada. Banco e arquivos foram substituídos.', Folder);
    except
      on E: Exception do
      begin
        AError := E.Message;
        WriteRestoreState('failed', 'A restauração não foi aplicada: ' + E.Message, Folder);
        Result := False;
      end;
    end;
  finally
    Marker.Free;
  end;
end;

type
  TBackupSchedulerThread = class(TThread)
  protected
    procedure Execute; override;
  end;

procedure TBackupSchedulerThread.Execute;
var
  Settings: TBackupSettings;
  Key, Error: string;
begin
  while not Terminated and (FStopEvent.WaitFor(30 * 1000) = wrTimeout) do
  begin
    try
      Settings := TLocalBackup.LoadSettings;
      if IsDue(Settings, Key) and (ReadLastScheduled <> Key) then
      begin
        SaveLastScheduled(Key);
        if TLocalBackup.StartBackup('scheduled', Error) then
          // Dá tempo do backup agendado terminar antes da próxima verificação.
          FStopEvent.WaitFor(60 * 1000);
      end;
    except
      // O agendador não pode morrer por uma configuração/pasta inválida.
    end;
  end;
end;

class procedure TLocalBackup.StartScheduler;
begin
  GLock.Enter;
  try
    if FScheduler <> nil then Exit;
    FScheduler := TBackupSchedulerThread.Create(True);
    FScheduler.FreeOnTerminate := False;
    FScheduler.Start;
  finally
    GLock.Leave;
  end;
end;

initialization
  GLock := TCriticalSection.Create;
  FStopEvent := TEvent.Create(nil, True, False, '');
  BackupContext.DataDirectory := '';
  BackupContext.DatabasePath := '';
  BackupContext.ConfigFile := '';
  BackupContext.FirebirdDirectory := '';

finalization
  if FScheduler <> nil then
  begin
    FScheduler.Terminate;
    FStopEvent.SetEvent;
    FScheduler.WaitFor;
    FreeAndNil(FScheduler);
  end;
  GLock.Free;
  FStopEvent.Free;

end.
