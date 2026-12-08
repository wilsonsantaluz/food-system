unit RhemAliceFood.Desktop.Catalog.MenusGateway;

// Contrato HTTP/JSON de cardápios, itens, preços e prévia. Objetos devolvidos são do chamador.

interface

uses
  System.SysUtils, System.JSON, RhemAliceFood.Desktop.Core.Api;

type
  IMenusGateway = interface
    ['{91D4A7C3-5E28-4B6F-8C10-2A7F6D3B9E54}']
    // menus, products, items (meta), prices (meta), salon e delivery (prévia resolvida).
    function Lookups(const AAtUtc: string): TJSONObject;
    function Items: TJSONObject;
    function Preview(const AChannel, AAtUtc: string): TJSONObject;
  end;

  THttpMenusGateway = class(TInterfacedObject, IMenusGateway)
  private
    FClient: TApiClient;
    FToken, FCompany, FBase: string;
  public
    constructor Create(const AClient: TApiClient; const AToken, ACompanyId, AEstablishmentId: string);
    function Lookups(const AAtUtc: string): TJSONObject;
    function Items: TJSONObject;
    function Preview(const AChannel, AAtUtc: string): TJSONObject;
  end;

// Fotografia da sessão; nil sem login ou sem filial.
function NewMenusGateway(const ASession: TDesktopSession): IMenusGateway;

implementation

function NewMenusGateway(const ASession: TDesktopSession): IMenusGateway;
begin
  if (ASession = nil) or (ASession.Token = '') or (ASession.EstablishmentId = '') then
    Exit(nil);
  Result := THttpMenusGateway.Create(ASession.Client, ASession.Token, ASession.CompanyId, ASession.EstablishmentId);
end;

constructor THttpMenusGateway.Create(const AClient: TApiClient; const AToken, ACompanyId, AEstablishmentId: string);
begin
  inherited Create;
  FClient := AClient;
  FToken := AToken;
  FCompany := '/v1/companies/' + ACompanyId + '/';
  FBase := '/v1/establishments/' + AEstablishmentId + '/';
end;

function THttpMenusGateway.Lookups(const AAtUtc: string): TJSONObject;
begin
  Result := TJSONObject.Create;
  try
    Result.AddPair('menus', FClient.Get(FToken, FBase + 'menus?page_size=100'));
    Result.AddPair('products', FClient.Get(FToken, FCompany + 'products?page_size=100&active=true'));
    Result.AddPair('items', FClient.Get(FToken, FBase + 'menu-items?page_size=1'));
    Result.AddPair('prices', FClient.Get(FToken, FBase + 'prices?page_size=1'));
    Result.AddPair('salon', Preview('salon', AAtUtc));
    Result.AddPair('delivery', Preview('delivery', AAtUtc));
  except
    Result.Free;
    raise;
  end;
end;

function THttpMenusGateway.Items: TJSONObject;
begin
  Result := FClient.Get(FToken, FBase + 'menu-items?page_size=100');
end;

function THttpMenusGateway.Preview(const AChannel, AAtUtc: string): TJSONObject;
begin
  Result := FClient.Get(FToken, FBase + 'menu-view?channel=' + AChannel + '&at=' + AAtUtc);
end;

end.
