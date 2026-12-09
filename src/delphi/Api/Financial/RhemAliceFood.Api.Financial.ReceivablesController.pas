unit RhemAliceFood.Api.Financial.ReceivablesController;

// Contas a receber da filial e taxas da empresa:
//   /v1/companies/{c}/card-fee-rules[/{id}]                     cadastro
//   GET  /v1/establishments/{e}/receivables ?status=pending|late|received|cancelled &from &until
//        &payment_method_id &q                                  atualiza das vendas e lista
//   POST /v1/establishments/{e}/receivables                     outra receita
//   POST .../receivables/receive                                recebe um ou vários
//   POST .../receivables/{id}/reopen                            desfaz o recebimento
//   POST .../receivables/{id}/cancel                            só lançamento manual

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TReceivablesController = class(TApiController)
  private
    procedure List(Req: THorseRequest; Res: THorseResponse);
    procedure Add(Req: THorseRequest; Res: THorseResponse);
    procedure Receive(Req: THorseRequest; Res: THorseResponse);
    procedure Reopen(Req: THorseRequest; Res: THorseResponse);
    procedure Cancel(Req: THorseRequest; Res: THorseResponse);
  public
    procedure RegisterRoutes; override;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Domain.Financial.Receivable, RhemAliceFood.Domain.Financial.Repositories,
  RhemAliceFood.Application.Financial.Receivables, RhemAliceFood.Api.Core.Http,
  RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Core.Json, RhemAliceFood.Api.Core.RecordRoutes;

const
  Receivables = '/v1/establishments/:establishment_id/receivables';

type
  TReasonBody = record
    Reason: string;
  end;

function Service(const AReq: THorseRequest): TReceivableService;
begin
  Result := TApiScope.Resolve<TReceivableService>(AReq);
end;

procedure TReceivablesController.RegisterRoutes;
begin
  TRecordRoutes<TCardFeeRuleData, TCardFeeRule>.Register('/v1/companies/:company_id/card-fee-rules',
    TCardFeeRuleService, ['payment_method_id'], []);
  THorse.Get(Receivables, List);
  THorse.Post(Receivables, Add);
  THorse.Post(Receivables + '/receive', Receive);
  THorse.Post(Receivables + '/:receivable_id/reopen', Reopen);
  THorse.Post(Receivables + '/:receivable_id/cancel', Cancel);
end;

procedure TReceivablesController.List(Req: THorseRequest; Res: THorseResponse);
var
  Filter: TReceivableFilter;
begin
  Filter := Default(TReceivableFilter);
  Filter.Status := QueryValue(Req, 'status');
  Filter.DateFrom := QueryValue(Req, 'from');
  Filter.DateUntil := QueryValue(Req, 'until');
  Filter.PaymentMethodId := LowerCase(QueryValue(Req, 'payment_method_id'));
  Filter.Search := QueryValue(Req, 'q');
  WriteJson(Res, 200, TJson.From<TReceivableListDto>(
    Service(Req).List(RequestCaller(Req), Req.Params['establishment_id'], Filter)));
end;

procedure TReceivablesController.Add(Req: THorseRequest; Res: THorseResponse);
begin
  WriteJson(Res, 201, TJson.From<TReceivableDto>(Service(Req).Add(RequestCaller(Req),
    Req.Params['establishment_id'], TRecordBody.Read<TReceivableInput>(Req, False))));
end;

procedure TReceivablesController.Receive(Req: THorseRequest; Res: THorseResponse);
begin
  WriteJson(Res, 200, TJson.From<TReceivableListDto>(Service(Req).Receive(RequestCaller(Req),
    Req.Params['establishment_id'], TRecordBody.Read<TReceiveInput>(Req, False))));
end;

procedure TReceivablesController.Reopen(Req: THorseRequest; Res: THorseResponse);
begin
  WriteJson(Res, 200, TJson.From<TReceivableDto>(Service(Req).Reopen(RequestCaller(Req),
    Req.Params['establishment_id'], Req.Params['receivable_id'], TRecordBody.Read<TReasonBody>(Req, False).Reason)));
end;

procedure TReceivablesController.Cancel(Req: THorseRequest; Res: THorseResponse);
begin
  WriteJson(Res, 200, TJson.From<TReceivableDto>(Service(Req).Cancel(RequestCaller(Req),
    Req.Params['establishment_id'], Req.Params['receivable_id'], TRecordBody.Read<TReasonBody>(Req, False).Reason)));
end;

end.
