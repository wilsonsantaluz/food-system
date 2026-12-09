unit RhemAliceFood.Api.Financial.PayablesController;

// Contas a pagar da filial:
//   GET  /v1/establishments/{e}/payables ?status=open|overdue|paid|cancelled &due_from &due_until
//        &category_id &supplier_id &q                          totais, truncated e data
//   POST /v1/establishments/{e}/payables                       lança (single|installments|repeat)
//   GET  /v1/establishments/{e}/payables/{id}                  com as baixas (ETag = versão)
//   PUT  .../payables/{id}                      (If-Match)     só sem baixa
//   POST .../payables/{id}/cancel                              reason
//   POST .../payables/{id}/payments                            baixa (idempotency_key)
//   POST .../payables/{id}/payments/{pid}/reversal             reason

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TPayablesController = class(TApiController)
  private
    procedure List(Req: THorseRequest; Res: THorseResponse);
    procedure Add(Req: THorseRequest; Res: THorseResponse);
    procedure Read(Req: THorseRequest; Res: THorseResponse);
    procedure Change(Req: THorseRequest; Res: THorseResponse);
    procedure Cancel(Req: THorseRequest; Res: THorseResponse);
    procedure Pay(Req: THorseRequest; Res: THorseResponse);
    procedure Reverse(Req: THorseRequest; Res: THorseResponse);
  public
    procedure RegisterRoutes; override;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Domain.Financial.Payable, RhemAliceFood.Domain.Financial.Repositories,
  RhemAliceFood.Application.Financial.Payables, RhemAliceFood.Api.Core.Http,
  RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Core.Json, RhemAliceFood.Api.Core.RecordRoutes;

const
  Payables = '/v1/establishments/:establishment_id/payables';

type
  TReasonBody = record
    Reason: string;
  end;

function Service(const AReq: THorseRequest): TPayableService;
begin
  Result := TApiScope.Resolve<TPayableService>(AReq);
end;

procedure WritePayable(const ARes: THorseResponse; const APayable: TPayableDto);
begin
  WriteEtag(ARes, APayable.Version);
  WriteJson(ARes, 200, TJson.From<TPayableDto>(APayable));
end;

procedure TPayablesController.RegisterRoutes;
begin
  THorse.Get(Payables, List);
  THorse.Post(Payables, Add);
  THorse.Get(Payables + '/:payable_id', Read);
  THorse.Put(Payables + '/:payable_id', Change);
  THorse.Post(Payables + '/:payable_id/cancel', Cancel);
  THorse.Post(Payables + '/:payable_id/payments', Pay);
  THorse.Post(Payables + '/:payable_id/payments/:payment_id/reversal', Reverse);
end;

procedure TPayablesController.List(Req: THorseRequest; Res: THorseResponse);
var
  Filter: TPayableFilter;
begin
  Filter := Default(TPayableFilter);
  Filter.Status := QueryValue(Req, 'status');
  Filter.DueFrom := QueryValue(Req, 'due_from');
  Filter.DueUntil := QueryValue(Req, 'due_until');
  Filter.CategoryId := LowerCase(QueryValue(Req, 'category_id'));
  Filter.SupplierId := LowerCase(QueryValue(Req, 'supplier_id'));
  Filter.Search := QueryValue(Req, 'q');
  WriteJson(Res, 200, TJson.From<TPayableListDto>(
    Service(Req).List(RequestCaller(Req), Req.Params['establishment_id'], Filter)));
end;

procedure TPayablesController.Add(Req: THorseRequest; Res: THorseResponse);
var
  Saved: TPayableCreatedDto;
begin
  Saved := Service(Req).Add(RequestCaller(Req), Req.Params['establishment_id'],
    TRecordBody.Read<TPayableInput>(Req, False));
  WriteJson(Res, 201, TJson.From<TPayableCreatedDto>(Saved));
end;

procedure TPayablesController.Read(Req: THorseRequest; Res: THorseResponse);
begin
  WritePayable(Res, Service(Req).Get(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['payable_id']));
end;

procedure TPayablesController.Change(Req: THorseRequest; Res: THorseResponse);
var
  Expected: Integer;
begin
  Expected := ReadIfMatch(Req);
  WritePayable(Res, Service(Req).Change(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['payable_id'],
    TRecordBody.Read<TPayableData>(Req, False), Expected));
end;

procedure TPayablesController.Cancel(Req: THorseRequest; Res: THorseResponse);
begin
  WritePayable(Res, Service(Req).Cancel(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['payable_id'],
    TRecordBody.Read<TReasonBody>(Req, False).Reason));
end;

procedure TPayablesController.Pay(Req: THorseRequest; Res: THorseResponse);
begin
  WritePayable(Res, Service(Req).Pay(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['payable_id'],
    TRecordBody.Read<TPayablePaymentInput>(Req, False)));
end;

procedure TPayablesController.Reverse(Req: THorseRequest; Res: THorseResponse);
begin
  WritePayable(Res, Service(Req).Reverse(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['payable_id'],
    Req.Params['payment_id'], TRecordBody.Read<TReasonBody>(Req, False).Reason));
end;

end.
