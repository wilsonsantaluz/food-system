unit RhemAliceFood.Infrastructure.Reports.Repository;

// Persistência do relatório de vendas. SQL agregado e parametrizado, somente leitura, na mesma
// conexão/transação curta do serviço. O período é aplicado sobre orders.business_date (data
// comercial local, VARCHAR(10) ISO), comparado como texto e de forma inclusiva. Somente
// pedidos não cancelados entram; linhas de item canceladas são desconsideradas.

interface

uses
  System.SysUtils, FireDAC.Comp.Client,
  RhemAliceFood.Application.Reports.Types,
  RhemAliceFood.Application.Reports.Ports;

type
  TSalesReportRepository = class(TInterfacedObject, ISalesReportRepository)
  private
    FConnection: TFDConnection;
    function NewQuery(const ASql: string): TFDQuery;
    procedure BindPeriod(const Q: TFDQuery; const AEstablishmentId, AFrom, ATo: string);
  public
    constructor Create(const AConnection: TFDConnection);
    function ResolveEstablishment(const AEstablishmentId: string; out ACompanyId: string): Boolean;
    function Sales(const AEstablishmentId, AFrom, ATo: string): TSalesReport;
  end;

implementation

const
  // Filtro comum: filial autenticada, período inclusivo e pedidos não cancelados.
  OrdersFilter = 'WHERE o.establishment_id = :e AND o.business_date BETWEEN :from AND :to ' +
    'AND o.status <> ''cancelled'' ';

constructor TSalesReportRepository.Create(const AConnection: TFDConnection);
begin
  inherited Create;
  FConnection := AConnection;
end;

function TSalesReportRepository.NewQuery(const ASql: string): TFDQuery;
begin
  Result := TFDQuery.Create(nil);
  Result.Connection := FConnection;
  Result.SQL.Text := ASql;
end;

function TSalesReportRepository.ResolveEstablishment(const AEstablishmentId: string;
  out ACompanyId: string): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewQuery('SELECT company_id FROM establishments WHERE id = :id');
  try
    Q.ParamByName('id').AsString := AEstablishmentId;
    Q.Open;
    Result := not Q.Eof;
    if Result then
      ACompanyId := Q.FieldByName('company_id').AsString;
  finally
    Q.Free;
  end;
end;

procedure TSalesReportRepository.BindPeriod(const Q: TFDQuery;
  const AEstablishmentId, AFrom, ATo: string);
begin
  Q.ParamByName('e').AsString := AEstablishmentId;
  Q.ParamByName('from').AsString := AFrom;
  Q.ParamByName('to').AsString := ATo;
end;

function TSalesReportRepository.Sales(const AEstablishmentId, AFrom,
  ATo: string): TSalesReport;
var
  Q: TFDQuery;
  ChannelItem: TSalesChannelTotal;
  PaymentItem: TSalesPaymentTotal;
  ProductItem: TSalesProductTotal;
  DailyItem: TSalesDailyTotal;
  CategoryItem: TSalesCategoryTotal;
begin
  Result := Default(TSalesReport);

  // Totais dos pedidos. paid_cents guarda o valor entregue e change_cents o troco devolvido:
  // o valor efetivamente recebido é paid_cents - change_cents. O saldo em aberto é o que resta
  // do total do pedido depois do recebido, nunca negativo.
  Q := NewQuery('SELECT COUNT(*) AS orders_count, ' +
    'COALESCE(SUM(o.total_cents), 0) AS gross_cents, ' +
    'COALESCE(SUM(o.paid_cents - o.change_cents), 0) AS paid_cents, ' +
    'COALESCE(SUM(CASE WHEN o.total_cents > o.paid_cents - o.change_cents ' +
    'THEN o.total_cents - (o.paid_cents - o.change_cents) ELSE 0 END), 0) AS open_cents ' +
    'FROM orders o ' + OrdersFilter);
  try
    BindPeriod(Q, AEstablishmentId, AFrom, ATo);
    Q.Open;
    if not Q.Eof then
    begin
      Result.OrdersCount := Q.FieldByName('orders_count').AsInteger;
      Result.GrossCents := Q.FieldByName('gross_cents').AsLargeInt;
      Result.PaidCents := Q.FieldByName('paid_cents').AsLargeInt;
      Result.OpenCents := Q.FieldByName('open_cents').AsLargeInt;
    end;
  finally
    Q.Free;
  end;

  // Itens vendidos: linhas de pedidos não cancelados, desconsiderando linhas canceladas.
  Q := NewQuery('SELECT COUNT(*) AS items_count FROM order_items i ' +
    'JOIN orders o ON o.id = i.order_id ' + OrdersFilter +
    'AND i.status <> ''cancelled''');
  try
    BindPeriod(Q, AEstablishmentId, AFrom, ATo);
    Q.Open;
    if not Q.Eof then Result.ItemsCount := Q.FieldByName('items_count').AsInteger;
  finally
    Q.Free;
  end;

  // Série diária: mesma base e mesmo total bruto dos totais do período. Dias sem pedido ficam
  // ausentes da série (o cliente completa o eixo com zero, sem inventar venda).
  Q := NewQuery('SELECT o.business_date, COUNT(*) AS orders_count, ' +
    'COALESCE(SUM(o.total_cents), 0) AS total_cents FROM orders o ' + OrdersFilter +
    'GROUP BY o.business_date ORDER BY o.business_date');
  try
    BindPeriod(Q, AEstablishmentId, AFrom, ATo);
    Q.Open;
    while not Q.Eof do
    begin
      DailyItem := Default(TSalesDailyTotal);
      DailyItem.BusinessDate := Q.FieldByName('business_date').AsString;
      DailyItem.Orders := Q.FieldByName('orders_count').AsInteger;
      DailyItem.TotalCents := Q.FieldByName('total_cents').AsLargeInt;
      Result.ByDay := Result.ByDay + [DailyItem];
      Q.Next;
    end;
  finally
    Q.Free;
  end;

  // Faturamento por categoria do catálogo. A categoria é a atual do produto; pedidos antigos de
  // produtos removidos do catálogo não entram porque a associação depende do produto existente.
  Q := NewQuery('SELECT c.id AS category_id, c.name AS category_name, ' +
    'SUM(i.quantity) * 1000 AS quantity_milli, ' +
    'COALESCE(SUM(i.total_cents), 0) AS total_cents ' +
    'FROM order_items i JOIN orders o ON o.id = i.order_id ' +
    'JOIN products p ON p.id = i.product_id AND p.company_id = i.company_id ' +
    'JOIN categories c ON c.id = p.category_id AND c.company_id = p.company_id ' + OrdersFilter +
    'AND i.status <> ''cancelled'' ' +
    'GROUP BY c.id, c.name ' +
    'ORDER BY COALESCE(SUM(i.total_cents), 0) DESC, c.name');
  try
    BindPeriod(Q, AEstablishmentId, AFrom, ATo);
    Q.Open;
    while not Q.Eof do
    begin
      CategoryItem := Default(TSalesCategoryTotal);
      CategoryItem.CategoryId := Q.FieldByName('category_id').AsString;
      CategoryItem.CategoryName := Q.FieldByName('category_name').AsString;
      CategoryItem.QuantityMilli := Q.FieldByName('quantity_milli').AsLargeInt;
      CategoryItem.TotalCents := Q.FieldByName('total_cents').AsLargeInt;
      Result.ByCategory := Result.ByCategory + [CategoryItem];
      Q.Next;
    end;
  finally
    Q.Free;
  end;

  // Por canal de atendimento (salon/counter). Canais sem venda no período não aparecem.
  Q := NewQuery('SELECT o.channel, COUNT(*) AS orders_count, ' +
    'COALESCE(SUM(o.total_cents), 0) AS total_cents FROM orders o ' + OrdersFilter +
    'GROUP BY o.channel ORDER BY o.channel');
  try
    BindPeriod(Q, AEstablishmentId, AFrom, ATo);
    Q.Open;
    while not Q.Eof do
    begin
      ChannelItem := Default(TSalesChannelTotal);
      ChannelItem.Channel := Q.FieldByName('channel').AsString;
      ChannelItem.Orders := Q.FieldByName('orders_count').AsInteger;
      ChannelItem.TotalCents := Q.FieldByName('total_cents').AsLargeInt;
      Result.ByChannel := Result.ByChannel + [ChannelItem];
      Q.Next;
    end;
  finally
    Q.Free;
  end;

  // Por forma de pagamento: apenas pagamentos confirmados; estornos não entram. O total é o
  // líquido recebido (valor - troco). O nome vem do cadastro de formas de pagamento.
  Q := NewQuery('SELECT m.id AS payment_method_id, m.description AS method_name, ' +
    'COUNT(*) AS payment_count, ' +
    'COALESCE(SUM(p.amount_cents - p.change_cents), 0) AS total_cents ' +
    'FROM order_payments p JOIN orders o ON o.id = p.order_id ' +
    'JOIN payment_methods m ON m.id = p.payment_method_id ' + OrdersFilter +
    'AND p.status = ''confirmed'' ' +
    'GROUP BY m.id, m.description ' +
    'ORDER BY COALESCE(SUM(p.amount_cents - p.change_cents), 0) DESC, m.description');
  try
    BindPeriod(Q, AEstablishmentId, AFrom, ATo);
    Q.Open;
    while not Q.Eof do
    begin
      PaymentItem := Default(TSalesPaymentTotal);
      PaymentItem.PaymentMethodId := Q.FieldByName('payment_method_id').AsString;
      PaymentItem.Name := Q.FieldByName('method_name').AsString;
      PaymentItem.Count := Q.FieldByName('payment_count').AsInteger;
      PaymentItem.TotalCents := Q.FieldByName('total_cents').AsLargeInt;
      Result.ByPayment := Result.ByPayment + [PaymentItem];
      Q.Next;
    end;
  finally
    Q.Free;
  end;

  // Dez produtos de maior faturamento. Quantidade em milésimos (qtd inteira x 1000). O código
  // e a descrição vêm da linha do pedido (fotografia do momento da venda).
  Q := NewQuery('SELECT i.product_id, i.code AS product_code, ' +
    'i.description AS product_description, SUM(i.quantity) * 1000 AS quantity_milli, ' +
    'COALESCE(SUM(i.total_cents), 0) AS total_cents ' +
    'FROM order_items i JOIN orders o ON o.id = i.order_id ' + OrdersFilter +
    'AND i.status <> ''cancelled'' ' +
    'GROUP BY i.product_id, i.code, i.description ' +
    'ORDER BY COALESCE(SUM(i.total_cents), 0) DESC, SUM(i.quantity) DESC, i.description ' +
    'ROWS 10');
  try
    BindPeriod(Q, AEstablishmentId, AFrom, ATo);
    Q.Open;
    while not Q.Eof do
    begin
      ProductItem := Default(TSalesProductTotal);
      ProductItem.ProductId := Q.FieldByName('product_id').AsString;
      ProductItem.ProductCode := Q.FieldByName('product_code').AsString;
      ProductItem.ProductDescription := Q.FieldByName('product_description').AsString;
      ProductItem.QuantityMilli := Q.FieldByName('quantity_milli').AsLargeInt;
      ProductItem.TotalCents := Q.FieldByName('total_cents').AsLargeInt;
      Result.TopProducts := Result.TopProducts + [ProductItem];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

end.
