unit RhemAliceFood.Bootstrap.WindowsService;

// Modo serviço do Windows (Vcl.SvcMgr, Service Control Manager). Usa o mesmo TServerHost do
// modo console: nenhum código de servidor é duplicado. O serviço inicia sem usuário logado,
// usa por padrão C:\ProgramData\RhemAliceFood (ou DataDir do .ini) e encerra com drenagem
// das requisições ativas em Stop/Shutdown. Instalação: scripts\install-service.ps1.

interface

// AName deve ser o nome registrado no SCM (ex.: --service RhemAliceFoodServer).
procedure RunWindowsService(const AName: string);

const
  DefaultServiceName = 'RhemAliceFoodServer';

implementation

uses
  Winapi.Windows, System.SysUtils, System.Classes, Vcl.SvcMgr,
  RhemAliceFood.Bootstrap.Host;

type
  TRhemAliceFoodService = class(TService)
  private
    FHost: TServerHost;
    procedure ServiceStart(Sender: TService; var Started: Boolean);
    procedure ServiceStop(Sender: TService; var Stopped: Boolean);
    procedure ServiceShutdown(Sender: TService);
  public
    constructor CreateNew(AOwner: TComponent; Dummy: Integer = 0); override;
    constructor CreateNamed(AOwner: TComponent; const AName: string);
    destructor Destroy; override;
    function GetServiceController: TServiceController; override;
  end;

var
  Service: TRhemAliceFoodService;

procedure ServiceController(CtrlCode: DWord); stdcall;
begin
  Service.Controller(CtrlCode);
end;

constructor TRhemAliceFoodService.CreateNew(AOwner: TComponent; Dummy: Integer);
begin
  inherited CreateNew(AOwner, Dummy);
  Name := DefaultServiceName;
  DisplayName := 'RhemAlice-Food Server';
  StartType := stAuto;
  ServiceType := stWin32;
  AllowPause := False;
  OnStart := ServiceStart;
  OnStop := ServiceStop;
  OnShutdown := ServiceShutdown;
end;

constructor TRhemAliceFoodService.CreateNamed(AOwner: TComponent; const AName: string);
begin
  CreateNew(AOwner, 0);
  if AName <> '' then
    Name := AName;
end;

destructor TRhemAliceFoodService.Destroy;
begin
  FHost.Free;
  inherited;
end;

function TRhemAliceFoodService.GetServiceController: TServiceController;
begin
  Result := ServiceController;
end;

procedure TRhemAliceFoodService.ServiceStart(Sender: TService; var Started: Boolean);
begin
  FHost := TServerHost.Create(True);
  try
    FHost.Start;
    Started := True;
  except
    on E: Exception do
    begin
      LogMessage('Falha ao iniciar: ' + E.ClassName + ': ' + E.Message);
      FreeAndNil(FHost);
      Started := False;
    end;
  end;
end;

procedure TRhemAliceFoodService.ServiceStop(Sender: TService; var Stopped: Boolean);
begin
  FreeAndNil(FHost);
  Stopped := True;
end;

procedure TRhemAliceFoodService.ServiceShutdown(Sender: TService);
begin
  FreeAndNil(FHost);
end;

procedure RunWindowsService(const AName: string);
begin
  if not Vcl.SvcMgr.Application.DelayInitialize or Vcl.SvcMgr.Application.Installing then
    Vcl.SvcMgr.Application.Initialize;
  Service := TRhemAliceFoodService.CreateNamed(Vcl.SvcMgr.Application, AName);
  Vcl.SvcMgr.Application.Run;
end;

end.
