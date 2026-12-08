unit RhemAliceFood.Api.Printing.Controller;

// Fila de impressão (Fase 6). Rotas por filial:
//   GET  /v1/establishments/{e}/print-jobs[?status=open|pending|printed|failed&order_id=&limit=1..200]
//   GET  /v1/establishments/{e}/print-jobs/{id}
//   POST /v1/establishments/{e}/print-jobs/{id}/result    {status: printed|failed, error?}
//   POST /v1/establishments/{e}/print-jobs/{id}/reprint   cópia marcada REIMPRESSÃO
//   POST /v1/establishments/{e}/orders/{id}/print         {kind: production|bill|receipt}
//   POST /v1/establishments/{e}/orders/{id}/tracking-receipt {base_url}  comprovante não fiscal
// O cadastro de setores e o destino das categorias são recursos declarativos da filial
// (production-sectors e sector-categories).

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TPrintingController = class(TApiController)
  private
    procedure ListJobs(Req: THorseRequest; Res: THorseResponse);
    procedure ReadJob(Req: THorseRequest; Res: THorseResponse);
    procedure ReportJob(Req: THorseRequest; Res: THorseResponse);
    procedure ReprintJob(Req: THorseRequest; Res: THorseResponse);
    procedure PrintOrder(Req: THorseRequest; Res: THorseResponse);
    procedure TrackingReceipt(Req: THorseRequest; Res: THorseResponse);
  public
    procedure RegisterRoutes; override;
  end;

implementation

uses
  RhemAliceFood.Application.Printing.ListPrintJobs,
  RhemAliceFood.Application.Printing.GetPrintJob,
  RhemAliceFood.Application.Printing.ReportPrintJob,
  RhemAliceFood.Application.Printing.ReprintJob,
  RhemAliceFood.Application.Printing.PrintOrderTicket,
  RhemAliceFood.Application.Printing.PrintTrackingReceipt,
  RhemAliceFood.Application.PublicPanel.IssueOrderTracking,
  System.SysUtils, System.DateUtils, System.JSON, RhemAliceFood.Domain.Core.Formats,
  RhemAliceFood.Application.Printing.Ports, RhemAliceFood.Application.PublicPanel.Ports,
  RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext;

const
  Base = '/v1/establishments/:establishment_id/print-jobs';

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
  THorse.Post('/v1/establishments/:establishment_id/orders/:order_id/tracking-receipt', TrackingReceipt);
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
  WriteJson(Res, 200, JobsJson(TApiScope.Resolve<TListPrintJobs>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'],
    QueryValue(Req, 'status'), QueryValue(Req, 'order_id'), Limit, Context.RequestId, Context.RemoteIp)));
end;

procedure TPrintingController.ReadJob(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
begin
  Context := TApiRequestContext.Current(Req);
  WriteJson(Res, 200, JobJson(TApiScope.Resolve<TGetPrintJob>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'],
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
    Job := TApiScope.Resolve<TReportPrintJob>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'], Req.Params['job_id'],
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
  WriteJson(Res, 201, JobJson(TApiScope.Resolve<TReprintJob>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'],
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
    Jobs := TApiScope.Resolve<TPrintOrderTicket>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'], Req.Params['order_id'],
      TextField(Body, 'kind'), Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteJson(Res, 201, JobsJson(Jobs));
end;

procedure TPrintingController.TrackingReceipt(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
  BaseUrl, Token, ExpiresAt: string;
  Job: TPrintJob;
  Result_, Tracking: TJSONObject;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['base_url']);
    BaseUrl := TextField(Body, 'base_url');
  finally
    Body.Free;
  end;
  Token := TApiScope.Resolve<TIssueOrderTracking>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'],
    Req.Params['order_id'], Context.RequestId, Context.RemoteIp,
    FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"', TTimeZone.Local.ToUniversalTime(Now)), ExpiresAt);
  Job := TApiScope.Resolve<TPrintTrackingReceipt>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'],
    Req.Params['order_id'], BaseUrl, Token, Context.RequestId, Context.RemoteIp);
  Result_ := TJSONObject.Create;
  Result_.AddPair('job', JobJson(Job));
  Tracking := TJSONObject.Create;
  Tracking.AddPair('token', Token);
  Tracking.AddPair('expires_at', ExpiresAt);
  Tracking.AddPair('path', '/rastreio#t=' + Token);
  Result_.AddPair('tracking', Tracking);
  WriteJson(Res, 201, Result_);
end;

end.
