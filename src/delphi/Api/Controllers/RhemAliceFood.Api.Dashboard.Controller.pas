unit RhemAliceFood.Api.Dashboard.Controller;

// Rotas do painel (contrato HTTP inalterado):
//   GET /v1/establishments/{e}/reports/sales?from=AAAA-MM-DD&to=AAAA-MM-DD
//   GET /v1/establishments/{e}/reports/staff?from=AAAA-MM-DD&to=AAAA-MM-DD  atendimento e comissão por pessoa

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TDashboardController = class(TApiController)
  private
    procedure Sales(Req: THorseRequest; Res: THorseResponse);
    procedure Staff(Req: THorseRequest; Res: THorseResponse);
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
  THorse.Get('/v1/establishments/:establishment_id/reports/staff', Staff);
end;

procedure TDashboardController.Sales(Req: THorseRequest; Res: THorseResponse);
begin
  WriteJson(Res, 200, TJson.From<TSalesReport>(TApiScope.Resolve<TDashboardService>(Req).SalesReport(
    RequestCaller(Req), Req.Params['establishment_id'], QueryValue(Req, 'from'), QueryValue(Req, 'to'))));
end;

procedure TDashboardController.Staff(Req: THorseRequest; Res: THorseResponse);
begin
  WriteJson(Res, 200, TJson.From<TStaffReport>(TApiScope.Resolve<TDashboardService>(Req).StaffReport(
    RequestCaller(Req), Req.Params['establishment_id'], QueryValue(Req, 'from'), QueryValue(Req, 'to'))));
end;

end.
