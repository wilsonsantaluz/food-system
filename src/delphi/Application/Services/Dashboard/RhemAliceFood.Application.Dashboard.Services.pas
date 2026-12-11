unit RhemAliceFood.Application.Dashboard.Services;

// Painel (somente leitura): relatório de vendas da filial. Período inclusivo em datas
// comerciais locais; sem limites, os últimos 30 dias. Exige orders.read. Valores em centavos e
// quantidades em milésimos; nunca há ponto flutuante. A ordem dos campos é a do JSON.

interface

uses
  RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Service;

type
  TSalesChannelTotal = record
    Channel: string;
    Orders: Integer;
    TotalCents: Int64;
  end;

  // Série diária da data comercial local (orders.business_date). Dias sem venda não aparecem;
  // o console completa as lacunas com zero.
  TSalesDailyTotal = record
    BusinessDate: string;
    Orders: Integer;
    TotalCents: Int64;
  end;

  // Faturamento dos itens pela categoria atual do produto; cancelados ficam fora.
  TSalesCategoryTotal = record
    CategoryId, CategoryName: string;
    QuantityMilli, TotalCents: Int64;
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

  TSalesReport = record
    From, &To: string;
    OrdersCount, ItemsCount: Integer;
    GrossCents, PaidCents, OpenCents, AverageTicketCents: Int64;
    ByChannel: TArray<TSalesChannelTotal>;
    Daily: TArray<TSalesDailyTotal>;
    ByCategory: TArray<TSalesCategoryTotal>;
    ByPayment: TArray<TSalesPaymentTotal>;
    TopProducts: TArray<TSalesProductTotal>;
  end;

  // Atendimento por pessoa: quem atendeu o pedido pago (primeiro atendimento do tablet; senão quem abriu), com a função
  // e a comissão. Base = consumo sem a taxa de serviço (subtotal - desconto). Comissão = base x bps / 10000, por pedido.
  TStaffPersonTotal = record
    UserId, UserName, StaffRoleName: string;
    Orders: Integer;
    BaseCents: Int64;
    CommissionBps: Integer;
    CommissionCents: Int64;
  end;

  TStaffOrderLine = record
    BusinessDate: string;
    OrderNumber: Integer;
    TableName, UserName: string;
    BaseCents, CommissionCents: Int64;
  end;

  TStaffReport = record
    From, &To: string;
    OrdersCount: Integer;
    BaseCents, CommissionCents: Int64;
    People: TArray<TStaffPersonTotal>;
    Orders: TArray<TStaffOrderLine>;
  end;

  ISalesReportRepository = interface
    ['{6C4A9B12-8D3E-4F75-A1C2-5E9B7D0F3A84}']
    // Agrega os pedidos não cancelados cuja business_date está no período inclusivo informado.
    function Sales(const AEstablishmentId, AFrom, ATo: string): TSalesReport;
    // Pedidos pagos no período, por responsável (até 500 pedidos na lista; os totais cobrem todos).
    function Staff(const AEstablishmentId, AFrom, ATo: string): TStaffReport;
  end;

  TDashboardService = class(TScopedService)
  strict private
    FReports: ISalesReportRepository;
  public
    constructor Create(const AWork: IUnitOfWork; const AReports: ISalesReportRepository;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
    destructor Destroy; override;
    function SalesReport(const ACaller: TCaller; const AEstablishmentId, AFrom, ATo: string): TSalesReport;
    // Atendimento e comissão por pessoa; exige financial_reports.read (valores de comissão são sensíveis).
    function StaffReport(const ACaller: TCaller; const AEstablishmentId, AFrom, ATo: string): TStaffReport;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Dashboard.SalesRules;

constructor TDashboardService.Create(const AWork: IUnitOfWork; const AReports: ISalesReportRepository;
  const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ADirectory, AAuthorizer, ASessions);
  FReports := AReports;
end;

destructor TDashboardService.Destroy;
begin
  FReports := nil;
  inherited;
end;

function TDashboardService.SalesReport(const ACaller: TCaller; const AEstablishmentId, AFrom,
  ATo: string): TSalesReport;
var
  Found: TSalesReport;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'orders.read', False,
    procedure(AContext: TAccessContext)
    var
      Period: TSalesPeriod;
      FromText, ToText: string;
    begin
      FromText := Trim(AFrom);
      ToText := Trim(ATo);
      if (FromText <> '') and not TSalesReportRules.IsIsoDate(FromText) then
        raise EDomainValidation.Create('invalid_field:from');
      if (ToText <> '') and not TSalesReportRules.IsIsoDate(ToText) then
        raise EDomainValidation.Create('invalid_field:to');
      // Data comercial local, a mesma usada na numeração e no fechamento dos pedidos.
      if not TSalesReportRules.ResolvePeriod(FromText, ToText, BusinessDate, Period) then
        raise EDomainValidation.Create('invalid_field:from');
      Found := FReports.Sales(AContext.Scope.EstablishmentId, Period.FromDate, Period.ToDate);
      Found.From := Period.FromDate;
      Found.&To := Period.ToDate;
      Found.AverageTicketCents := TSalesReportRules.AverageTicketCents(Found.PaidCents, Found.OrdersCount);
    end);
  Result := Found;
end;

function TDashboardService.StaffReport(const ACaller: TCaller; const AEstablishmentId, AFrom,
  ATo: string): TStaffReport;
var
  Found: TStaffReport;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'financial_reports.read', False,
    procedure(AContext: TAccessContext)
    var
      Period: TSalesPeriod;
      FromText, ToText: string;
    begin
      FromText := Trim(AFrom);
      ToText := Trim(ATo);
      if (FromText <> '') and not TSalesReportRules.IsIsoDate(FromText) then
        raise EDomainValidation.Create('invalid_field:from');
      if (ToText <> '') and not TSalesReportRules.IsIsoDate(ToText) then
        raise EDomainValidation.Create('invalid_field:to');
      if not TSalesReportRules.ResolvePeriod(FromText, ToText, BusinessDate, Period) then
        raise EDomainValidation.Create('invalid_field:from');
      Found := FReports.Staff(AContext.Scope.EstablishmentId, Period.FromDate, Period.ToDate);
      Found.From := Period.FromDate;
      Found.&To := Period.ToDate;
    end);
  Result := Found;
end;

end.
