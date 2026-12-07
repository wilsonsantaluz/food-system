unit RhemAliceFood.Api.Customers.Contracts;

// Formato de transporte da conta-corrente: leitura do corpo e resposta JSON.

interface

uses
  System.JSON, RhemAliceFood.Application.Customers.Types;

function ParseReceivePayment(const ABody: TJSONObject): TReceivePaymentInput;
function CustomerAccountResponse(const AAccount: TCustomerAccount): TJSONObject;

implementation

uses
  System.SysUtils, RhemAliceFood.Domain.Rules.Resources, RhemAliceFood.Domain.Customers.Account, RhemAliceFood.Api.Common;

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

function CustomerAccountResponse(const AAccount: TCustomerAccount): TJSONObject;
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

function ParseReceivePayment(const ABody: TJSONObject): TReceivePaymentInput;
begin
  RequireOnlyFields(ABody, ['payment_method_id', 'amount_cents', 'reference', 'note', 'idempotency_key']);
  Result.PaymentMethodId := TextField(ABody, 'payment_method_id');
  Result.AmountCents := IntField(ABody, 'amount_cents');
  Result.Reference := OptionalText(ABody, 'reference');
  Result.Note := OptionalText(ABody, 'note');
  Result.IdempotencyKey := TextField(ABody, 'idempotency_key');
end;

end.
