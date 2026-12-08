unit RhemAliceFood.Api.Operations.Module;

// Composição da administração da instalação: um adaptador por requisição.

interface

uses
  System.SysUtils, Horse, RhemAliceFood.Api.Modules;

type
  TOperationsModule = class
  public
    // Devolve o registro das factories no escopo de cada requisição.
    class function Compose(const AContext: TModuleContext): TProc<THorseRequest>; static;
  end;

implementation

uses
  RhemAliceFood.Application.Operations.Ports,
  RhemAliceFood.Infrastructure.Operations.Adapters, RhemAliceFood.Infrastructure.Operations.Updates,
  RhemAliceFood.Infrastructure.Operations.Support;

class function TOperationsModule.Compose(const AContext: TModuleContext): TProc<THorseRequest>;
begin
  Result :=
    procedure(ARequest: THorseRequest)
    begin
      ARequest.Services.AddFactory(TBackupControl,
        function: TObject
        begin
          Result := TLocalBackupControl.Create;
        end);
      ARequest.Services.AddFactory(TMailControl,
        function: TObject
        begin
          Result := TLocalMailControl.Create;
        end);
      ARequest.Services.AddFactory(TUpdateCheck,
        function: TObject
        begin
          Result := TReleaseUpdateCheck.Create;
        end);
      ARequest.Services.AddFactory(TSupportDesk,
        function: TObject
        begin
          Result := TRemoteSupportDesk.Create;
        end);
      ARequest.Services.AddFactory(TDeploymentProbe,
        function: TObject
        begin
          Result := TLocalDeploymentProbe.Create;
        end);
    end;
end;

end.
