unit RhemAliceFood.Api.Dashboard.Controller;

// Rotas do painel (contrato HTTP inalterado):
//   GET /v1/establishments/{e}/reports/sales?from=AAAA-MM-DD&to=AAAA-MM-DD

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TDashboardController = class(TApiController)
  private
    procedure Sales(Req: THorseRequest; Res: THorseResponse);
  public
    procedure RegisterRoutes; override;
  end;

implementation

uses
  RhemAliceFood.Application.Dashboard.Services, RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext,
  RhemAliceFood.Api.Core.Json;

procedure TDashboardController.RegisterRoutes;
begin
  THorse.Get('/v1/establishments/:establishment_id/reports/sales', Sales);
end;

procedure TDashboardController.Sales(Req: THorseRequest; Res: THorseResponse);
begin
  WriteJson(Res, 200, TJson.From<TSalesReport>(TApiScope.Resolve<TDashboardService>(Req).SalesReport(
    RequestCaller(Req), Req.Params['establishment_id'], QueryValue(Req, 'from'), QueryValue(Req, 'to'))));
end;

end.
