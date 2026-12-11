unit RhemAliceFood.Infrastructure.Windows.InstanceGuard;

// Instância única do servidor por máquina (serviço, console ou --background). O serviço do Windows
// e um .exe aberto à mão disputam a porta HTTP.sys e o banco Firebird embarcado; quem chega depois
// falha com erros crípticos ("Shared memory area ... another engine instance"). O mutex global
// permite recusar a segunda instância com uma mensagem clara, e OtherInstances diz quem está
// rodando (PID, sessão, caminho do executável) para o diagnóstico nos logs.

interface

uses
  System.SysUtils;

type
  EInstanceConflict = class(Exception);

  TInstanceGuard = class
  strict private
    FMutex: THandle;
  public
    destructor Destroy; override;
    // True se esta é a única instância; False se outro processo já a detém.
    function TryAcquire: Boolean;
    // Outros processos com o mesmo nome de executável, p.ex. "pid=4120 sessao=1 exe=C:\...". Vazio se nenhum.
    class function OtherInstances: string; static;
    class function SessionId: Cardinal; static;
  end;

implementation

uses
  Winapi.Windows, Winapi.TlHelp32;

const
  GuardMutexName = 'Global\RhemAliceFoodServerInstance';
  PROCESS_QUERY_LIMITED_INFORMATION = $1000;

function ProcessIdToSessionId(dwProcessId: DWORD; out pSessionId: DWORD): BOOL; stdcall;
  external kernel32 name 'ProcessIdToSessionId';
function QueryFullProcessImageNameW(hProcess: THandle; dwFlags: DWORD; lpExeName: PWideChar;
  var lpdwSize: DWORD): BOOL; stdcall; external kernel32 name 'QueryFullProcessImageNameW';

destructor TInstanceGuard.Destroy;
begin
  if FMutex <> 0 then
    CloseHandle(FMutex);
  inherited;
end;

function TInstanceGuard.TryAcquire: Boolean;
begin
  FMutex := CreateMutex(nil, False, GuardMutexName);
  if FMutex = 0 then
    // Mutex criado por outra conta/sessão (p.ex. o serviço como SYSTEM): acesso negado = já existe.
    Exit(GetLastError <> ERROR_ACCESS_DENIED);
  if GetLastError = ERROR_ALREADY_EXISTS then
  begin
    CloseHandle(FMutex);
    FMutex := 0;
    Exit(False);
  end;
  Result := True;
end;

class function TInstanceGuard.SessionId: Cardinal;
var
  Id: DWORD;
begin
  if ProcessIdToSessionId(GetCurrentProcessId, Id) then
    Result := Id
  else
    Result := High(Cardinal);
end;

class function TInstanceGuard.OtherInstances: string;
var
  Snapshot, Process: THandle;
  Entry: TProcessEntry32;
  Path: array[0..MAX_PATH * 2] of WideChar;
  Size, Session: DWORD;
  Exe, Line, Name: string;
begin
  Result := '';
  Name := ExtractFileName(ParamStr(0));
  Snapshot := CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if Snapshot = INVALID_HANDLE_VALUE then
    Exit;
  try
    Entry.dwSize := SizeOf(Entry);
    if not Process32First(Snapshot, Entry) then
      Exit;
    repeat
      if SameText(Entry.szExeFile, Name) and (Entry.th32ProcessID <> GetCurrentProcessId) then
      begin
        Exe := '?';
        Session := High(DWORD);
        ProcessIdToSessionId(Entry.th32ProcessID, Session);
        Process := OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, False, Entry.th32ProcessID);
        if Process <> 0 then
        try
          Size := Length(Path);
          if QueryFullProcessImageNameW(Process, 0, @Path[0], Size) then
            Exe := string(PWideChar(@Path[0]));
        finally
          CloseHandle(Process);
        end;
        Line := Format('[pid=%d sessao=%d exe=%s]', [Entry.th32ProcessID, Session, Exe]);
        if Result = '' then
          Result := Line
        else
          Result := Result + ' ' + Line;
      end;
    until not Process32Next(Snapshot, Entry);
  finally
    CloseHandle(Snapshot);
  end;
end;

end.
