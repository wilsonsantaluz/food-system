unit RhemAliceFood.Api.Organization.DemoDataController;

// POST /v1/installation/demo-data: carrega o restaurante de demonstração (assistente inicial).
// Só o administrador da instalação; repetir não duplica nada. 200 com {company_id, images}.

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TDemoDataController = class(TApiController)
  private
    procedure Load(Req: THorseRequest; Res: THorseResponse);
  public
    procedure RegisterRoutes; override;
  end;

implementation

uses
  RhemAliceFood.Application.Organization.DemoData, RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext,
  RhemAliceFood.Api.Core.Json;

procedure TDemoDataController.RegisterRoutes;
begin
  THorse.Post('/v1/installation/demo-data', Load);
end;

procedure TDemoDataController.Load(Req: THorseRequest; Res: THorseResponse);
begin
  WriteJson(Res, 200, TJson.From<TDemoDataResult>(TApiScope.Resolve<TDemoDataService>(Req).Load(RequestCaller(Req))));
end;

end.
