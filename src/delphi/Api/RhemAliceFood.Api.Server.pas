unit RhemAliceFood.Api.Server;

// Host HTTP da API sobre o Horse (ADR-0015). O transporte é escolhido em tempo de compilação
// pelo define do Horse (HORSE_PROVIDER_HTTPSYS no build oficial); este unit não depende dele.
// - GET /health (liveness do processo, sem autenticação);
// - pipeline de middlewares (RhemAliceFood.Api.Middlewares);
// - rotas registradas pelos controllers criados na Composition Root.
// O mesmo host atende o modo console e o serviço do Windows: Start não bloqueia; Stop drena
// as requisições ativas (graceful shutdown) e libera os recursos do transporte.
// HTTPS nativo (Fase 9.6, ADR-0018): com HttpsPort <> 0, o prefixo HTTPS entra no mesmo URL group
// do HTTP.sys logo depois que o Horse começa a escutar; falha ao registrar impede a partida.

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections,
  RhemAliceFood.Api.Core.Controller, RhemAliceFood.Api.Middlewares;

type
  TRhemAliceFoodApiServer = class
  private
    FBindAddress: string;
    FPort: Word;
    FHttpsPort: Word;
    FPipeline: TApiPipeline;
    FControllers: TObjectList<TApiController>;
    FListener: TThread;
    FListenError: string;
    FConfigured: Boolean;
    procedure Configure;
  public
    // O servidor passa a ser dono do pipeline e dos controllers recebidos.
    constructor Create(const ABindAddress: string; const APort, AHttpsPort: Word; const APipeline: TApiPipeline;
      const AControllers: array of TApiController);
    destructor Destroy; override;
    procedure Start;
    procedure Stop(const ADrainTimeoutMs: Integer = 5000);
    function Running: Boolean;
  end;

implementation

uses
  Winapi.Windows, Horse, RhemAliceFood.Api.Core.HttpSys;

const
  ShutdownGraceMs = 5000;

constructor TRhemAliceFoodApiServer.Create(const ABindAddress: string; const APort, AHttpsPort: Word;
  const APipeline: TApiPipeline; const AControllers: array of TApiController);
var
  Controller: TApiController;
begin
  inherited Create;
  if APort = 0 then
    raise EArgumentOutOfRangeException.Create('A porta da API deve estar entre 1 e 65535.');
  FBindAddress := ABindAddress;
  FPort := APort;
  FHttpsPort := AHttpsPort;
  FPipeline := APipeline;
  FControllers := TObjectList<TApiController>.Create(True);
  for Controller in AControllers do
    FControllers.Add(Controller);
end;

destructor TRhemAliceFoodApiServer.Destroy;
begin
  Stop(ShutdownGraceMs);
  FControllers.Free;
  FPipeline.Free;
  inherited;
end;

procedure TRhemAliceFoodApiServer.Configure;
var
  Controller: TApiController;
begin
  if FConfigured then
    Exit;
  FPipeline.Install;
  THorse.Get('/health',
    procedure(Req: THorseRequest; Res: THorseResponse)
    begin
      Res.ContentType('application/json; charset=utf-8').Status(200).Send('{"status":"ok"}');
    end);
  for Controller in FControllers do
    Controller.RegisterRoutes;
  FConfigured := True;
end;

procedure TRhemAliceFoodApiServer.Start;
var
  Started: UInt64;
begin
  if Assigned(FListener) then
    Exit;
  Configure;
  FListenError := '';
  // O provider HTTP.sys bloqueia em Listen no modo console; a thread isola o ciclo de vida.
  FListener := TThread.CreateAnonymousThread(
    procedure
    begin
      try
        THorse.Listen(FPort, FBindAddress);
      except
        on E: Exception do
          FListenError := E.ClassName + ': ' + E.Message;
      end;
    end);
  FListener.FreeOnTerminate := False;
  FListener.Start;
  Started := GetTickCount64;
  while not THorse.IsRunning and (FListenError = '') and (GetTickCount64 - Started < 10000) do
    Sleep(20);
  if not THorse.IsRunning then
  begin
    FListener.WaitFor;
    FreeAndNil(FListener);
    if FListenError = '' then
      FListenError := 'timeout';
    raise EInvalidOpException.CreateFmt('Falha ao abrir http://%s:%d/ (%s).', [FBindAddress, FPort, FListenError]);
  end;
  if FHttpsPort <> 0 then
    try
      AddHttpsListener(FBindAddress, FHttpsPort);
    except
      Stop(0);
      raise;
    end;
end;

procedure TRhemAliceFoodApiServer.Stop(const ADrainTimeoutMs: Integer);
begin
  if not Assigned(FListener) then
    Exit;
  if THorse.IsRunning then
    THorse.StopListenGraceful(ADrainTimeoutMs);
  FListener.WaitFor;
  FreeAndNil(FListener);
end;

function TRhemAliceFoodApiServer.Running: Boolean;
begin
  Result := Assigned(FListener) and THorse.IsRunning;
end;

end.
