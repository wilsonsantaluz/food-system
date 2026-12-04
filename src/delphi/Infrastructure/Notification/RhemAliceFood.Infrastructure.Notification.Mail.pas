unit RhemAliceFood.Infrastructure.Notification.Mail;

// SMTP e fila persistente de e-mails do servidor. O envio usa o curl.exe do Windows
// (Schannel), sem bibliotecas externas; a senha fica cifrada com DPAPI e nunca é devolvida
// pela API. A fila em JSON é processada pelo serviço em segundo plano, com tentativas limitadas.
// Não é um serviço de marketing: somente mensagens do produto (convite, recuperação, backup).

interface

uses
  System.SysUtils, System.JSON;

type
  TSmtpSettings = record
    Enabled: Boolean;
    Host: string;
    Port: Integer;
    Security: string; // starttls | tls | none
    Username: string;
    Password: string;
    FromName: string;
    FromEmail: string;
    NotifyEmail: string;
  end;

  TMailMessage = record
    ToEmail: string;
    ToName: string;
    Subject: string;
    Body: string;
    Kind: string;
  end;

  TMailQueue = class
  public
    class function LoadSettings: TSmtpSettings; static;
    class procedure SaveSettings(const ASettings: TSmtpSettings); static;
    // Configuração interna oculta: na primeira execução (sem smtp-settings.json) grava os
    // padrões vindos do .ini/ambiente, com a senha cifrada por DPAPI no diretório de dados.
    class procedure SeedDefault(const AHost: string; APort: Integer; const ASecurity, AUsername,
      APassword, AFromName, AFromEmail, ANotifyEmail: string); static;
    class function SettingsJson: TJSONObject; static;
    class function ValidateSettings(const ASettings: TSmtpSettings; out AError: string): Boolean; static;
    class function SendTest(const ATo: string; out AError: string): Boolean; static;
    class function SendDirect(const ASettings: TSmtpSettings; const AMessage: TMailMessage;
      out AError: string): Boolean; static;
    class function Enqueue(const AMessage: TMailMessage; out AId, AError: string): Boolean; static;
    class function QueueJson: TJSONArray; static;
    class procedure StartWorker; static;
    class procedure StopWorker; static;
    class procedure NotifyBackupFailure(const AText: string); static;
  end;

var
  MailDataDirectory: string;

implementation

uses
  System.Classes, System.IOUtils, System.DateUtils, System.NetEncoding,
  System.SyncObjs, Winapi.Windows, RhemAliceFood.Infrastructure.Security.Dpapi;

const
  SettingsFile = 'smtp-settings.json';
  QueueFile = 'mail-queue.json';
  MaxAttempts = 3;

var
  GLock: TCriticalSection;
  FWorker: TThread;
  FStop: TEvent;

function NowText: string;
begin
  Result := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"',
    TTimeZone.Local.ToUniversalTime(Now));
end;

function NewId: string;
var
  Guid: TGUID;
begin
  CreateGUID(Guid);
  Result := LowerCase(StringReplace(StringReplace(GUIDToString(Guid), '{', '', [rfReplaceAll]),
    '}', '', [rfReplaceAll]));
end;

function PathOf(const AName: string): string;
begin
  Result := TPath.Combine(MailDataDirectory, AName);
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

function Encrypt(const AText: string): string;
var
  Vault: TDpapiVault;
  Data: TBytes;
begin
  if AText = '' then Exit('');
  Vault := TDpapiVault.Create;
  try
    Data := Vault.Protect(TEncoding.UTF8.GetBytes(AText));
    Result := TNetEncoding.Base64.EncodeBytesToString(Data);
  finally
    Vault.Free;
  end;
end;

function Decrypt(const AText: string): string;
var
  Vault: TDpapiVault;
  Data: TBytes;
begin
  Result := '';
  if AText = '' then Exit;
  try
    Vault := TDpapiVault.Create;
    try
      Data := TNetEncoding.Base64.DecodeStringToBytes(AText);
      Data := Vault.Unprotect(Data);
      Result := TEncoding.UTF8.GetString(Data);
    finally
      Vault.Free;
    end;
  except
    Result := '';
  end;
end;

function SafeHeader(const AValue: string): string;
begin
  Result := StringReplace(StringReplace(AValue, #13, ' ', [rfReplaceAll]), #10, ' ', [rfReplaceAll]);
end;

function EncodedHeader(const AValue: string): string;
begin
  Result := '=?UTF-8?B?' + TNetEncoding.Base64.EncodeBytesToString(TEncoding.UTF8.GetBytes(AValue)) + '?=';
end;

function Base64Body(const AValue: string): string;
var
  Encoded: string;
  I: Integer;
begin
  Encoded := TNetEncoding.Base64.EncodeBytesToString(TEncoding.UTF8.GetBytes(AValue));
  Result := '';
  I := 1;
  while I <= Length(Encoded) do
  begin
    Result := Result + Copy(Encoded, I, 76) + #13#10;
    Inc(I, 76);
  end;
end;

function CurlPath: string;
var
  Root: string;
begin
  Root := GetEnvironmentVariable('SystemRoot');
  if Root <> '' then
    Result := TPath.Combine(Root, 'System32\curl.exe')
  else
    Result := 'curl.exe';
  if not TFile.Exists(Result) then Result := 'curl.exe';
end;

function CurlEscape(const AValue: string): string;
begin
  Result := StringReplace(AValue, '\', '\\', [rfReplaceAll]);
  Result := StringReplace(Result, '"', '\"', [rfReplaceAll]);
end;

function BuildUrl(const ASettings: TSmtpSettings): string;
begin
  if ASettings.Security = 'tls' then
    Result := Format('smtps://%s:%d', [ASettings.Host, ASettings.Port])
  else
    Result := Format('smtp://%s:%d', [ASettings.Host, ASettings.Port]);
end;

function RunCurl(const AConfig, AMessage, AUrl, AFrom, ATo: string; AStartTls: Boolean;
  out AError: string): Boolean;
var
  CommandLine, WorkDir, ErrorLog, Detail: string;
  Startup: TStartupInfo;
  Process: TProcessInformation;
  ExitCode: DWORD;
begin
  Result := False;
  AError := '';
  ErrorLog := AConfig + '.err';
  CommandLine := '"' + CurlPath + '" --config "' + AConfig + '" --stderr "' + ErrorLog + '" --silent --show-error --max-time 30 ' +
    '--url "' + AUrl + '" --mail-from "' + AFrom + '" --mail-rcpt "' + ATo + '" ' +
    '--upload-file "' + AMessage + '"';
  if AStartTls then CommandLine := CommandLine + ' --ssl-reqd';
  WorkDir := ExtractFileDir(AConfig);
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
    if WaitForSingleObject(Process.hProcess, 35 * 1000) = WAIT_TIMEOUT then
    begin
      TerminateProcess(Process.hProcess, 1);
      AError := 'O servidor SMTP não respondeu em 35 segundos.';
      Exit;
    end;
    GetExitCodeProcess(Process.hProcess, ExitCode);
    if ExitCode <> 0 then
    begin
      AError := Format('Falha no envio SMTP (curl código %d).', [ExitCode]);
      if TFile.Exists(ErrorLog) then
      begin
        Detail := Trim(TFile.ReadAllText(ErrorLog, TEncoding.UTF8));
        if Length(Detail) > 300 then Detail := Copy(Detail, 1, 300);
        if Detail <> '' then AError := AError + ' ' + Detail;
      end;
      Exit;
    end;
    Result := True;
  finally
    CloseHandle(Process.hThread);
    CloseHandle(Process.hProcess);
    if TFile.Exists(ErrorLog) then TFile.Delete(ErrorLog);
  end;
end;

class function TMailQueue.LoadSettings: TSmtpSettings;
var
  Value: TJSONValue;
  Obj: TJSONObject;
begin
  Result.Enabled := False;
  Result.Host := '';
  Result.Port := 587;
  Result.Security := 'starttls';
  Result.Username := '';
  Result.Password := '';
  Result.FromName := 'RhemAlice-Food';
  Result.FromEmail := '';
  Result.NotifyEmail := '';
  if not TFile.Exists(PathOf(SettingsFile)) then Exit;
  try
    Value := TJSONObject.ParseJSONValue(TFile.ReadAllText(PathOf(SettingsFile), TEncoding.UTF8));
    try
      if Value is TJSONObject then
      begin
        Obj := TJSONObject(Value);
        Result.Enabled := JsonBool(Obj, 'enabled');
        Result.Host := JsonText(Obj, 'host');
        Result.Port := JsonInt(Obj, 'port', 587);
        Result.Security := JsonText(Obj, 'security');
        Result.Username := JsonText(Obj, 'username');
        Result.Password := Decrypt(JsonText(Obj, 'password_protected'));
        Result.FromName := JsonText(Obj, 'from_name');
        Result.FromEmail := JsonText(Obj, 'from_email');
        Result.NotifyEmail := JsonText(Obj, 'notify_email');
      end;
    finally
      Value.Free;
    end;
  except
    // Configuração ilegível não altera a fila; o administrador reconfigura.
  end;
end;

class procedure TMailQueue.SaveSettings(const ASettings: TSmtpSettings);
var
  Obj: TJSONObject;
begin
  TDirectory.CreateDirectory(MailDataDirectory);
  Obj := TJSONObject.Create;
  try
    Obj.AddPair('enabled', TJSONBool.Create(ASettings.Enabled));
    Obj.AddPair('host', ASettings.Host);
    Obj.AddPair('port', TJSONNumber.Create(ASettings.Port));
    Obj.AddPair('security', ASettings.Security);
    Obj.AddPair('username', ASettings.Username);
    Obj.AddPair('password_protected', Encrypt(ASettings.Password));
    Obj.AddPair('from_name', ASettings.FromName);
    Obj.AddPair('from_email', ASettings.FromEmail);
    Obj.AddPair('notify_email', ASettings.NotifyEmail);
    Obj.AddPair('updated_at', NowText);
    WriteAtomic(PathOf(SettingsFile), Obj.ToJSON);
  finally
    Obj.Free;
  end;
end;

class procedure TMailQueue.SeedDefault(const AHost: string; APort: Integer; const ASecurity,
  AUsername, APassword, AFromName, AFromEmail, ANotifyEmail: string);
var
  Settings: TSmtpSettings;
  Error: string;
begin
  if (MailDataDirectory = '') or (AHost = '') or TFile.Exists(PathOf(SettingsFile)) then Exit;
  Settings.Enabled := True;
  Settings.Host := AHost;
  Settings.Port := APort;
  Settings.Security := ASecurity;
  Settings.Username := AUsername;
  Settings.Password := APassword;
  Settings.FromName := AFromName;
  Settings.FromEmail := AFromEmail;
  Settings.NotifyEmail := ANotifyEmail;
  if not ValidateSettings(Settings, Error) then Exit;
  SaveSettings(Settings);
end;

class function TMailQueue.SettingsJson: TJSONObject;
var
  Settings: TSmtpSettings;
begin
  Settings := LoadSettings;
  Result := TJSONObject.Create;
  Result.AddPair('enabled', TJSONBool.Create(Settings.Enabled));
  Result.AddPair('host', Settings.Host);
  Result.AddPair('port', TJSONNumber.Create(Settings.Port));
  Result.AddPair('security', Settings.Security);
  Result.AddPair('username', Settings.Username);
  Result.AddPair('has_password', TJSONBool.Create(Settings.Password <> ''));
  Result.AddPair('from_name', Settings.FromName);
  Result.AddPair('from_email', Settings.FromEmail);
  Result.AddPair('notify_email', Settings.NotifyEmail);
end;

class function TMailQueue.ValidateSettings(const ASettings: TSmtpSettings; out AError: string): Boolean;
begin
  Result := False;
  AError := '';
  if ASettings.Host.Trim = '' then
  begin
    AError := 'Informe o servidor SMTP.';
    Exit;
  end;
  if (ASettings.Port < 1) or (ASettings.Port > 65535) then
  begin
    AError := 'Porta SMTP inválida.';
    Exit;
  end;
  if not (ASettings.Security = 'starttls') and not (ASettings.Security = 'tls') and
    not (ASettings.Security = 'none') then
  begin
    AError := 'Segurança SMTP inválida.';
    Exit;
  end;
  if (Pos('@', ASettings.FromEmail) = 0) or (Pos(#13, ASettings.FromEmail) > 0) or
    (Pos(#10, ASettings.FromEmail) > 0) then
  begin
    AError := 'Informe o e-mail do remetente.';
    Exit;
  end;
  if (ASettings.NotifyEmail <> '') and ((Pos('@', ASettings.NotifyEmail) = 0) or
    (Pos(#13, ASettings.NotifyEmail) > 0) or (Pos(#10, ASettings.NotifyEmail) > 0)) then
  begin
    AError := 'E-mail de notificação inválido.';
    Exit;
  end;
  Result := True;
end;

class function TMailQueue.SendTest(const ATo: string; out AError: string): Boolean;
var
  Settings: TSmtpSettings;
  Message: TMailMessage;
begin
  Settings := LoadSettings;
  AError := '';
  if not Settings.Enabled then
  begin
    AError := 'O envio de e-mail está desabilitado.';
    Exit(False);
  end;
  if not ValidateSettings(Settings, AError) then Exit(False);
  if (Pos('@', ATo) = 0) or (Pos(#13, ATo) > 0) or (Pos(#10, ATo) > 0) then
  begin
    AError := 'Informe um destinatário válido para o teste.';
    Exit(False);
  end;
  Message.ToEmail := ATo;
  Message.ToName := '';
  Message.Subject := 'Teste de e-mail — RhemAlice-Food';
  Message.Body := 'Este é um teste de envio do servidor RhemAlice-Food.' + sLineBreak +
    'Se você recebeu esta mensagem, o SMTP está configurado corretamente.';
  Message.Kind := 'test';
  Result := TMailQueue.SendDirect(Settings, Message, AError);
end;

class function TMailQueue.SendDirect(const ASettings: TSmtpSettings; const AMessage: TMailMessage;
  out AError: string): Boolean;
var
  TempDir, ConfigFile, MessageFile, Lines: string;
  Stream: TStringList;
begin
  Result := False;
  AError := '';
  TempDir := TPath.Combine(MailDataDirectory, 'mail-tmp');
  TDirectory.CreateDirectory(TempDir);
  ConfigFile := TPath.Combine(TempDir, NewId + '.cfg');
  MessageFile := TPath.Combine(TempDir, NewId + '.eml');
  Stream := TStringList.Create;
  try
    try
      if ASettings.Username <> '' then
        Stream.Add('user = "' + CurlEscape(ASettings.Username + ':' + ASettings.Password) + '"');
      TFile.WriteAllBytes(ConfigFile, TEncoding.UTF8.GetBytes(Stream.Text));
      Lines := 'From: ' + SafeHeader(ASettings.FromEmail) + #13#10 +
        'To: ' + SafeHeader(AMessage.ToEmail) + #13#10 +
        'Subject: ' + EncodedHeader(SafeHeader(AMessage.Subject)) + #13#10 +
        'MIME-Version: 1.0' + #13#10 +
        'Content-Type: text/plain; charset=UTF-8' + #13#10 +
        'Content-Transfer-Encoding: base64' + #13#10 + #13#10 +
        Base64Body(AMessage.Body);
      TFile.WriteAllBytes(MessageFile, TEncoding.UTF8.GetBytes(Lines));
      Result := RunCurl(ConfigFile, MessageFile, BuildUrl(ASettings), ASettings.FromEmail,
        AMessage.ToEmail, ASettings.Security = 'starttls', AError);
    except
      on E: Exception do AError := E.Message;
    end;
  finally
    Stream.Free;
    if TFile.Exists(ConfigFile) then TFile.Delete(ConfigFile);
    if TFile.Exists(MessageFile) then TFile.Delete(MessageFile);
  end;
end;

function LoadQueue: TJSONArray;
var
  Value: TJSONValue;
begin
  Result := TJSONArray.Create;
  if not TFile.Exists(PathOf(QueueFile)) then Exit;
  try
    Value := TJSONObject.ParseJSONValue(TFile.ReadAllText(PathOf(QueueFile), TEncoding.UTF8));
    if Value is TJSONArray then
    begin
      Result.Free;
      Result := TJSONArray(Value);
    end
    else
      Value.Free;
  except
  end;
end;

procedure SaveQueue(const AQueue: TJSONArray);
begin
  WriteAtomic(PathOf(QueueFile), AQueue.ToJSON);
end;

class function TMailQueue.Enqueue(const AMessage: TMailMessage; out AId, AError: string): Boolean;
var
  Queue: TJSONArray;
  Item: TJSONObject;
begin
  Result := False;
  AId := '';
  AError := '';
  if (Pos('@', AMessage.ToEmail) = 0) or (Pos(#13, AMessage.ToEmail) > 0) or
    (Pos(#10, AMessage.ToEmail) > 0) then
  begin
    AError := 'Destinatário inválido.';
    Exit;
  end;
  AId := NewId;
  GLock.Enter;
  try
    try
      Queue := LoadQueue;
    try
      Item := TJSONObject.Create;
      Item.AddPair('id', AId);
      Item.AddPair('to_email', AMessage.ToEmail);
      Item.AddPair('to_name', AMessage.ToName);
      Item.AddPair('subject', AMessage.Subject);
      Item.AddPair('body', AMessage.Body);
      Item.AddPair('kind', AMessage.Kind);
      Item.AddPair('status', 'pending');
      Item.AddPair('attempts', TJSONNumber.Create(0));
      Item.AddPair('created_at', NowText);
      Item.AddPair('sent_at', TJSONNull.Create);
      Item.AddPair('last_error', '');
      Queue.AddElement(Item);
      while Queue.Count > 500 do Queue.Remove(0).Free;
        SaveQueue(Queue);
      finally
        Queue.Free;
      end;
      Result := True;
    except
      on E: Exception do AError := E.Message;
    end;
  finally
    GLock.Leave;
  end;
end;

class function TMailQueue.QueueJson: TJSONArray;
var
  History: TJSONArray;
  I: Integer;
begin
  GLock.Enter;
  try
    History := LoadQueue;
    try
      Result := TJSONArray.Create;
      for I := History.Count - 1 downto 0 do
        Result.AddElement(TJSONValue(History.Items[I].Clone));
    finally
      History.Free;
    end;
  finally
    GLock.Leave;
  end;
end;

procedure UpdateQueued(const AId, AStatus, AError: string; const AAttempts: Integer);
var
  Queue: TJSONArray;
  I: Integer;
  Item: TJSONObject;
begin
  GLock.Enter;
  try
    Queue := LoadQueue;
    try
      for I := 0 to Queue.Count - 1 do
        if Queue.Items[I] is TJSONObject then
        begin
          Item := TJSONObject(Queue.Items[I]);
          if not SameText(JsonText(Item, 'id'), AId) then Continue;
          Item.RemovePair('status').Free;
          Item.AddPair('status', AStatus);
          Item.RemovePair('attempts').Free;
          Item.AddPair('attempts', TJSONNumber.Create(AAttempts));
          Item.RemovePair('last_error').Free;
          Item.AddPair('last_error', AError);
          if AStatus = 'sent' then
          begin
            Item.RemovePair('sent_at').Free;
            Item.AddPair('sent_at', NowText);
          end;
          SaveQueue(Queue);
          Break;
        end;
    finally
      Queue.Free;
    end;
  finally
    GLock.Leave;
  end;
end;

procedure ProcessQueue;
var
  Snapshot: TJSONArray;
  Item, Source: TJSONObject;
  Settings: TSmtpSettings;
  Message: TMailMessage;
  Error, Status, Id: string;
  Attempts, I: Integer;
begin
  Settings := TMailQueue.LoadSettings;
  if not Settings.Enabled then Exit;
  Snapshot := nil;
  GLock.Enter;
  try
    Snapshot := LoadQueue;
  finally
    GLock.Leave;
  end;
  try
    for I := 0 to Snapshot.Count - 1 do
    begin
      if not (Snapshot.Items[I] is TJSONObject) then Continue;
      Source := TJSONObject(Snapshot.Items[I]);
      Status := JsonText(Source, 'status');
      Attempts := JsonInt(Source, 'attempts', 0);
      if (Status <> 'pending') and not ((Status = 'failed') and (Attempts < MaxAttempts)) then Continue;
      if Attempts >= MaxAttempts then Continue;
      Id := JsonText(Source, 'id');
      Message.ToEmail := JsonText(Source, 'to_email');
      Message.ToName := JsonText(Source, 'to_name');
      Message.Subject := JsonText(Source, 'subject');
      Message.Body := JsonText(Source, 'body');
      Message.Kind := JsonText(Source, 'kind');
      if TMailQueue.SendDirect(Settings, Message, Error) then
        UpdateQueued(Id, 'sent', '', Attempts)
      else
      begin
        Inc(Attempts);
        if Attempts >= MaxAttempts then UpdateQueued(Id, 'failed', Error, Attempts)
        else UpdateQueued(Id, 'pending', Error, Attempts);
      end;
    end;
  finally
    Snapshot.Free;
  end;
end;

type
  TMailWorker = class(TThread)
  protected
    procedure Execute; override;
  end;

procedure TMailWorker.Execute;
begin
  while not Terminated and (FStop.WaitFor(3 * 1000) = wrTimeout) do
    try
      ProcessQueue;
    except
      // Uma mensagem inválida não interrompe a fila.
    end;
end;

class procedure TMailQueue.StartWorker;
begin
  GLock.Enter;
  try
    if FWorker <> nil then Exit;
    FWorker := TMailWorker.Create(True);
    FWorker.FreeOnTerminate := False;
    FWorker.Start;
  finally
    GLock.Leave;
  end;
end;

class procedure TMailQueue.StopWorker;
begin
  if FWorker <> nil then
  begin
    FWorker.Terminate;
    FStop.SetEvent;
    FWorker.WaitFor;
    FreeAndNil(FWorker);
  end;
end;

class procedure TMailQueue.NotifyBackupFailure(const AText: string);
var
  Settings: TSmtpSettings;
  Recipient: string;
  Message: TMailMessage;
  Id, Error: string;
begin
  Settings := TMailQueue.LoadSettings;
  Recipient := Settings.NotifyEmail;
  if Recipient = '' then Recipient := Settings.FromEmail;
  if Recipient = '' then Exit;
  Message.ToEmail := Recipient;
  Message.ToName := '';
  Message.Subject := 'Falha no backup — RhemAlice-Food';
  Message.Body := 'O backup automático falhou.' + sLineBreak + sLineBreak + AText;
  Message.Kind := 'backup_failure';
  TMailQueue.Enqueue(Message, Id, Error);
end;

initialization
  GLock := TCriticalSection.Create;
  FStop := TEvent.Create(nil, True, False, '');
  MailDataDirectory := '';

finalization
  TMailQueue.StopWorker;
  FStop.Free;
  GLock.Free;

end.
