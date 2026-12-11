unit RhemAliceFood.Desktop.Onboarding.Gateway;

// Contrato HTTP/JSON do assistente inicial: cria grupo, empresa, filial, ambiente, mesas e cartões-comanda
// pelas mesmas rotas que o restante do sistema usa (nada de regra aqui).

interface

uses
  System.SysUtils, System.JSON, RhemAliceFood.Desktop.Core.Api;

type
  IOnboardingGateway = interface
    ['{4B7E2D91-6C3A-4F08-A5D1-8E92B0C7F314}']
    // Cada Create devolve o id gerado pelo servidor.
    function CreateGroup(const AName: string): string;
    function CreateCompany(const AGroupId, AName: string): string;
    function CreateEstablishment(const ACompanyId, AName: string): string;
    function CreateRoom(const AEstablishmentId, AName: string): string;
    procedure CreateTable(const AEstablishmentId, ARoomId, AIdentification: string);
    procedure CreateTabCards(const AEstablishmentId, APrefix: string; const AFrom, ATo, AWidth: Integer);
    // Restaurante de demonstração (cardápio, fotos, salão e mesas); repetir não duplica.
    procedure LoadDemo;
    // Terminal (tablet) da filial e o código de pareamento de uso único que ele digita.
    function CreateTerminal(const AEstablishmentId, AName: string): string;
    function NewPairingCode(const AEstablishmentId, ATerminalId: string): string;
  end;

  THttpOnboardingGateway = class(TInterfacedObject, IOnboardingGateway)
  private
    FClient: TApiClient;
    FToken: string;
    function CreateAndGetId(const APath, ABody: string): string;
  public
    constructor Create(const AClient: TApiClient; const AToken: string);
    function CreateGroup(const AName: string): string;
    function CreateCompany(const AGroupId, AName: string): string;
    function CreateEstablishment(const ACompanyId, AName: string): string;
    function CreateRoom(const AEstablishmentId, AName: string): string;
    procedure CreateTable(const AEstablishmentId, ARoomId, AIdentification: string);
    procedure CreateTabCards(const AEstablishmentId, APrefix: string; const AFrom, ATo, AWidth: Integer);
    procedure LoadDemo;
    function CreateTerminal(const AEstablishmentId, AName: string): string;
    function NewPairingCode(const AEstablishmentId, ATerminalId: string): string;
  end;

// Fotografia da sessão; nil sem login.
function NewOnboardingGateway(const ASession: TDesktopSession): IOnboardingGateway;

implementation

function JsonBody(const ANames, AValues: array of string): string;
var
  Body: TJSONObject;
  I: Integer;
begin
  Body := TJSONObject.Create;
  try
    for I := 0 to High(ANames) do
      Body.AddPair(ANames[I], AValues[I]);
    Result := Body.ToJSON;
  finally
    Body.Free;
  end;
end;

function NewOnboardingGateway(const ASession: TDesktopSession): IOnboardingGateway;
begin
  if (ASession = nil) or (ASession.Token = '') then
    Exit(nil);
  Result := THttpOnboardingGateway.Create(ASession.Client, ASession.Token);
end;

constructor THttpOnboardingGateway.Create(const AClient: TApiClient; const AToken: string);
begin
  inherited Create;
  FClient := AClient;
  FToken := AToken;
end;

function THttpOnboardingGateway.CreateAndGetId(const APath, ABody: string): string;
var
  Created: TJSONObject;
begin
  Created := FClient.Post(FToken, APath, ABody);
  try
    Result := JsonText(Created, 'id');
  finally
    Created.Free;
  end;
end;

function THttpOnboardingGateway.CreateGroup(const AName: string): string;
begin
  Result := CreateAndGetId('/v1/economic-groups', JsonBody(['name'], [AName]));
end;

function THttpOnboardingGateway.CreateCompany(const AGroupId, AName: string): string;
begin
  Result := CreateAndGetId('/v1/companies', JsonBody(['name', 'economic_group_id'], [AName, AGroupId]));
end;

function THttpOnboardingGateway.CreateEstablishment(const ACompanyId, AName: string): string;
begin
  Result := CreateAndGetId('/v1/establishments', JsonBody(['name', 'company_id'], [AName, ACompanyId]));
end;

function THttpOnboardingGateway.CreateRoom(const AEstablishmentId, AName: string): string;
begin
  Result := CreateAndGetId('/v1/establishments/' + AEstablishmentId + '/rooms', JsonBody(['name'], [AName]));
end;

procedure THttpOnboardingGateway.CreateTable(const AEstablishmentId, ARoomId, AIdentification: string);
begin
  CreateAndGetId('/v1/establishments/' + AEstablishmentId + '/tables',
    JsonBody(['room_id', 'identification'], [ARoomId, AIdentification]));
end;

function THttpOnboardingGateway.CreateTerminal(const AEstablishmentId, AName: string): string;
begin
  Result := CreateAndGetId('/v1/establishments/' + AEstablishmentId + '/table-terminals', JsonBody(['name'], [AName]));
end;

function THttpOnboardingGateway.NewPairingCode(const AEstablishmentId, ATerminalId: string): string;
var
  Created: TJSONObject;
begin
  Created := FClient.Post(FToken, '/v1/establishments/' + AEstablishmentId + '/table-terminals/' + ATerminalId +
    '/pairing-code', '{}');
  try
    Result := JsonText(Created, 'code');
  finally
    Created.Free;
  end;
end;

procedure THttpOnboardingGateway.LoadDemo;
var
  Loaded: TJSONObject;
begin
  Loaded := FClient.Post(FToken, '/v1/installation/demo-data', '{}');
  Loaded.Free;
end;

procedure THttpOnboardingGateway.CreateTabCards(const AEstablishmentId, APrefix: string;
  const AFrom, ATo, AWidth: Integer);
var
  Body: TJSONObject;
  Created: TJSONObject;
begin
  Body := TJSONObject.Create;
  try
    Body.AddPair('prefix', APrefix);
    Body.AddPair('from_number', TJSONNumber.Create(AFrom));
    Body.AddPair('to_number', TJSONNumber.Create(ATo));
    Body.AddPair('width', TJSONNumber.Create(AWidth));
    Created := FClient.Post(FToken, '/v1/establishments/' + AEstablishmentId + '/tab-card-batches', Body.ToJSON);
    Created.Free;
  finally
    Body.Free;
  end;
end;

end.
