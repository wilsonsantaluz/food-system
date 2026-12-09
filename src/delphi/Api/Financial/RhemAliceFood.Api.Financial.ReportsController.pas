unit RhemAliceFood.Api.Financial.ReportsController;

// GET /v1/establishments/{e}/financial-report ?year=AAAA   DRE, fluxo e quebras por mês

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TFinancialReportsController = class(TApiController)
  private
    procedure Annual(Req: THorseRequest; Res: THorseResponse);
  public
    procedure RegisterRoutes; override;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Domain.Financial.Report, RhemAliceFood.Application.Financial.Reports,
  RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Core.Json;

procedure TFinancialReportsController.RegisterRoutes;
begin
  THorse.Get('/v1/establishments/:establishment_id/financial-report', Annual);
end;

procedure TFinancialReportsController.Annual(Req: THorseRequest; Res: THorseResponse);
begin
  WriteJson(Res, 200, TJson.From<TFinancialReport>(TApiScope.Resolve<TFinancialReportService>(Req).Annual(
    RequestCaller(Req), Req.Params['establishment_id'], StrToIntDef(QueryValue(Req, 'year'), 0))));
end;

end.
