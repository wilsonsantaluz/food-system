unit RhemAliceFood.Api.Controllers.Printing;

// Fila de impressão (Fase 6). Rotas por filial:
//   GET  /v1/establishments/{e}/print-jobs[?status=open|pending|printed|failed&order_id=&limit=1..200]
//   GET  /v1/establishments/{e}/print-jobs/{id}
//   POST /v1/establishments/{e}/print-jobs/{id}/result    {status: printed|failed, error?}
//   POST /v1/establishments/{e}/print-jobs/{id}/reprint   cópia marcada REIMPRESSÃO
//   POST /v1/establishments/{e}/orders/{id}/print         {kind: production|bill|receipt}
// O cadastro de setores e o destino das categorias são recursos declarativos da filial
// (production-sectors e sector-categories).

interface

uses
  Horse, RhemAliceFood.Api.Controllers.Base;

type
  TPrintingController = class(TApiController)
  private
    procedure ListJobs(Req: THorseRequest; Res: THorseResponse);
    procedure ReadJob(Req: THorseRequest; Res: THorseResponse);
    procedure ReportJob(Req: THorseRequest; Res: THorseResponse);
    procedure ReprintJob(Req: THorseRequest; Res: THorseResponse);
    procedure PrintOrder(Req: THorseRequest; Res: THorseResponse);
  public
    procedure RegisterRoutes; override;
  end;

implementation

uses
  System.SysUtils, System.JSON, RhemAliceFood.Domain.Rules.Resources,
  RhemAliceFood.Application.Services.Printing, RhemAliceFood.Api.Common, RhemAliceFood.Api.RequestContext;

const
  Base = '/v1/establishments/:establishment_id/print-jobs';

function Service(const ARequest: THorseRequest): TPrintService;
begin
  Result := TApiScope.Resolve<TPrintService>(ARequest);
end;

function OptionalText(const ABody: TJSONObject; const AName: string): string;
var
  Value: TJSONValue;
begin
  Value := ABody.GetValue(AName);
  if (Value = nil) or (Value is TJSONNull) then
    Exit('');
  if not (Value is TJSONString) then
    raise EResourceValidation.Create('invalid_field:' + AName);
  Result := Trim(Value.Value);
end;

function Nullable(const AText: string): TJSONValue;
begin
  if AText = '' then Result := TJSONNull.Create else Result := TJSONString.Create(AText);
end;

function JobJson(const AJob: TPrintJob): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AJob.Id);
  Result.AddPair('order_id', AJob.OrderId);
  Result.AddPair('order_number', TJSONNumber.Create(AJob.OrderNumber));
  Result.AddPair('kind', AJob.Kind);
  Result.AddPair('origin', AJob.Origin);
  Result.AddPair('status', AJob.Status);
  Result.AddPair('reprint', TJSONBool.Create(AJob.Reprint));
  Result.AddPair('reprint_of', Nullable(AJob.ReprintOf));
  Result.AddPair('production_sector_id', Nullable(AJob.SectorId));
  Result.AddPair('sector_name', Nullable(AJob.SectorName));
  Result.AddPair('printer_name', Nullable(AJob.PrinterName));
  Result.AddPair('printer_host', Nullable(AJob.PrinterHost));
  Result.AddPair('printer_port', TJSONNumber.Create(AJob.PrinterPort));
  Result.AddPair('paper_columns', TJSONNumber.Create(AJob.Columns));
  Result.AddPair('content', AJob.Content);
  Result.AddPair('attempts', TJSONNumber.Create(AJob.Attempts));
  Result.AddPair('last_error', Nullable(AJob.LastError));
  Result.AddPair('created_by', AJob.CreatedBy);
  Result.AddPair('created_at', AJob.CreatedAt);
  Result.AddPair('printed_by', Nullable(AJob.PrintedBy));
  Result.AddPair('printed_at', Nullable(AJob.PrintedAt));
  Result.AddPair('fiscal_document_id', Nullable(AJob.FiscalDocumentId));
end;

function JobsJson(const AJobs: TArray<TPrintJob>): TJSONObject;
var
  Data: TJSONArray;
  Job: TPrintJob;
begin
  Data := TJSONArray.Create;
  for Job in AJobs do
    Data.AddElement(JobJson(Job));
  Result := ListEnvelope(Data, 1, Length(AJobs), Length(AJobs));
end;

procedure TPrintingController.RegisterRoutes;
begin
  THorse.Get(Base, ListJobs);
  THorse.Get(Base + '/:job_id', ReadJob);
  THorse.Post(Base + '/:job_id/result', ReportJob);
  THorse.Post(Base + '/:job_id/reprint', ReprintJob);
  THorse.Post('/v1/establishments/:establishment_id/orders/:order_id/print', PrintOrder);
end;

procedure TPrintingController.ListJobs(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  LimitText: string;
  Limit: Integer;
begin
  Context := TApiRequestContext.Current(Req);
  LimitText := QueryValue(Req, 'limit');
  if LimitText = '' then
    Limit := 50
  else if not TryStrToInt(LimitText, Limit) then
    raise EResourceValidation.Create('invalid_field:limit');
  WriteJson(Res, 200, JobsJson(Service(Req).List(BearerToken(Req), Req.Params['establishment_id'],
    QueryValue(Req, 'status'), QueryValue(Req, 'order_id'), Limit, Context.RequestId, Context.RemoteIp)));
end;

procedure TPrintingController.ReadJob(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
begin
  Context := TApiRequestContext.Current(Req);
  WriteJson(Res, 200, JobJson(Service(Req).Read(BearerToken(Req), Req.Params['establishment_id'],
    Req.Params['job_id'], Context.RequestId, Context.RemoteIp)));
end;

procedure TPrintingController.ReportJob(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
  Job: TPrintJob;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['status', 'error']);
    Job := Service(Req).Report(BearerToken(Req), Req.Params['establishment_id'], Req.Params['job_id'],
      TextField(Body, 'status'), OptionalText(Body, 'error'), Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteJson(Res, 200, JobJson(Job));
end;

procedure TPrintingController.ReprintJob(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
begin
  Context := TApiRequestContext.Current(Req);
  WriteJson(Res, 201, JobJson(Service(Req).Reprint(BearerToken(Req), Req.Params['establishment_id'],
    Req.Params['job_id'], Context.RequestId, Context.RemoteIp)));
end;

procedure TPrintingController.PrintOrder(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
  Jobs: TArray<TPrintJob>;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['kind']);
    Jobs := Service(Req).PrintOrder(BearerToken(Req), Req.Params['establishment_id'], Req.Params['order_id'],
      TextField(Body, 'kind'), Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteJson(Res, 201, JobsJson(Jobs));
end;

end.
