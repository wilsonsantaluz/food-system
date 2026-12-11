unit RhemAliceFood.Infrastructure.Dashboard.SalesReportRepository;

// Persistência do relatório de vendas. SQL agregado e parametrizado, somente leitura, na mesma
// conexão/transação curta do serviço. O período é aplicado sobre orders.business_date (data
// comercial local, VARCHAR(10) ISO), comparado como texto e de forma inclusiva. Somente
// pedidos não cancelados entram; linhas de item canceladas são desconsideradas.

interface

uses
  System.SysUtils, FireDAC.Comp.Client, FireDAC.Stan.Param, RhemAliceFood.Application.Dashboard.Services,
  RhemAliceFood.Infrastructure.Core.AppDbContext;

type
  TSalesReportRepository = class(TInterfacedObject, ISalesReportRepository)
  private
    FConnection: TFDConnection;
    FDbRef: IInterface;
    function NewQuery(const ASql: string): TFDQuery;
    procedure BindPeriod(const Q: TFDQuery; const AEstablishmentId, AFrom, ATo: string);
  public
    constructor Create(const ADb: TAppDbContext);
    function Sales(const AEstablishmentId, AFrom, ATo: string): TSalesReport;
    function Staff(const AEstablishmentId, AFrom, ATo: string): TStaffReport;
  end;

implementation

const
  // Filtro comum: filial autenticada, período inclusivo e pedidos não cancelados.
  OrdersFilter = 'WHERE o.establishment_id = :e AND o.business_date BETWEEN :from AND :to ' +
    'AND o.status <> ''cancelled'' ';

const
  // Pedido pago -> responsável (primeiro atendimento do tablet; senão quem abriu), função comissionada e comissão
  // do pedido (base x bps / 10000, truncada em centavos). Sem função ou sem comissão, bps = 0.
  StaffOrders = 'SELECT w.id, w.business_date, w.order_number, w.table_id, w.user_id, w.base, ' +
    'COALESCE(r.name, '''') AS role_name, ' +
    'CASE WHEN r.commissioned = 1 THEN r.commission_bps ELSE 0 END AS bps, ' +
    'CASE WHEN r.commissioned = 1 THEN (w.base * r.commission_bps) / 10000 ELSE 0 END AS commission ' +
    'FROM (SELECT o.id, o.company_id, o.business_date, o.order_number, o.table_id, ' +
    'COALESCE((SELECT FIRST 1 s.employee_id FROM table_attendance_sessions s WHERE s.order_id = o.id ' +
    'ORDER BY s.opened_at), o.opened_by) AS user_id, ' +
    'CASE WHEN o.subtotal_cents > o.discount_cents THEN o.subtotal_cents - o.discount_cents ELSE 0 END AS base ' +
    'FROM orders o WHERE o.establishment_id = :e AND o.business_date BETWEEN :from AND :to ' +
    'AND o.status = ''paid'') w ' +
    'LEFT JOIN staff_assignments a ON a.user_id = w.user_id AND a.company_id = w.company_id AND a.active = 1 ' +
    'LEFT JOIN staff_roles r ON r.id = a.staff_role_id AND r.active = 1 ';

constructor TSalesReportRepository.Create(const ADb: TAppDbContext);
begin
  inherited Create;
  FDbRef := ADb;
  FConnection := ADb.Connection;
end;

function TSalesReportRepository.NewQuery(const ASql: string): TFDQuery;
begin
  Result := TFDQuery.Create(nil);
  Result.Connection := FConnection;
  Result.SQL.Text := ASql;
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
      Result.Daily := Result.Daily + [DailyItem];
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

function TSalesReportRepository.Staff(const AEstablishmentId, AFrom, ATo: string): TStaffReport;
var
  Q: TFDQuery;
  Person: TStaffPersonTotal;
  Line: TStaffOrderLine;
begin
  Result := Default(TStaffReport);

  // Totais por pessoa (todos os pedidos pagos do período, sem o limite da lista).
  Q := NewQuery('SELECT t.user_id, COALESCE(u.display_name, '''') AS user_name, t.role_name, t.bps, ' +
    'COUNT(*) AS orders_count, SUM(t.base) AS base_cents, SUM(t.commission) AS commission_cents FROM (' +
    StaffOrders + ') t LEFT JOIN users u ON u.id = t.user_id ' +
    'GROUP BY t.user_id, u.display_name, t.role_name, t.bps ORDER BY 6 DESC, 2');
  try
    BindPeriod(Q, AEstablishmentId, AFrom, ATo);
    Q.Open;
    while not Q.Eof do
    begin
      Person := Default(TStaffPersonTotal);
      Person.UserId := Q.FieldByName('user_id').AsString;
      Person.UserName := Q.FieldByName('user_name').AsString;
      Person.StaffRoleName := Q.FieldByName('role_name').AsString;
      Person.CommissionBps := Q.FieldByName('bps').AsInteger;
      Person.Orders := Q.FieldByName('orders_count').AsInteger;
      Person.BaseCents := Q.FieldByName('base_cents').AsLargeInt;
      Person.CommissionCents := Q.FieldByName('commission_cents').AsLargeInt;
      Result.OrdersCount := Result.OrdersCount + Person.Orders;
      Result.BaseCents := Result.BaseCents + Person.BaseCents;
      Result.CommissionCents := Result.CommissionCents + Person.CommissionCents;
      Result.People := Result.People + [Person];
      Q.Next;
    end;
  finally
    Q.Free;
  end;

  // Histórico: os pedidos mais recentes com o responsável e a comissão de cada um.
  Q := NewQuery('SELECT FIRST 500 t.business_date, t.order_number, COALESCE(d.identification, '''') AS table_name, ' +
    'COALESCE(u.display_name, '''') AS user_name, t.base, t.commission FROM (' + StaffOrders + ') t ' +
    'LEFT JOIN users u ON u.id = t.user_id LEFT JOIN dining_tables d ON d.id = t.table_id ' +
    'ORDER BY t.business_date DESC, t.order_number DESC');
  try
    BindPeriod(Q, AEstablishmentId, AFrom, ATo);
    Q.Open;
    while not Q.Eof do
    begin
      Line := Default(TStaffOrderLine);
      Line.BusinessDate := Q.FieldByName('business_date').AsString;
      Line.OrderNumber := Q.FieldByName('order_number').AsInteger;
      Line.TableName := Q.FieldByName('table_name').AsString;
      Line.UserName := Q.FieldByName('user_name').AsString;
      Line.BaseCents := Q.FieldByName('base').AsLargeInt;
      Line.CommissionCents := Q.FieldByName('commission').AsLargeInt;
      Result.Orders := Result.Orders + [Line];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

end.
