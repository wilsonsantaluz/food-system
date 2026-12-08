unit RhemAliceFood.Desktop.Orders.Gateway;

// Contrato HTTP/JSON dos pedidos e do que as janelas de pedido consultam (cardápio, mesas,
// clientes, caixa do operador). Os objetos devolvidos são do chamador.

interface

uses
  System.SysUtils, System.JSON, RhemAliceFood.Desktop.Core.Api;

type
  IOrdersGateway = interface
    ['{B8E4F1A7-3D52-4C90-8A6B-0F9D2E7C5413}']
    // tables, zones, methods, salon e delivery (cardápio resolvido).
    function Lookups: TJSONObject;
    function List: TJSONObject;
    function Order(const AOrderId: string): TJSONObject;
    function CreateOrder(const ABody: string): TJSONObject;
    // POST de ação em .../orders/{id}<ASuffix>; If-Match quando AVersion > 0.
    function Action(const AOrderId, ASuffix, ABody: string; const AVersion: Integer): TJSONObject;
    procedure Print(const AOrderId, AKind: string);
    function ItemOptions(const AProductId: string): TJSONObject;
    procedure AddItem(const AOrderId, ABody: string);
    function AddPayment(const AOrderId, ABody: string): TJSONObject;
    function HasOpenCash: Boolean;
    function SearchCustomers(const AText: string; const APageSize: Integer): TJSONObject;
    function CustomerAddresses(const ACustomerId: string): TJSONObject;
    function CustomerAccount(const ACustomerId: string): TJSONObject;
    // Maquininha: opções da filial, cobranças do pedido ({data}), nova cobrança e comandos.
    function CardOptions: TJSONObject;
    function CardPayments(const AOrderId: string): TJSONObject;
    function StartCardPayment(const AOrderId, ABody: string): TJSONObject;
    function CardCommand(const AId, AVerb: string): TJSONObject;
  end;

  THttpOrdersGateway = class(TInterfacedObject, IOrdersGateway)
  private
    FClient: TApiClient;
    FToken, FCompany, FBase: string;
    function OrderPath(const AOrderId, ASuffix: string): string;
  public
    constructor Create(const AClient: TApiClient; const AToken, ACompanyId, AEstablishmentId: string);
    function Lookups: TJSONObject;
    function List: TJSONObject;
    function Order(const AOrderId: string): TJSONObject;
    function CreateOrder(const ABody: string): TJSONObject;
    function Action(const AOrderId, ASuffix, ABody: string; const AVersion: Integer): TJSONObject;
    procedure Print(const AOrderId, AKind: string);
    function ItemOptions(const AProductId: string): TJSONObject;
    procedure AddItem(const AOrderId, ABody: string);
    function AddPayment(const AOrderId, ABody: string): TJSONObject;
    function HasOpenCash: Boolean;
    function SearchCustomers(const AText: string; const APageSize: Integer): TJSONObject;
    function CustomerAddresses(const ACustomerId: string): TJSONObject;
    function CustomerAccount(const ACustomerId: string): TJSONObject;
    // Maquininha: opções da filial, cobranças do pedido ({data}), nova cobrança e comandos.
    function CardOptions: TJSONObject;
    function CardPayments(const AOrderId: string): TJSONObject;
    function StartCardPayment(const AOrderId, ABody: string): TJSONObject;
    function CardCommand(const AId, AVerb: string): TJSONObject;
  end;

// Fotografia da sessão; nil sem login ou sem filial.
function NewOrdersGateway(const ASession: TDesktopSession): IOrdersGateway;

implementation

uses
  System.NetEncoding;

function NewOrdersGateway(const ASession: TDesktopSession): IOrdersGateway;
begin
  if (ASession = nil) or (ASession.Token = '') or (ASession.EstablishmentId = '') then
    Exit(nil);
  Result := THttpOrdersGateway.Create(ASession.Client, ASession.Token, ASession.CompanyId, ASession.EstablishmentId);
end;

constructor THttpOrdersGateway.Create(const AClient: TApiClient; const AToken, ACompanyId, AEstablishmentId: string);
begin
  inherited Create;
  FClient := AClient;
  FToken := AToken;
  FCompany := '/v1/companies/' + ACompanyId;
  FBase := '/v1/establishments/' + AEstablishmentId;
end;

function THttpOrdersGateway.OrderPath(const AOrderId, ASuffix: string): string;
begin
  Result := FBase + '/orders/' + AOrderId + ASuffix;
end;

function THttpOrdersGateway.Lookups: TJSONObject;
begin
  Result := TJSONObject.Create;
  try
    Result.AddPair('tables', FClient.Get(FToken, FBase + '/tables?page_size=100&active=true'));
    Result.AddPair('zones', FClient.Get(FToken, FBase + '/delivery-zones?page_size=100&active=true'));
    Result.AddPair('methods', FClient.Get(FToken, FCompany + '/payment-methods?page_size=100&active=true'));
    Result.AddPair('salon', FClient.Get(FToken, FBase + '/menu-view?channel=salon'));
    Result.AddPair('delivery', FClient.Get(FToken, FBase + '/menu-view?channel=delivery'));
  except
    Result.Free;
    raise;
  end;
end;

function THttpOrdersGateway.List: TJSONObject;
begin
  Result := FClient.Get(FToken, FBase + '/orders');
end;

function THttpOrdersGateway.Order(const AOrderId: string): TJSONObject;
begin
  Result := FClient.Get(FToken, OrderPath(AOrderId, ''));
end;

function THttpOrdersGateway.CreateOrder(const ABody: string): TJSONObject;
begin
  Result := FClient.Post(FToken, FBase + '/orders', ABody);
end;

function THttpOrdersGateway.Action(const AOrderId, ASuffix, ABody: string; const AVersion: Integer): TJSONObject;
begin
  Result := FClient.PostAction(FToken, OrderPath(AOrderId, ASuffix), ABody, AVersion);
end;

procedure THttpOrdersGateway.Print(const AOrderId, AKind: string);
begin
  FClient.Post(FToken, OrderPath(AOrderId, '/print'), '{"kind":"' + AKind + '"}').Free;
end;

function THttpOrdersGateway.ItemOptions(const AProductId: string): TJSONObject;
begin
  Result := FClient.Get(FToken, FBase + '/order-options/' + AProductId);
end;

procedure THttpOrdersGateway.AddItem(const AOrderId, ABody: string);
begin
  FClient.Post(FToken, OrderPath(AOrderId, '/items'), ABody).Free;
end;

function THttpOrdersGateway.AddPayment(const AOrderId, ABody: string): TJSONObject;
begin
  Result := FClient.Post(FToken, OrderPath(AOrderId, '/payments'), ABody);
end;

function THttpOrdersGateway.HasOpenCash: Boolean;
var
  Current: TJSONObject;
begin
  Current := FClient.TryGet(FToken, FBase + '/cash-sessions/current');
  Result := Current <> nil;
  Current.Free;
end;

function THttpOrdersGateway.SearchCustomers(const AText: string; const APageSize: Integer): TJSONObject;
begin
  Result := FClient.Get(FToken, FCompany + '/customers?page_size=' + IntToStr(APageSize) + '&active=true&q=' +
    TNetEncoding.URL.Encode(Trim(AText)));
end;

function THttpOrdersGateway.CustomerAddresses(const ACustomerId: string): TJSONObject;
begin
  Result := FClient.Get(FToken, FCompany + '/customer-addresses?page_size=50&active=true&customer_id=' + ACustomerId);
end;

function THttpOrdersGateway.CustomerAccount(const ACustomerId: string): TJSONObject;
begin
  Result := FClient.Get(FToken, FCompany + '/customers/' + ACustomerId + '/account?limit=1');
end;

function THttpOrdersGateway.CardOptions: TJSONObject;
begin
  Result := FClient.Get(FToken, FBase + '/payment-integration/options');
end;

function THttpOrdersGateway.CardPayments(const AOrderId: string): TJSONObject;
begin
  Result := FClient.Get(FToken, FBase + '/card-payments?order_id=' + AOrderId);
end;

function THttpOrdersGateway.StartCardPayment(const AOrderId, ABody: string): TJSONObject;
begin
  Result := FClient.Post(FToken, OrderPath(AOrderId, '/card-payments'), ABody);
end;

function THttpOrdersGateway.CardCommand(const AId, AVerb: string): TJSONObject;
begin
  Result := FClient.Post(FToken, FBase + '/card-payments/' + AId + '/' + AVerb, '{}');
end;

end.
