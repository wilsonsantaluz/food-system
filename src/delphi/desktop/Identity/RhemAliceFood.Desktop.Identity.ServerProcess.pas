unit RhemAliceFood.Desktop.Identity.ServerProcess;

// Início do servidor local: serviço do Windows ou processo em segundo plano.

interface

// True se o serviço existe (mesmo sem permissão de iniciar); AMessage explica a falha.
function StartServerService(out AMessage: string): Boolean;
function StartBackgroundServer(out AMessage: string): Boolean;

implementation

uses
  Winapi.Windows, Winapi.WinSvc, System.SysUtils;

const
  ServiceName = 'RhemAliceFoodServer';

// Serviço instalado: tenta iniciar. True se o serviço existe (mesmo sem permissão de iniciar).
function StartServerService(out AMessage: string): Boolean;
var
  Manager, Service: SC_HANDLE;
  Arguments: PChar;
begin
  AMessage := '';
  Result := False;
  Manager := OpenSCManager(nil, nil, SC_MANAGER_CONNECT);
  if Manager = 0 then
    Exit;
  try
    Service := OpenService(Manager, ServiceName, SERVICE_START or SERVICE_QUERY_STATUS);
    if Service = 0 then
    begin
      // Existe mas sem permissão para iniciar: avisa em vez de abrir outro servidor.
      Service := OpenService(Manager, ServiceName, SERVICE_QUERY_STATUS);
      Result := Service <> 0;
      if Result then
      begin
        CloseServiceHandle(Service);
        AMessage := 'O serviço do servidor está parado. Peça ao responsável para iniciá-lo ' +
          '(sc start ' + ServiceName + ') ou, se o servidor é de outro computador, use "Configurar estação" na tela de acesso.';
      end;
      Exit;
    end;
    try
      Result := True;
      Arguments := nil;
      if not Winapi.WinSvc.StartService(Service, 0, Arguments) and (GetLastError <> ERROR_SERVICE_ALREADY_RUNNING) then
        AMessage := 'Não foi possível iniciar o serviço do servidor: ' + SysErrorMessage(GetLastError);
    finally
      CloseServiceHandle(Service);
    end;
  finally
    CloseServiceHandle(Manager);
  end;
end;

function StartBackgroundServer(out AMessage: string): Boolean;
var
  Exe, Command: string;
  Startup: TStartupInfo;
  Info: TProcessInformation;
begin
  AMessage := '';
  Exe := ExtractFilePath(ParamStr(0)) + 'RhemAliceFood.Server.exe';
  Result := FileExists(Exe);
  if not Result then
  begin
    AMessage := 'Servidor não encontrado ao lado do Desktop (' + Exe + ').';
    Exit;
  end;
  Command := '"' + Exe + '" --background';
  UniqueString(Command);
  FillChar(Startup, SizeOf(Startup), 0);
  Startup.cb := SizeOf(Startup);
  Result := CreateProcess(nil, PChar(Command), nil, nil, False, CREATE_NO_WINDOW, nil,
    PChar(ExtractFilePath(Exe)), Startup, Info);
  if Result then
  begin
    CloseHandle(Info.hThread);
    CloseHandle(Info.hProcess);
  end
  else
    AMessage := 'Não foi possível iniciar o servidor: ' + SysErrorMessage(GetLastError);
end;

end.
