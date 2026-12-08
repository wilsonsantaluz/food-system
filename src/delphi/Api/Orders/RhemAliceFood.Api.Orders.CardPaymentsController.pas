unit RhemAliceFood.Api.Orders.CardPaymentsController;

// Pagamento em maquininha (Smart TEF ou simulador):
//   GET/PUT /v1/establishments/{e}/payment-integration           configuração (payment_integration.write)
//   GET     /v1/establishments/{e}/payment-integration/options   o que a tela de recebimento usa
//   GET     /v1/establishments/{e}/card-payments[?order_id=]     sem comanda: o que pede atenção
//   POST    /v1/establishments/{e}/orders/{id}/card-payments     {payment_method_id, terminal_id,
//                                                                 amount_cents, installments,
//                                                                 idempotency_key, note?, items?}
//   POST    /v1/establishments/{e}/card-payments/{id}/{sync|cancel|record|refund}
// Simulador (sem sessão; vale a chave do terminal virtual, só em filial em simulação):
//   GET     /v1/payment-simulator/{key}
//   POST    /v1/payment-simulator/{key}/charges/{id}             {action}

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  // Cancela a NFC-e de um recebimento estornado; False se não foi possível agora.
  TCardRefundHook = reference to function(const ARequest: THorseRequest; const AEstablishmentId,
    ADocumentId: string): Boolean;

  TCardPaymentsController = class(TApiController)
  private
    procedure ReadSettings(Req: THorseRequest; Res: THorseResponse);
    procedure SaveSettings(Req: THorseRequest; Res: THorseResponse);
    procedure Options(Req: THorseRequest; Res: THorseResponse);
    procedure List(Req: THorseRequest; Res: THorseResponse);
    procedure Start(Req: THorseRequest; Res: THorseResponse);
    procedure Sync(Req: THorseRequest; Res: THorseResponse);
    procedure Cancel(Req: THorseRequest; Res: THorseResponse);
    procedure RecordApproved(Req: THorseRequest; Res: THorseResponse);
    procedure Refund(Req: THorseRequest; Res: THorseResponse);
    procedure SimulatorScreen(Req: THorseRequest; Res: THorseResponse);
    procedure SimulatorAction(Req: THorseRequest; Res: THorseResponse);
  public
    procedure RegisterRoutes; override;
  end;

var
  CardRefundHook: TCardRefundHook;

implementation

uses
  System.SysUtils, System.JSON, RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.Json,
  RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Orders.Controller,
  RhemAliceFood.Application.Orders.CardPayments, RhemAliceFood.Application.Orders.CardPorts;

const
  Base = '/v1/establishments/:establishment_id';

function Service(const Req: THorseRequest): TCardPaymentService;
begin
  Result := TApiScope.Resolve<TCardPaymentService>(Req);
end;

// Recebimento lançado pela maquininha: a NFC-e segue o mesmo gancho do pagamento manual (a emissão
// não repete nota existente e falha fiscal não gera nova cobrança).
procedure Reply(const Req: THorseRequest; const Res: THorseResponse; const AView: TCardPaymentView;
  const AStatus: Integer = 200);
var
  View: TCardPaymentView;
begin
  View := AView;
  if (View.FiscalDocumentId <> '') and Assigned(CardRefundHook) and
    CardRefundHook(Req, Req.Params['establishment_id'], View.FiscalDocumentId) then
  begin
    View.FiscalDocumentId := '';
    View.Reason := '';
  end;
  if (AView.Status = 'recorded') and Assigned(OrderPaidHook) then
  try
    OrderPaidHook(Req, Req.Params['establishment_id'], AView.OrderId);
  except
  end;
  WriteJson(Res, AStatus, TJson.From<TCardPaymentView>(View));
end;

procedure TCardPaymentsController.RegisterRoutes;
begin
  THorse.Get(Base + '/payment-integration', ReadSettings);
  THorse.Put(Base + '/payment-integration', SaveSettings);
  THorse.Get(Base + '/payment-integration/options', Options);
  THorse.Get(Base + '/card-payments', List);
  THorse.Post(Base + '/orders/:order_id/card-payments', Start);
  THorse.Post(Base + '/card-payments/:intent_id/sync', Sync);
  THorse.Post(Base + '/card-payments/:intent_id/cancel', Cancel);
  THorse.Post(Base + '/card-payments/:intent_id/record', RecordApproved);
  THorse.Post(Base + '/card-payments/:intent_id/refund', Refund);
  THorse.Get('/v1/payment-simulator/:key', SimulatorScreen);
  THorse.Post('/v1/payment-simulator/:key/charges/:intent_id', SimulatorAction);
end;

procedure TCardPaymentsController.ReadSettings(Req: THorseRequest; Res: THorseResponse);
begin
  WriteJson(Res, 200, TJson.From<TCardSettingsView>(
    Service(Req).GetSettings(RequestCaller(Req), Req.Params['establishment_id'])));
end;

procedure TCardPaymentsController.SaveSettings(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Input: TCardSettingsInput;
begin
  Body := ReadJsonObject(Req);
  try
    Input := TJson.Read<TCardSettingsInput>(Body, False);
  finally
    Body.Free;
  end;
  WriteJson(Res, 200, TJson.From<TCardSettingsView>(
    Service(Req).SaveSettings(RequestCaller(Req), Req.Params['establishment_id'], Input)));
end;

procedure TCardPaymentsController.Options(Req: THorseRequest; Res: THorseResponse);
begin
  WriteJson(Res, 200, TJson.From<TCardSettingsView>(
    Service(Req).Options(RequestCaller(Req), Req.Params['establishment_id'])));
end;

procedure TCardPaymentsController.List(Req: THorseRequest; Res: THorseResponse);
begin
  WriteJson(Res, 200, TJSONObject.Create.AddPair('data', TJson.FromArray<TCardPaymentView>(
    Service(Req).List(RequestCaller(Req), Req.Params['establishment_id'], QueryValue(Req, 'order_id')))));
end;

procedure TCardPaymentsController.Start(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Input: TCardStart;
begin
  Body := ReadJsonObject(Req);
  try
    Input := TJson.Read<TCardStart>(Body, False);
  finally
    Body.Free;
  end;
  Reply(Req, Res, Service(Req).Start(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['order_id'],
    Input), 201);
end;

procedure TCardPaymentsController.Sync(Req: THorseRequest; Res: THorseResponse);
begin
  Reply(Req, Res, Service(Req).Sync(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['intent_id']));
end;

procedure TCardPaymentsController.Cancel(Req: THorseRequest; Res: THorseResponse);
begin
  Reply(Req, Res, Service(Req).Cancel(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['intent_id']));
end;

procedure TCardPaymentsController.RecordApproved(Req: THorseRequest; Res: THorseResponse);
begin
  Reply(Req, Res, Service(Req).RecordApproved(RequestCaller(Req), Req.Params['establishment_id'],
    Req.Params['intent_id']));
end;

procedure TCardPaymentsController.Refund(Req: THorseRequest; Res: THorseResponse);
begin
  Reply(Req, Res, Service(Req).Refund(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['intent_id']));
end;

procedure TCardPaymentsController.SimulatorScreen(Req: THorseRequest; Res: THorseResponse);
begin
  WriteJson(Res, 200, TJson.From<TSimulatorScreen>(
    TApiScope.Resolve<TPaymentSimulatorService>(Req).Screen(Req.Params['key'])));
end;

procedure TCardPaymentsController.SimulatorAction(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Action, Establishment: string;
begin
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['action']);
    Action := TextField(Body, 'action');
  finally
    Body.Free;
  end;
  Establishment := TApiScope.Resolve<TPaymentSimulatorService>(Req).Act(Req.Params['key'],
    Req.Params['intent_id'], Action);
  Service(Req).Reconcile(Establishment, Req.Params['intent_id']);
  // Retorno duplicado: o provedor confirma de novo e nada muda.
  if Action = 'duplicate' then
    Service(Req).Reconcile(Establishment, Req.Params['intent_id']);
  WriteJson(Res, 200, TJson.From<TSimulatorScreen>(
    TApiScope.Resolve<TPaymentSimulatorService>(Req).Screen(Req.Params['key'])));
end;

end.
