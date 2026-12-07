unit RhemAliceFood.Desktop.Identity.Gateway;

// Contrato HTTP/JSON das operações sem sessão: primeiro administrador e recuperação de senha.

interface

uses
  System.SysUtils, System.JSON, RhemAliceFood.Desktop.Core.Api;

type
  IIdentityGateway = interface
    ['{9C41E7A5-2B80-4F6D-B3A2-5D97E1C04B68}']
    function AdministratorRequired: Boolean;
    procedure CreateAdministrator(const ABody: string);
    procedure ForgotPassword(const ABody: string);
    procedure ResetPassword(const ABody: string);
  end;

  THttpIdentityGateway = class(TInterfacedObject, IIdentityGateway)
  private
    FClient: TApiClient;
  public
    constructor Create(const AClient: TApiClient);
    function AdministratorRequired: Boolean;
    procedure CreateAdministrator(const ABody: string);
    procedure ForgotPassword(const ABody: string);
    procedure ResetPassword(const ABody: string);
  end;

// nil sem cliente.
function NewIdentityGateway(const AClient: TApiClient): IIdentityGateway;

implementation

function NewIdentityGateway(const AClient: TApiClient): IIdentityGateway;
begin
  if AClient = nil then
    Exit(nil);
  Result := THttpIdentityGateway.Create(AClient);
end;

constructor THttpIdentityGateway.Create(const AClient: TApiClient);
begin
  inherited Create;
  FClient := AClient;
end;

function THttpIdentityGateway.AdministratorRequired: Boolean;
var
  Status: TJSONObject;
begin
  Status := FClient.Get('', '/v1/setup');
  try
    Result := JsonBool(Status, 'administrator_required');
  finally
    Status.Free;
  end;
end;

procedure THttpIdentityGateway.CreateAdministrator(const ABody: string);
begin
  FClient.Post('', '/v1/setup/administrator', ABody).Free;
end;

procedure THttpIdentityGateway.ForgotPassword(const ABody: string);
begin
  FClient.Post('', '/v1/password/forgot', ABody).Free;
end;

procedure THttpIdentityGateway.ResetPassword(const ABody: string);
begin
  FClient.Post('', '/v1/password/reset', ABody).Free;
end;

end.
