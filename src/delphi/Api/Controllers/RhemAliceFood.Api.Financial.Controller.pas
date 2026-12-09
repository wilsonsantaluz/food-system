unit RhemAliceFood.Api.Financial.Controller;

// Rotas do contexto Financeiro (contratos HTTP inalterados):
//   /v1/companies/{c}/payment-methods[/{id}]                    cadastro (?fiscal_code=)
//   /v1/companies/{c}/financial-categories[/{id}]               cadastro (?kind=&parent_id=)
//   POST /v1/establishments/{e}/cash-sessions                   {opening_cents, note?}   abre
//   GET  /v1/establishments/{e}/cash-sessions/current           caixa aberto de quem chama
//   GET  /v1/establishments/{e}/cash-sessions?date=AAAA-MM-DD   caixas do dia (cash.manage)
//   GET  /v1/establishments/{e}/cash-sessions/{id}              (ETag = versão)
//   POST .../cash-sessions/{id}/movements                       {kind: supply|withdrawal, amount_cents, reason}
//   POST .../cash-sessions/{id}/close      (If-Match)           {counted: [{payment_method_id, amount_cents}], note?}
// O caixa aberto traz os movimentos e o esperado por forma em tempo real; contado e diferença
// aparecem depois do fechamento. Conflito de estado do caixa: 409.

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TFinancialController = class(TApiController)
  private
    procedure ListSessions(Req: THorseRequest; Res: THorseResponse);
    procedure OpenSession(Req: THorseRequest; Res: THorseResponse);
    procedure CurrentSession(Req: THorseRequest; Res: THorseResponse);
    procedure ReadSession(Req: THorseRequest; Res: THorseResponse);
    procedure AddMovement(Req: THorseRequest; Res: THorseResponse);
    procedure CloseSession(Req: THorseRequest; Res: THorseResponse);
  public
    procedure RegisterRoutes; override;
  end;

implementation

uses
  System.SysUtils, System.JSON, System.Generics.Collections, RhemAliceFood.Domain.Core.Formats,
  RhemAliceFood.Domain.Financial.PaymentMethod, RhemAliceFood.Domain.Financial.Category,
  RhemAliceFood.Domain.Financial.CashRules, RhemAliceFood.Domain.Financial.Repositories,
  RhemAliceFood.Application.Financial.Services, RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.Errors,
  RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Core.Json, RhemAliceFood.Api.Core.RecordRoutes;

const
  Sessions = '/v1/establishments/:establishment_id/cash-sessions';

function Cash(const AReq: THorseRequest): TCashService;
begin
  Result := TApiScope.Resolve<TCashService>(AReq);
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

function IntField(const ABody: TJSONObject; const AName: string): Int64;
var
  Value: TJSONValue;
begin
  Value := ABody.GetValue(AName);
  if (Value = nil) or (Value is TJSONNull) then
    raise EResourceValidation.Create('required_field:' + AName);
  if not (Value is TJSONNumber) or not TryStrToInt64(Value.ToString, Result) then
    raise EResourceValidation.Create('invalid_field:' + AName);
end;

procedure WriteSession(const ARes: THorseResponse; const ASession: TCashSessionDto; const AStatus: Integer = 200);
begin
  WriteEtag(ARes, ASession.Version);
  WriteJson(ARes, AStatus, TJson.From<TCashSessionDto>(ASession));
end;

procedure TFinancialController.RegisterRoutes;
begin
  TRecordRoutes<TPaymentMethodData, TPaymentMethod>.Register('/v1/companies/:company_id/payment-methods',
    TPaymentMethodService, [], ['fiscal_code=01,02,03,04,05,10,11,12,13,15,16,17,18,19,20,21,22,90,99']);
  TRecordRoutes<TFinancialCategoryData, TFinancialCategory>.Register('/v1/companies/:company_id/financial-categories',
    TFinancialCategoryService, ['parent_id'], ['kind=income,expense']);
  THorse.Get(Sessions, ListSessions);
  THorse.Post(Sessions, OpenSession);
  THorse.Get(Sessions + '/current', CurrentSession);
  THorse.Get(Sessions + '/:session_id', ReadSession);
  THorse.Post(Sessions + '/:session_id/movements', AddMovement);
  THorse.Post(Sessions + '/:session_id/close', CloseSession);
end;

procedure TFinancialController.ListSessions(Req: THorseRequest; Res: THorseResponse);
var
  Found: TArray<TCashSessionDto>;
begin
  Found := Cash(Req).List(RequestCaller(Req), Req.Params['establishment_id'], QueryValue(Req, 'date'));
  WriteJson(Res, 200, ListEnvelope(TJson.FromArray<TCashSessionDto>(Found), 1, Length(Found), Length(Found)));
end;

procedure TFinancialController.OpenSession(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Session: TCashSessionDto;
begin
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['opening_cents', 'note']);
    Session := Cash(Req).Open(RequestCaller(Req), Req.Params['establishment_id'], IntField(Body, 'opening_cents'),
      OptionalText(Body, 'note'));
  finally
    Body.Free;
  end;
  WriteSession(Res, Session, 201);
end;

procedure TFinancialController.CurrentSession(Req: THorseRequest; Res: THorseResponse);
begin
  WriteSession(Res, Cash(Req).Current(RequestCaller(Req), Req.Params['establishment_id']));
end;

procedure TFinancialController.ReadSession(Req: THorseRequest; Res: THorseResponse);
begin
  WriteSession(Res, Cash(Req).Get(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['session_id']));
end;

procedure TFinancialController.AddMovement(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Session: TCashSessionDto;
begin
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['kind', 'amount_cents', 'reason']);
    Session := Cash(Req).AddMovement(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['session_id'],
      TextField(Body, 'kind'), IntField(Body, 'amount_cents'), OptionalText(Body, 'reason'));
  finally
    Body.Free;
  end;
  WriteSession(Res, Session, 201);
end;

procedure TFinancialController.CloseSession(Req: THorseRequest; Res: THorseResponse);
var
  Body, Line: TJSONObject;
  Value: TJSONValue;
  Counted: TJSONArray;
  Counts: TArray<TCashCount>;
  Count: TCashCount;
  Session: TCashSessionDto;
  Expected, I: Integer;
begin
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['counted', 'note']);
    Value := Body.GetValue('counted');
    if (Value = nil) or (Value is TJSONNull) then
      raise EResourceValidation.Create('required_field:counted');
    if not (Value is TJSONArray) then
      raise EResourceValidation.Create('invalid_field:counted');
    Counted := TJSONArray(Value);
    if Counted.Count > 20 then
      raise EResourceValidation.Create('invalid_field:counted');
    Counts := nil;
    for I := 0 to Counted.Count - 1 do
    begin
      if not (Counted.Items[I] is TJSONObject) then
        raise EResourceValidation.Create('invalid_field:counted');
      Line := TJSONObject(Counted.Items[I]);
      RequireOnlyFields(Line, ['payment_method_id', 'amount_cents']);
      Count.Method := LowerCase(TextField(Line, 'payment_method_id'));
      Count.AmountCents := IntField(Line, 'amount_cents');
      Counts := Counts + [Count];
    end;
    Session := Cash(Req).Close(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['session_id'], Counts,
      OptionalText(Body, 'note'), Expected);
  finally
    Body.Free;
  end;
  WriteSession(Res, Session);
end;

function HandleError(const E: Exception; const AReply: TErrorReply): Boolean;
begin
  Result := E is ECashConflict;
  if Result then
    AReply.Fail(409, E.Message);
end;

initialization
  RegisterErrorHandler(HandleError);

end.
