unit RhemAliceFood.Api.Customers.Controller;

// Conta-corrente do cliente (fiado, Fase 3). O cadastro é declarativo:
//   /v1/companies/{c}/customers[?q=nome, telefone ou documento]   e   /v1/companies/{c}/customer-addresses
// Aqui ficam:
//   GET  /v1/companies/{c}/customers/{id}/account[?limit=50]   extrato: limite, saldo, disponível
//                                                               e os últimos lançamentos (customers.read)
//   POST /v1/establishments/{e}/customers/{id}/receipts        {payment_method_id, amount_cents,
//                                                               reference?, note?, idempotency_key}
// O recebimento exige o caixa aberto de quem recebe (409 cash_not_open) e a permissão
// payments.write; entra no caixa na forma usada e abate o saldo (422 amount_exceeds_balance).

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TCustomersController = class(TApiController)
  private
    procedure ReadAccount(Req: THorseRequest; Res: THorseResponse);
    procedure Receive(Req: THorseRequest; Res: THorseResponse);
  public
    procedure RegisterRoutes; override;
  end;

implementation

uses
  System.SysUtils, System.JSON, RhemAliceFood.Domain.Rules.Resources, RhemAliceFood.Domain.Rules.Customers,
  RhemAliceFood.Application.Services.Customers, RhemAliceFood.Api.Common, RhemAliceFood.Api.Core.RequestContext;

function Service(const ARequest: THorseRequest): TCustomerService;
begin
  Result := TApiScope.Resolve<TCustomerService>(ARequest);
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

function Nullable(const AText: string): TJSONValue;
begin
  if AText = '' then Result := TJSONNull.Create else Result := TJSONString.Create(AText);
end;

function AccountJson(const AAccount: TCustomerAccount): TJSONObject;
var
  Entries: TJSONArray;
  Entry: TLedgerEntry;
  Line: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('customer_id', AAccount.Customer.Id);
  Result.AddPair('name', AAccount.Customer.Name);
  Result.AddPair('active', TJSONBool.Create(AAccount.Customer.Active));
  Result.AddPair('credit_limit_cents', TJSONNumber.Create(AAccount.Customer.CreditLimitCents));
  Result.AddPair('balance_cents', TJSONNumber.Create(AAccount.Customer.BalanceCents));
  Result.AddPair('available_cents', TJSONNumber.Create(
    TCustomerRules.Available(AAccount.Customer.BalanceCents, AAccount.Customer.CreditLimitCents)));
  Entries := TJSONArray.Create;
  Result.AddPair('entries', Entries);
  for Entry in AAccount.Entries do
  begin
    Line := TJSONObject.Create;
    Line.AddPair('id', Entry.Id);
    Line.AddPair('kind', TCustomerRules.KindText(Entry.Kind));
    Line.AddPair('amount_cents', TJSONNumber.Create(Entry.AmountCents));
    Line.AddPair('balance_cents', TJSONNumber.Create(Entry.BalanceCents));
    Line.AddPair('establishment_id', Entry.EstablishmentId);
    Line.AddPair('order_id', Nullable(Entry.OrderId));
    Line.AddPair('payment_id', Nullable(Entry.PaymentId));
    Line.AddPair('payment_method_id', Nullable(Entry.PaymentMethodId));
    Line.AddPair('method_code', Nullable(Entry.MethodCode));
    Line.AddPair('cash_session_id', Nullable(Entry.CashSessionId));
    Line.AddPair('note', Nullable(Entry.Note));
    Line.AddPair('created_by', Entry.CreatedBy);
    Line.AddPair('created_at', Entry.CreatedAt);
    Entries.AddElement(Line);
  end;
end;

procedure TCustomersController.RegisterRoutes;
begin
  THorse.Get('/v1/companies/:company_id/customers/:id/account', ReadAccount);
  THorse.Post('/v1/establishments/:establishment_id/customers/:id/receipts', Receive);
end;

procedure TCustomersController.ReadAccount(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Limit: Integer;
  Text: string;
begin
  Context := TApiRequestContext.Current(Req);
  Text := QueryValue(Req, 'limit');
  Limit := DefaultLedgerLimit;
  if (Text <> '') and not TryStrToInt(Text, Limit) then
    raise EResourceValidation.Create('invalid_filter');
  WriteJson(Res, 200, AccountJson(Service(Req).Account(BearerToken(Req), Req.Params['company_id'],
    Req.Params['id'], Limit, Context.RequestId, Context.RemoteIp)));
end;

procedure TCustomersController.Receive(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
  Request: TReceiptRequest;
  Account: TCustomerAccount;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['payment_method_id', 'amount_cents', 'reference', 'note', 'idempotency_key']);
    Request.PaymentMethodId := TextField(Body, 'payment_method_id');
    Request.AmountCents := IntField(Body, 'amount_cents');
    Request.Reference := OptionalText(Body, 'reference');
    Request.Note := OptionalText(Body, 'note');
    Request.IdempotencyKey := TextField(Body, 'idempotency_key');
    Account := Service(Req).Receive(BearerToken(Req), Req.Params['establishment_id'], Req.Params['id'], Request,
      Context.RequestId, Context.RemoteIp);
  finally
    Body.Free;
  end;
  WriteJson(Res, 201, AccountJson(Account));
end;

end.
