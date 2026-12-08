unit RhemAliceFood.Desktop.SelfService.Gateway;

// Contrato HTTP/JSON dos terminais (tablets e telas) e dos chamados das mesas.

interface

uses
  System.SysUtils, System.JSON, RhemAliceFood.Desktop.Core.Api;

type
  ISelfServiceGateway = interface
    ['{7B2E5D90-1C4A-4E83-A6F7-98D1C3B50E24}']
    function PairingCode(const ATerminalId: string): TJSONObject;
    // AId vazio cria; senão altera com a versão informada.
    procedure SaveTerminal(const AId, ABody: string; const AVersion: Integer);
    function ServiceRequests: TJSONObject;
    // acknowledge ou resolve.
    procedure ActOnRequest(const ARequestId, AAction: string);
  end;

  THttpSelfServiceGateway = class(TInterfacedObject, ISelfServiceGateway)
  private
    FClient: TApiClient;
    FToken, FBase: string;
  public
    constructor Create(const AClient: TApiClient; const AToken, AEstablishmentId: string);
    function PairingCode(const ATerminalId: string): TJSONObject;
    procedure SaveTerminal(const AId, ABody: string; const AVersion: Integer);
    function ServiceRequests: TJSONObject;
    procedure ActOnRequest(const ARequestId, AAction: string);
  end;

// Fotografia da sessão; nil sem login ou sem filial.
function NewSelfServiceGateway(const ASession: TDesktopSession): ISelfServiceGateway;

implementation

function NewSelfServiceGateway(const ASession: TDesktopSession): ISelfServiceGateway;
begin
  if (ASession = nil) or (ASession.Token = '') or (ASession.EstablishmentId = '') then
    Exit(nil);
  Result := THttpSelfServiceGateway.Create(ASession.Client, ASession.Token, ASession.EstablishmentId);
end;

constructor THttpSelfServiceGateway.Create(const AClient: TApiClient; const AToken, AEstablishmentId: string);
begin
  inherited Create;
  FClient := AClient;
  FToken := AToken;
  FBase := '/v1/establishments/' + AEstablishmentId + '/';
end;

function THttpSelfServiceGateway.PairingCode(const ATerminalId: string): TJSONObject;
begin
  Result := FClient.Post(FToken, FBase + 'table-terminals/' + ATerminalId + '/pairing-code', '{}');
end;

procedure THttpSelfServiceGateway.SaveTerminal(const AId, ABody: string; const AVersion: Integer);
begin
  if AId = '' then
    FClient.Post(FToken, FBase + 'table-terminals', ABody).Free
  else
    FClient.Put(FToken, FBase + 'table-terminals/' + AId, ABody, AVersion).Free;
end;

function THttpSelfServiceGateway.ServiceRequests: TJSONObject;
begin
  Result := FClient.Get(FToken, FBase + 'service-requests');
end;

procedure THttpSelfServiceGateway.ActOnRequest(const ARequestId, AAction: string);
begin
  // acknowledge/resolve respondem 200 (ação sobre registro existente), não 201.
  FClient.PostAction(FToken, FBase + 'service-requests/' + ARequestId + '/' + AAction, '{}', 0).Free;
end;

end.
