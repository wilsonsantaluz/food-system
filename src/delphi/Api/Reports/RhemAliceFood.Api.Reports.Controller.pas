unit RhemAliceFood.Api.Reports.Controller;

// Relatório de vendas (somente leitura) do console administrativo.
//   GET /v1/establishments/{e}/reports/sales?from=YYYY-MM-DD&to=YYYY-MM-DD
// O escopo empresa/filial vem da rota autenticada; o serviço exige orders.read. Os limites de
// data são opcionais e, quando ausentes, o serviço aplica os últimos 30 dias inclusivos.

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TReportsController = class(TApiController)
  private
    procedure Sales(Req: THorseRequest; Res: THorseResponse);
  public
    procedure RegisterRoutes; override;
  end;

implementation

uses
  System.SysUtils, System.JSON, RhemAliceFood.Api.Common, RhemAliceFood.Api.Core.RequestContext,
  RhemAliceFood.Application.Services.Reports;

const
  Base = '/v1/establishments/:establishment_id/reports';

function Service(const ARequest: THorseRequest): TReportsService;
begin
  Result := TApiScope.Resolve<TReportsService>(ARequest);
end;

procedure TReportsController.RegisterRoutes;
begin
  THorse.Get(Base + '/sales', Sales);
end;

procedure TReportsController.Sales(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Item: TSalesReport;
  Channel: TSalesChannelTotal;
  Payment: TSalesPaymentTotal;
  Product: TSalesProductTotal;
  Daily: TSalesDailyTotal;
  Category: TSalesCategoryTotal;
  ChannelData, PaymentData, ProductData, DailyData, CategoryData: TJSONArray;
  Node, Body: TJSONObject;
begin
  Context := TApiRequestContext.Current(Req);
  Item := Service(Req).Sales(BearerToken(Req), Req.Params['establishment_id'],
    QueryValue(Req, 'from'), QueryValue(Req, 'to'), Context.RequestId, Context.RemoteIp);

  Body := TJSONObject.Create;
  Body.AddPair('from', Item.FromDate);
  Body.AddPair('to', Item.ToDate);
  Body.AddPair('orders_count', TJSONNumber.Create(Item.OrdersCount));
  Body.AddPair('items_count', TJSONNumber.Create(Item.ItemsCount));
  Body.AddPair('gross_cents', TJSONNumber.Create(Item.GrossCents));
  Body.AddPair('paid_cents', TJSONNumber.Create(Item.PaidCents));
  Body.AddPair('open_cents', TJSONNumber.Create(Item.OpenCents));
  Body.AddPair('average_ticket_cents', TJSONNumber.Create(Item.AverageTicketCents));

  ChannelData := TJSONArray.Create;
  for Channel in Item.ByChannel do
  begin
    Node := TJSONObject.Create;
    Node.AddPair('channel', Channel.Channel);
    Node.AddPair('orders', TJSONNumber.Create(Channel.Orders));
    Node.AddPair('total_cents', TJSONNumber.Create(Channel.TotalCents));
    ChannelData.AddElement(Node);
  end;
  Body.AddPair('by_channel', ChannelData);

  // Série diária e faturamento por categoria: alimentam os gráficos do painel administrativo.
  DailyData := TJSONArray.Create;
  for Daily in Item.ByDay do
  begin
    Node := TJSONObject.Create;
    Node.AddPair('business_date', Daily.BusinessDate);
    Node.AddPair('orders', TJSONNumber.Create(Daily.Orders));
    Node.AddPair('total_cents', TJSONNumber.Create(Daily.TotalCents));
    DailyData.AddElement(Node);
  end;
  Body.AddPair('daily', DailyData);

  CategoryData := TJSONArray.Create;
  for Category in Item.ByCategory do
  begin
    Node := TJSONObject.Create;
    Node.AddPair('category_id', Category.CategoryId);
    Node.AddPair('category_name', Category.CategoryName);
    Node.AddPair('quantity_milli', TJSONNumber.Create(Category.QuantityMilli));
    Node.AddPair('total_cents', TJSONNumber.Create(Category.TotalCents));
    CategoryData.AddElement(Node);
  end;
  Body.AddPair('by_category', CategoryData);

  PaymentData := TJSONArray.Create;
  for Payment in Item.ByPayment do
  begin
    Node := TJSONObject.Create;
    Node.AddPair('payment_method_id', Payment.PaymentMethodId);
    Node.AddPair('name', Payment.Name);
    Node.AddPair('count', TJSONNumber.Create(Payment.Count));
    Node.AddPair('total_cents', TJSONNumber.Create(Payment.TotalCents));
    PaymentData.AddElement(Node);
  end;
  Body.AddPair('by_payment', PaymentData);

  ProductData := TJSONArray.Create;
  for Product in Item.TopProducts do
  begin
    Node := TJSONObject.Create;
    Node.AddPair('product_id', Product.ProductId);
    Node.AddPair('product_code', Product.ProductCode);
    Node.AddPair('product_description', Product.ProductDescription);
    Node.AddPair('quantity_milli', TJSONNumber.Create(Product.QuantityMilli));
    Node.AddPair('total_cents', TJSONNumber.Create(Product.TotalCents));
    ProductData.AddElement(Node);
  end;
  Body.AddPair('top_products', ProductData);

  WriteJson(Res, 200, Body);
end;

end.
