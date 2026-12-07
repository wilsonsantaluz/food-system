unit RhemAliceFood.Desktop.Organization.Gateway;

// Contrato HTTP/JSON de grupos, empresas, estabelecimentos, logotipo e parâmetros fiscais.

interface

uses
  System.SysUtils, System.JSON, RhemAliceFood.Desktop.Core.Api;

type
  IOrganizationGateway = interface
    ['{C3F8A1D6-72B9-4E05-9A4C-1B6D8F2E7C93}']
    // groups, companies e establishments (primeira página de 100).
    function Lookups: TJSONObject;
    // Nil quando a empresa não tem logotipo.
    function Logo(const ACompanyId: string): TBytes;
    procedure SaveLogo(const ACompanyId, AMediaType: string; const ABytes: TBytes);
    procedure DeleteLogo(const ACompanyId: string);
    // Nil quando a filial ainda não tem parâmetros.
    function FiscalSettings(const AEstablishmentId: string): TJSONObject;
    function SaveFiscalSettings(const AEstablishmentId, ABody: string; const AVersion: Integer): TJSONObject;
    function SaveCertificate(const AEstablishmentId: string; const APfx: TBytes; const APassword: string): TJSONObject;
  end;

  THttpOrganizationGateway = class(TInterfacedObject, IOrganizationGateway)
  private
    FClient: TApiClient;
    FToken: string;
    function FiscalPath(const AEstablishmentId: string): string;
  public
    constructor Create(const AClient: TApiClient; const AToken: string);
    function Lookups: TJSONObject;
    function Logo(const ACompanyId: string): TBytes;
    procedure SaveLogo(const ACompanyId, AMediaType: string; const ABytes: TBytes);
    procedure DeleteLogo(const ACompanyId: string);
    function FiscalSettings(const AEstablishmentId: string): TJSONObject;
    function SaveFiscalSettings(const AEstablishmentId, ABody: string; const AVersion: Integer): TJSONObject;
    function SaveCertificate(const AEstablishmentId: string; const APfx: TBytes; const APassword: string): TJSONObject;
  end;

// Fotografia da sessão; nil sem login.
function NewOrganizationGateway(const ASession: TDesktopSession): IOrganizationGateway;

// Rota de um cadastro em grade (escopo da instalação).
function OrganizationRoute(const AResource: string): string;

implementation

function NewOrganizationGateway(const ASession: TDesktopSession): IOrganizationGateway;
begin
  if (ASession = nil) or (ASession.Token = '') then
    Exit(nil);
  Result := THttpOrganizationGateway.Create(ASession.Client, ASession.Token);
end;

constructor THttpOrganizationGateway.Create(const AClient: TApiClient; const AToken: string);
begin
  inherited Create;
  FClient := AClient;
  FToken := AToken;
end;

function THttpOrganizationGateway.Lookups: TJSONObject;
begin
  Result := TJSONObject.Create;
  try
    Result.AddPair('groups', FClient.Get(FToken, '/v1/economic-groups?page_size=100'));
    Result.AddPair('companies', FClient.Get(FToken, '/v1/companies?page_size=100'));
    Result.AddPair('establishments', FClient.Get(FToken, '/v1/establishments?page_size=100'));
  except
    Result.Free;
    raise;
  end;
end;

function THttpOrganizationGateway.Logo(const ACompanyId: string): TBytes;
begin
  // 404: empresa sem logotipo (sem exceção, para o depurador não parar).
  if not FClient.TryGetBytes(FToken, '/v1/companies/' + ACompanyId + '/logo', Result) then
    Result := nil;
end;

procedure THttpOrganizationGateway.SaveLogo(const ACompanyId, AMediaType: string; const ABytes: TBytes);
var
  Body: TJSONObject;
begin
  Body := TJSONObject.Create.AddPair('media_type', AMediaType).AddPair('data_base64', EncodeBase64(ABytes));
  try
    FClient.PutNoContent(FToken, '/v1/companies/' + ACompanyId + '/logo', Body.ToJSON);
  finally
    Body.Free;
  end;
end;

procedure THttpOrganizationGateway.DeleteLogo(const ACompanyId: string);
begin
  FClient.Delete(FToken, '/v1/companies/' + ACompanyId + '/logo');
end;

function THttpOrganizationGateway.FiscalPath(const AEstablishmentId: string): string;
begin
  Result := '/v1/establishments/' + AEstablishmentId + '/fiscal-settings';
end;

function THttpOrganizationGateway.FiscalSettings(const AEstablishmentId: string): TJSONObject;
begin
  Result := FClient.TryGet(FToken, FiscalPath(AEstablishmentId));
end;

function THttpOrganizationGateway.SaveFiscalSettings(const AEstablishmentId, ABody: string;
  const AVersion: Integer): TJSONObject;
begin
  Result := FClient.PutUpsert(FToken, FiscalPath(AEstablishmentId), ABody, AVersion);
end;

function THttpOrganizationGateway.SaveCertificate(const AEstablishmentId: string; const APfx: TBytes;
  const APassword: string): TJSONObject;
var
  Body: TJSONObject;
begin
  Body := TJSONObject.Create;
  try
    Body.AddPair('pfx_base64', EncodeBase64(APfx));
    Body.AddPair('password', APassword);
    Result := FClient.PutUpsert(FToken, FiscalPath(AEstablishmentId) + '/certificate', Body.ToJSON, 0);
  finally
    Body.Free;
  end;
end;

function OrganizationRoute(const AResource: string): string;
begin
  Result := '/v1/' + AResource;
end;

end.
