unit RhemAliceFood.Desktop.Operations.Gateway;

// Contrato HTTP/JSON de backup, e-mail e diagnóstico de implantação.

interface

uses
  System.SysUtils, System.JSON, RhemAliceFood.Desktop.Core.Api;

type
  IOperationsGateway = interface
    ['{2F6A9D41-8C3E-4B75-A1D9-6E40C7B2F538}']
    function BackupState: TJSONObject;
    function SaveBackupSettings(const ABody: string): TJSONObject;
    function RunBackup: TJSONObject;
    function RestoreBackup(const ABody: string): TJSONObject;
    function EmailSettings: TJSONObject;
    function SaveEmailSettings(const ABody: string): TJSONObject;
    function TestEmail(const ABody: string): TJSONObject;
    function Deployment: TJSONObject;
  end;

  THttpOperationsGateway = class(TInterfacedObject, IOperationsGateway)
  private
    FClient: TApiClient;
    FToken, FBase: string;
  public
    constructor Create(const AClient: TApiClient; const AToken, AEstablishmentId: string);
    function BackupState: TJSONObject;
    function SaveBackupSettings(const ABody: string): TJSONObject;
    function RunBackup: TJSONObject;
    function RestoreBackup(const ABody: string): TJSONObject;
    function EmailSettings: TJSONObject;
    function SaveEmailSettings(const ABody: string): TJSONObject;
    function TestEmail(const ABody: string): TJSONObject;
    function Deployment: TJSONObject;
  end;

// Fotografia da sessão; nil sem login ou sem filial.
function NewOperationsGateway(const ASession: TDesktopSession): IOperationsGateway;

implementation

function NewOperationsGateway(const ASession: TDesktopSession): IOperationsGateway;
begin
  if (ASession = nil) or (ASession.Token = '') or (ASession.EstablishmentId = '') then
    Exit(nil);
  Result := THttpOperationsGateway.Create(ASession.Client, ASession.Token, ASession.EstablishmentId);
end;

constructor THttpOperationsGateway.Create(const AClient: TApiClient; const AToken, AEstablishmentId: string);
begin
  inherited Create;
  FClient := AClient;
  FToken := AToken;
  FBase := '/v1/establishments/' + AEstablishmentId + '/';
end;

function THttpOperationsGateway.BackupState: TJSONObject;
begin
  Result := FClient.Get(FToken, FBase + 'backup');
end;

function THttpOperationsGateway.SaveBackupSettings(const ABody: string): TJSONObject;
begin
  Result := FClient.PutUpsert(FToken, FBase + 'backup/settings', ABody, 0);
end;

function THttpOperationsGateway.RunBackup: TJSONObject;
begin
  Result := FClient.Post(FToken, FBase + 'backup/run', '{}');
end;

function THttpOperationsGateway.RestoreBackup(const ABody: string): TJSONObject;
begin
  Result := FClient.Post(FToken, FBase + 'backup/restore', ABody);
end;

function THttpOperationsGateway.EmailSettings: TJSONObject;
begin
  Result := FClient.Get(FToken, FBase + 'notifications/smtp');
end;

function THttpOperationsGateway.SaveEmailSettings(const ABody: string): TJSONObject;
begin
  Result := FClient.PutUpsert(FToken, FBase + 'notifications/smtp', ABody, 0);
end;

function THttpOperationsGateway.TestEmail(const ABody: string): TJSONObject;
begin
  Result := FClient.Post(FToken, FBase + 'notifications/smtp/test', ABody);
end;

function THttpOperationsGateway.Deployment: TJSONObject;
begin
  Result := FClient.Get(FToken, FBase + 'deployment');
end;

end.
