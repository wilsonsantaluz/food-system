unit RhemAliceFood.Application.Reports.GetSalesReport;

// Relatório de vendas (somente leitura). O escopo vem da rota autenticada. Período inclusivo em
// datas comerciais locais; sem limites, os últimos 30 dias. Exige orders.read.

interface

uses
  RhemAliceFood.Application.Core.Access,
  RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Reports.Types,
  RhemAliceFood.Application.Reports.Ports;

type
  TGetSalesReport = class
  private
    FWork: IUnitOfWork;
    FRepository: ISalesReportRepository;
    FAuthorizer: IAuthorizer;
    FSessions: ISessionAuthenticator;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: ISalesReportRepository;
      const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
    destructor Destroy; override;
    function Execute(const AToken, AEstablishmentId, AFrom, ATo, ARequestId, AOrigin: string): TSalesReport;
  end;

implementation

uses
  System.SysUtils,
  RhemAliceFood.Application.Core.Errors,
  RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Reports.SalesRules,
  RhemAliceFood.Domain.Core.Formats;

constructor TGetSalesReport.Create(const AWork: IUnitOfWork; const ARepository: ISalesReportRepository;
  const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create;
  FWork := AWork;
  FRepository := ARepository;
  FAuthorizer := AAuthorizer;
  FSessions := ASessions;
end;

destructor TGetSalesReport.Destroy;
begin
  FSessions := nil;
  FAuthorizer := nil;
  FRepository := nil;
  FWork := nil;
  inherited;
end;

function TGetSalesReport.Execute(const AToken, AEstablishmentId, AFrom, ATo, ARequestId,
  AOrigin: string): TSalesReport;
var
  Identity: TSessionIdentity;
  Scope: TRecordScope;
  Period: TSalesPeriod;
  FromText, ToText: string;
begin
  Identity := FSessions.Authenticate(AToken, AOrigin, ARequestId);
  FWork.BeginTransaction;
  try
    Scope.EstablishmentId := LowerCase(AEstablishmentId);
    if not IsCanonicalId(Scope.EstablishmentId) or
      not FRepository.ResolveEstablishment(Scope.EstablishmentId, Scope.CompanyId) then
      raise ERecordNotFound.Create('not_found');
    FAuthorizer.Demand(Identity, 'orders.read', Scope, False, ARequestId, AOrigin);
    FromText := Trim(AFrom);
    ToText := Trim(ATo);
    if (FromText <> '') and not TSalesReportRules.IsIsoDate(FromText) then
      raise EDomainValidation.Create('invalid_field:from');
    if (ToText <> '') and not TSalesReportRules.IsIsoDate(ToText) then
      raise EDomainValidation.Create('invalid_field:to');
    // Data comercial local, a mesma usada na numeração e no fechamento dos pedidos.
    if not TSalesReportRules.ResolvePeriod(FromText, ToText, FormatDateTime('yyyy"-"mm"-"dd', Now), Period) then
      raise EDomainValidation.Create('invalid_field:from');
    Result := FRepository.Sales(Scope.EstablishmentId, Period.FromDate, Period.ToDate);
    Result.FromDate := Period.FromDate;
    Result.ToDate := Period.ToDate;
    Result.AverageTicketCents := TSalesReportRules.AverageTicketCents(Result.PaidCents, Result.OrdersCount);
    FWork.Commit;
  except
    // Mantido do serviço anterior: qualquer falha desfaz, inclusive a auditoria da negação.
    if FWork.IsActive then
      FWork.Rollback;
    raise;
  end;
end;

end.
