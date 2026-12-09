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

// Descreve o estado real do serviço (parado, iniciando, em execução sem responder) e o código
// de saída, em vez de afirmar sempre que está parado.
function ServiceStateMessage(const AService: SC_HANDLE): string;
var
  Status: TServiceStatus;
begin
  if not QueryServiceStatus(AService, Status) then
    Exit('Não foi possível consultar o serviço ' + ServiceName + ': ' + SysErrorMessage(GetLastError) + '.');
  case Status.dwCurrentState of
    SERVICE_RUNNING:
      Result := 'O serviço do servidor está em execução, mas não respondeu. Confira o firewall, ' +
        'o endereço em "Configurar estação" e o log em C:\ProgramData\RhemAliceFood\logs.';
    SERVICE_START_PENDING:
      Result := 'O serviço do servidor está iniciando (a inicialização automática é atrasada, ' +
        'até 2 minutos após ligar o computador). Aguarde e tente novamente.';
    SERVICE_STOPPED:
      begin
        Result := 'O serviço do servidor está parado. Peça ao responsável para iniciá-lo (sc start ' +
          ServiceName + ') ou, se o servidor é de outro computador, use "Configurar estação" na tela de acesso.';
        if (Status.dwWin32ExitCode <> 0) and (Status.dwWin32ExitCode <> ERROR_SERVICE_SPECIFIC_ERROR) then
          Result := Result + ' Último erro do serviço: ' + SysErrorMessage(Status.dwWin32ExitCode) +
            ' (' + IntToStr(Status.dwWin32ExitCode) + ').';
      end;
  else
    Result := 'O serviço do servidor está em transição (estado ' + IntToStr(Status.dwCurrentState) + '). Tente novamente.';
  end;
end;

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
        AMessage := ServiceStateMessage(Service);
        CloseServiceHandle(Service);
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
