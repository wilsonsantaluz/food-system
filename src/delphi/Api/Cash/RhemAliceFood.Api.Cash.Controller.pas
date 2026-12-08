unit RhemAliceFood.Api.Cash.Controller;

// Caixa do operador (CX-01..04). Rotas por filial:
//   POST /v1/establishments/{e}/cash-sessions                  {opening_cents, note?}   abre
//   GET  /v1/establishments/{e}/cash-sessions/current          caixa aberto de quem chama
//   GET  /v1/establishments/{e}/cash-sessions?date=AAAA-MM-DD  caixas do dia (cash.manage)
//   GET  /v1/establishments/{e}/cash-sessions/{id}             (ETag = versão)
//   POST .../cash-sessions/{id}/movements                      {kind: supply|withdrawal,
//                                                               amount_cents, reason}
//   POST .../cash-sessions/{id}/close     (If-Match)           {counted: [{payment_method_id,
//                                                               amount_cents}], note?}
// As formas são as cadastradas da empresa (payment-methods); a forma 01 é a gaveta de dinheiro.
// Como no Consumer (decisão do responsável, 2026-11-30, substitui o fechamento cego da Fase 1):
// o caixa aberto traz todos os movimentos (recebimentos com número, canal e mesa do pedido,
// troco, suprimentos e sangrias) e o esperado por forma em tempo real. Contado e diferença
// aparecem depois do fechamento.

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TCashController = class(TApiController)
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
  RhemAliceFood.Application.Cash.OpenCashSession,
  RhemAliceFood.Application.Cash.GetCurrentCashSession,
  RhemAliceFood.Application.Cash.GetCashSession,
  RhemAliceFood.Application.Cash.ListCashSessions,
  RhemAliceFood.Application.Cash.AddCashMovement,
  RhemAliceFood.Application.Cash.CloseCashSession,
  System.SysUtils, System.JSON, System.Generics.Collections, RhemAliceFood.Domain.Cash.Rules, RhemAliceFood.Domain.Core.Formats,
  RhemAliceFood.Application.Cash.Ports, RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext;

const
  Base = '/v1/establishments/:establishment_id/cash-sessions';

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

function Nullable(const AText: string): TJSONValue;
begin
  if AText = '' then Result := TJSONNull.Create else Result := TJSONString.Create(AText);
end;

function SessionJson(const ASession: TCashSession): TJSONObject;
var
  Movements, Totals: TJSONArray;
  Movement: TCashMovement;
  Total: TCashTotal;
  Line: TJSONObject;
  Closed: Boolean;
begin
  Closed := not ASession.IsOpen;
  Result := TJSONObject.Create;
  Result.AddPair('id', ASession.Id);
  Result.AddPair('operator_id', ASession.OperatorId);
  Result.AddPair('operator_name', Nullable(ASession.OperatorName));
  Result.AddPair('business_date', ASession.BusinessDate);
  Result.AddPair('status', ASession.Status);
  Result.AddPair('opened_at', ASession.OpenedAt);
  Result.AddPair('opening_cents', TJSONNumber.Create(ASession.OpeningCents));
  Result.AddPair('opening_note', Nullable(ASession.OpeningNote));
  Result.AddPair('closed_at', Nullable(ASession.ClosedAt));
  Result.AddPair('closed_by', Nullable(ASession.ClosedBy));
  Result.AddPair('closing_note', Nullable(ASession.ClosingNote));
  if Closed then
  begin
    Result.AddPair('counted_cents', TJSONNumber.Create(ASession.CountedCents));
    Result.AddPair('expected_cents', TJSONNumber.Create(ASession.ExpectedCents));
    Result.AddPair('difference_cents', TJSONNumber.Create(ASession.DifferenceCents));
  end
  else
  begin
    // Caixa aberto: esperado em tempo real (como no Consumer); contado e diferença só no fechamento.
    Result.AddPair('counted_cents', TJSONNull.Create);
    Result.AddPair('expected_cents', TJSONNumber.Create(ASession.ExpectedCents));
    Result.AddPair('difference_cents', TJSONNull.Create);
  end;
  Result.AddPair('version', TJSONNumber.Create(ASession.Version));
  Movements := TJSONArray.Create;
  Result.AddPair('movements', Movements);
  for Movement in ASession.Movements do
    begin
      Line := TJSONObject.Create;
      Line.AddPair('id', Movement.Id);
      Line.AddPair('kind', Movement.Kind);
      Line.AddPair('payment_method_id', Movement.Method);
      Line.AddPair('method_code', Movement.MethodCode);
      Line.AddPair('method_description', Movement.MethodDescription);
      Line.AddPair('amount_cents', TJSONNumber.Create(Movement.AmountCents));
      Line.AddPair('reason', Nullable(Movement.Reason));
      Line.AddPair('order_id', Nullable(Movement.OrderId));
      if Movement.OrderNumber > 0 then
        Line.AddPair('order_number', TJSONNumber.Create(Movement.OrderNumber))
      else
        Line.AddPair('order_number', TJSONNull.Create);
      Line.AddPair('order_channel', Nullable(Movement.OrderChannel));
      Line.AddPair('table_identification', Nullable(Movement.TableIdentification));
      Line.AddPair('payment_id', Nullable(Movement.PaymentId));
      Line.AddPair('customer_id', Nullable(Movement.CustomerId));
      Line.AddPair('created_by', Movement.CreatedBy);
      Line.AddPair('created_at', Movement.CreatedAt);
      Movements.AddElement(Line);
    end;
  Totals := TJSONArray.Create;
  Result.AddPair('totals', Totals);
  for Total in ASession.Totals do
  begin
    Line := TJSONObject.Create;
    Line.AddPair('payment_method_id', Total.Method);
    Line.AddPair('method_code', Total.Code);
    Line.AddPair('method_description', Total.Description);
    Line.AddPair('expected_cents', TJSONNumber.Create(Total.ExpectedCents));
    if Closed then
    begin
      Line.AddPair('counted_cents', TJSONNumber.Create(Total.CountedCents));
      Line.AddPair('difference_cents', TJSONNumber.Create(Total.DifferenceCents));
    end
    else
    begin
      Line.AddPair('counted_cents', TJSONNull.Create);
      Line.AddPair('difference_cents', TJSONNull.Create);
    end;
    Totals.AddElement(Line);
  end;
end;

procedure WriteSession(const AResponse: THorseResponse; const ASession: TCashSession; const AStatus: Integer = 200);
begin
  WriteEtag(AResponse, ASession.Version);
  WriteJson(AResponse, AStatus, SessionJson(ASession));
end;

procedure TCashController.RegisterRoutes;
begin
  THorse.Get(Base, ListSessions);
  THorse.Post(Base, OpenSession);
  THorse.Get(Base + '/current', CurrentSession);
  THorse.Get(Base + '/:session_id', ReadSession);
  THorse.Post(Base + '/:session_id/movements', AddMovement);
  THorse.Post(Base + '/:session_id/close', CloseSession);
end;

procedure TCashController.ListSessions(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Sessions: TArray<TCashSession>;
  Session: TCashSession;
  Data: TJSONArray;
begin
  Context := TApiRequestContext.Current(Req);
  Sessions := TApiScope.Resolve<TListCashSessions>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'], QueryValue(Req, 'date'),
    Context.RequestId, Context.RemoteIp);
  Data := TJSONArray.Create;
  for Session in Sessions do
    Data.AddElement(SessionJson(Session));
  WriteJson(Res, 200, ListEnvelope(Data, 1, Length(Sessions), Length(Sessions)));
end;

procedure TCashController.OpenSession(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
  Session: TCashSession;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['opening_cents', 'note']);
    Session := TApiScope.Resolve<TOpenCashSession>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'], IntField(Body, 'opening_cents'),
      OptionalText(Body, 'note'), Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteSession(Res, Session, 201);
end;

procedure TCashController.CurrentSession(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
begin
  Context := TApiRequestContext.Current(Req);
  WriteSession(Res, TApiScope.Resolve<TGetCurrentCashSession>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'], Context.RequestId,
    Context.RemoteIp));
end;

procedure TCashController.ReadSession(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
begin
  Context := TApiRequestContext.Current(Req);
  WriteSession(Res, TApiScope.Resolve<TGetCashSession>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'], Req.Params['session_id'],
    Context.RequestId, Context.RemoteIp));
end;

procedure TCashController.AddMovement(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
  Session: TCashSession;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['kind', 'amount_cents', 'reason']);
    Session := TApiScope.Resolve<TAddCashMovement>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'],
      Req.Params['session_id'], TextField(Body, 'kind'), IntField(Body, 'amount_cents'),
      OptionalText(Body, 'reason'), Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteSession(Res, Session, 201);
end;

procedure TCashController.CloseSession(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body, Line: TJSONObject;
  Value: TJSONValue;
  Counted: TJSONArray;
  Counts: TArray<TCashCount>;
  Count: TCashCount;
  Session: TCashSession;
  Expected: Integer;
  I: Integer;
begin
  Context := TApiRequestContext.Current(Req);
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
    Session := TApiScope.Resolve<TCloseCashSession>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'], Req.Params['session_id'],
      Counts, OptionalText(Body, 'note'), Expected, Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteSession(Res, Session);
end;

end.
