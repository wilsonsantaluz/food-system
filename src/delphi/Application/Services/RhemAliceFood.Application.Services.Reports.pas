unit RhemAliceFood.Application.Services.Reports;

// Relatório de vendas (somente leitura) do console administrativo. Todo valor monetário é
// inteiro em centavos e toda quantidade é inteira em milésimos; nunca há ponto flutuante.
// O escopo empresa/filial vem da rota autenticada, nunca do corpo ou da query string.

interface

uses
  RhemAliceFood.Application.Core.Access,
  System.SysUtils,
  RhemAliceFood.Domain.Rules.Reports,
  RhemAliceFood.Domain.Rules.Resources,
  RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Services.Security,
  RhemAliceFood.Application.Services.Records,
  RhemAliceFood.Domain.Exceptions;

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

  ISalesReportRepository = interface
    ['{6C4A9B12-8D3E-4F75-A1C2-5E9B7D0F3A84}']
    // Agrega os pedidos não cancelados cuja business_date está no período inclusivo informado.
    function Sales(const AEstablishmentId, AFrom, ATo: string): TSalesReport;
  end;

  TReportsService = class
  private
    FWork: IUnitOfWork;
    FRepository: ISalesReportRepository;
    FRecords: IRecordRepository;
    FAuthorizer: IAuthorizer;
    FSecurity: TSecurityService;
    function Start(const AToken, AEstablishmentId, APermission, ARequestId, AOrigin: string): TAccessContext;
    procedure Fail(const E: Exception);
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: ISalesReportRepository;
      const ARecords: IRecordRepository; const AAuthorizer: IAuthorizer; ASecurity: TSecurityService);
    destructor Destroy; override;
    // Período inclusivo em datas comerciais locais (orders.business_date). Sem limites, usa
    // os últimos 30 dias terminando hoje. Exige a permissão orders.read.
    function Sales(const AToken, AEstablishmentId, AFrom, ATo, ARequestId, AOrigin: string): TSalesReport;
  end;

  IReportsServiceFactory = interface
    ['{D2F7A3C8-4B61-4E90-8A5D-1C3E6F9B2D07}']
    function CreateReportsService: TReportsService;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors;

constructor TReportsService.Create(const AWork: IUnitOfWork; const ARepository: ISalesReportRepository;
  const ARecords: IRecordRepository; const AAuthorizer: IAuthorizer; ASecurity: TSecurityService);
begin
  inherited Create;
  FWork := AWork;
  FRepository := ARepository;
  FRecords := ARecords;
  FAuthorizer := AAuthorizer;
  FSecurity := ASecurity;
end;

destructor TReportsService.Destroy;
begin
  FSecurity.Free;
  inherited;
end;

procedure TReportsService.Fail(const E: Exception);
begin
  if FWork.IsActive then FWork.Rollback;
end;

function TReportsService.Start(const AToken, AEstablishmentId, APermission, ARequestId,
  AOrigin: string): TAccessContext;
var
  Identity: TSessionIdentity;
  Scope: TRecordScope;
  CompanyId, Establishment: string;
begin
  Identity := FSecurity.Authenticate(AToken, AOrigin, ARequestId);
  FWork.BeginTransaction;
  try
    Establishment := LowerCase(AEstablishmentId);
    if not IsCanonicalId(Establishment) or not FRecords.ResolveEstablishment(Establishment, CompanyId) then
      raise ERecordNotFound.Create('not_found');
    Scope.EstablishmentId := Establishment;
    Scope.CompanyId := CompanyId;
    Result := FAuthorizer.Demand(Identity, APermission, Scope, False, ARequestId, AOrigin);
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TReportsService.Sales(const AToken, AEstablishmentId, AFrom, ATo, ARequestId,
  AOrigin: string): TSalesReport;
var
  Context: TAccessContext;
  Period: TSalesPeriod;
  FromText, ToText, Today: string;
begin
  Context := Start(AToken, AEstablishmentId, 'orders.read', ARequestId, AOrigin);
  try
    FromText := Trim(AFrom);
    ToText := Trim(ATo);
    if (FromText <> '') and not TSalesReportRules.IsIsoDate(FromText) then
      raise EDomainValidation.Create('invalid_field:from');
    if (ToText <> '') and not TSalesReportRules.IsIsoDate(ToText) then
      raise EDomainValidation.Create('invalid_field:to');
    // Data comercial local, a mesma usada na numeração e no fechamento dos pedidos.
    Today := FormatDateTime('yyyy"-"mm"-"dd', Now);
    if not TSalesReportRules.ResolvePeriod(FromText, ToText, Today, Period) then
      raise EDomainValidation.Create('invalid_field:from');
    Result := FRepository.Sales(Context.Scope.EstablishmentId, Period.FromDate, Period.ToDate);
    Result.FromDate := Period.FromDate;
    Result.ToDate := Period.ToDate;
    Result.AverageTicketCents := TSalesReportRules.AverageTicketCents(Result.PaidCents, Result.OrdersCount);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

end.
