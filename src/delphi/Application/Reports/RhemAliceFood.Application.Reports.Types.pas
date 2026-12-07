unit RhemAliceFood.Application.Reports.Types;

// Valores em centavos e quantidades em milésimos; nunca há ponto flutuante.

interface

type
  TSalesChannelTotal = record
    Channel: string;
    Orders: Integer;
    TotalCents: Int64;
  end;

  TSalesPaymentTotal = record
    PaymentMethodId, Name: string;
    Count: Integer;
    TotalCents: Int64;
  end;

  TSalesProductTotal = record
    ProductId, ProductCode, ProductDescription: string;
    QuantityMilli, TotalCents: Int64;
  end;

  // Série diária da data comercial local (orders.business_date). Dias sem venda não aparecem;
  // o console completa as lacunas com zero para o período consultado.
  TSalesDailyTotal = record
    BusinessDate: string;
    Orders: Integer;
    TotalCents: Int64;
  end;

  // Faturamento dos itens agrupado pela categoria atual do produto no catálogo. Pedidos e linhas
  // cancelados ficam fora, igual aos demais agregados.
  TSalesCategoryTotal = record
    CategoryId, CategoryName: string;
    QuantityMilli, TotalCents: Int64;
  end;

  TSalesReport = record
    FromDate, ToDate: string;
    OrdersCount, ItemsCount: Integer;
    GrossCents, PaidCents, OpenCents, AverageTicketCents: Int64;
    ByChannel: TArray<TSalesChannelTotal>;
    ByPayment: TArray<TSalesPaymentTotal>;
    TopProducts: TArray<TSalesProductTotal>;
    ByDay: TArray<TSalesDailyTotal>;
    ByCategory: TArray<TSalesCategoryTotal>;
  end;

implementation

end.
