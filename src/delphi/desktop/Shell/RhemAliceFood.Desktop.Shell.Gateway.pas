unit RhemAliceFood.Desktop.Shell.Gateway;

// Sessão do usuário na API: contextos e encerramento.

interface

uses
  System.SysUtils, System.JSON, RhemAliceFood.Desktop.Core.Api;

type
  IShellGateway = interface
    ['{A6F0C372-94D1-4B58-8E2A-37C5D9B10F46}']
    function Contexts(const AToken: string): TJSONObject;
    procedure SignOut(const AToken: string);
  end;

// nil sem cliente.
function NewShellGateway(const AClient: TApiClient): IShellGateway;

implementation

type
  THttpShellGateway = class(TInterfacedObject, IShellGateway)
  private
    FClient: TApiClient;
  public
    constructor Create(const AClient: TApiClient);
    function Contexts(const AToken: string): TJSONObject;
    procedure SignOut(const AToken: string);
  end;

function NewShellGateway(const AClient: TApiClient): IShellGateway;
begin
  if AClient = nil then
    Exit(nil);
  Result := THttpShellGateway.Create(AClient);
end;

constructor THttpShellGateway.Create(const AClient: TApiClient);
begin
  inherited Create;
  FClient := AClient;
end;

function THttpShellGateway.Contexts(const AToken: string): TJSONObject;
begin
  Result := FClient.Get(AToken, '/v1/me/contexts');
end;

procedure THttpShellGateway.SignOut(const AToken: string);
begin
  FClient.Delete(AToken, '/v1/sessions/current');
end;

end.
