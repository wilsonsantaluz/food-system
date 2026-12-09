unit RhemAliceFood.Application.Financial.Reports;

// Relatório anual do financeiro da filial (financial_reports.read). Atualiza os recebíveis das
// vendas antes de somar. O custo da mercadoria entra pelas contas a pagar lançadas, não pelo estoque.

interface

uses
  RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Service,
  RhemAliceFood.Domain.Financial.Report, RhemAliceFood.Domain.Financial.Repositories;

type
  TFinancialReportService = class(TScopedService)
  strict private
    FReports: IFinancialReportRepository;
    FReceivables: IReceivableRepository;
  public
    constructor Create(const AWork: IUnitOfWork; const AReports: IFinancialReportRepository;
      const AReceivables: IReceivableRepository; const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer;
      const ASessions: ISessionAuthenticator);
    destructor Destroy; override;
    // AYear 0 = ano corrente.
    function Annual(const ACaller: TCaller; const AEstablishmentId: string; const AYear: Integer): TFinancialReport;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Application.Financial.Receivables;

constructor TFinancialReportService.Create(const AWork: IUnitOfWork; const AReports: IFinancialReportRepository;
  const AReceivables: IReceivableRepository; const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer;
  const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ADirectory, AAuthorizer, ASessions);
  FReports := AReports;
  FReceivables := AReceivables;
end;

destructor TFinancialReportService.Destroy;
begin
  FReports := nil;
  FReceivables := nil;
  inherited;
end;

function TFinancialReportService.Annual(const ACaller: TCaller; const AEstablishmentId: string;
  const AYear: Integer): TFinancialReport;
var
  Report: TFinancialReport;
  Year: Integer;
begin
  Year := AYear;
  if Year = 0 then
    Year := StrToInt(Copy(BusinessDate, 1, 4));
  if (Year < 2000) or (Year > 2100) then
    raise EDomainValidation.Create('invalid_filter');
  RunEstablishment(ACaller, AEstablishmentId, 'financial_reports.read', False,
    procedure(AContext: TAccessContext)
    begin
      SynchronizeReceivables(FReceivables, AContext.Scope.CompanyId, AContext.Scope.EstablishmentId);
      Report := TFinancialReportRules.Build(Year, FReports.Amounts(AContext.Scope.EstablishmentId, Year));
    end);
  Result := Report;
end;

end.
