unit RhemAliceFood.Desktop.Reports.Gateway;

// Consultas do dashboard da filial.

interface

uses
  System.SysUtils, System.JSON, RhemAliceFood.Desktop.Core.Api;

type
  IDashboardGateway = interface
    ['{5D8B2F90-7A13-4E6C-8C45-B1F29D06A7E3}']
    // rooms e tables, orders, e cash (objeto ou null = fechado), conforme as permissões.
    function Load(const AReadFloor, AReadOrders, ACash: Boolean): TJSONObject;
  end;

  THttpDashboardGateway = class(TInterfacedObject, IDashboardGateway)
  private
    FClient: TApiClient;
    FToken, FBase: string;
  public
    constructor Create(const AClient: TApiClient; const AToken, AEstablishmentId: string);
    function Load(const AReadFloor, AReadOrders, ACash: Boolean): TJSONObject;
  end;

// Fotografia da sessão; nil sem login.
function NewDashboardGateway(const ASession: TDesktopSession): IDashboardGateway;

implementation

function NewDashboardGateway(const ASession: TDesktopSession): IDashboardGateway;
begin
  if (ASession = nil) or (ASession.Token = '') then
    Exit(nil);
  Result := THttpDashboardGateway.Create(ASession.Client, ASession.Token, ASession.EstablishmentId);
end;

constructor THttpDashboardGateway.Create(const AClient: TApiClient; const AToken, AEstablishmentId: string);
begin
  inherited Create;
  FClient := AClient;
  FToken := AToken;
  FBase := '/v1/establishments/' + AEstablishmentId;
end;

function THttpDashboardGateway.Load(const AReadFloor, AReadOrders, ACash: Boolean): TJSONObject;
var
  Cash: TJSONObject;
begin
  Result := TJSONObject.Create;
  try
    if AReadFloor then
    begin
      Result.AddPair('rooms', FClient.Get(FToken, FBase + '/rooms?page_size=100&active=true'));
      Result.AddPair('tables', FClient.Get(FToken, FBase + '/tables?page_size=100&active=true'));
    end;
    // A lista traz os pedidos em andamento e todos os de hoje.
    if AReadOrders then
      Result.AddPair('orders', FClient.Get(FToken, FBase + '/orders'));
    if ACash then
    begin
      Cash := FClient.TryGet(FToken, FBase + '/cash-sessions/current');
      if Cash = nil then
        Result.AddPair('cash', TJSONNull.Create)
      else
        Result.AddPair('cash', Cash);
    end;
  except
    Result.Free;
    raise;
  end;
end;

end.
