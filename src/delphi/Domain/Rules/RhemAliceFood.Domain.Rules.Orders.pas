unit RhemAliceFood.Domain.Rules.Orders;

// Regras puras de comandas (proposta D9, aprovada como recomendada em 2026-11-30).
// Valores sempre em centavos inteiros (AU-02); percentuais em pontos-base (1000 = 10%).

interface

uses
  System.SysUtils;

type
  EOrderRule = class(Exception);

  TOrderStatus = (osOpen, osClosing, osPaid, osCancelled);
  TItemStatus = (isPending, isSent, isCancelled);

  TPaymentMethod = (pmCash, pmPix, pmDebit, pmCredit, pmVoucher);

  TOrderRules = class
  public
    class function StatusText(const AStatus: TOrderStatus): string; static;
    class function ParseStatus(const AText: string): TOrderStatus; static;
    class function ItemStatusText(const AStatus: TItemStatus): string; static;
    class function ParseItemStatus(const AText: string): TItemStatus; static;
    class function MethodText(const AMethod: TPaymentMethod): string; static;
    class function TryParseMethod(const AText: string; out AMethod: TPaymentMethod): Boolean; static;
    // FC-02: taxa sobre a base (itens não cancelados e não isentos), meio centavo para cima.
    class function ServiceFee(const ABaseCents: Int64; const ABps: Integer): Int64; static;
    // FC-04/FC-07: desconto não negativo e nunca maior que subtotal + taxa.
    class function Total(const ASubtotal, AServiceFee, ADiscount: Int64): Int64; static;
    // PG-03/PG-04: troco só em dinheiro; demais formas não podem passar do saldo.
    class function Change(const ABalance, AAmount: Int64; const AMethod: TPaymentMethod): Int64; static;
    // CPF (11) ou CNPJ (14) só com dígitos e dígitos verificadores válidos; '' = consumidor final.
    class function ValidCustomerDocument(const ADocument: string): Boolean; static;
  end;

implementation

const
  StatusNames: array[TOrderStatus] of string = ('open', 'closing', 'paid', 'cancelled');
  ItemNames: array[TItemStatus] of string = ('pending', 'sent', 'cancelled');
  MethodNames: array[TPaymentMethod] of string = ('cash', 'pix', 'debit', 'credit', 'voucher');

class function TOrderRules.StatusText(const AStatus: TOrderStatus): string;
begin
  Result := StatusNames[AStatus];
end;

class function TOrderRules.ParseStatus(const AText: string): TOrderStatus;
begin
  for Result := Low(TOrderStatus) to High(TOrderStatus) do
    if StatusNames[Result] = AText then
      Exit;
  raise EOrderRule.Create('invalid_order_status');
end;

class function TOrderRules.ItemStatusText(const AStatus: TItemStatus): string;
begin
  Result := ItemNames[AStatus];
end;

class function TOrderRules.ParseItemStatus(const AText: string): TItemStatus;
begin
  for Result := Low(TItemStatus) to High(TItemStatus) do
    if ItemNames[Result] = AText then
      Exit;
  raise EOrderRule.Create('invalid_item_status');
end;

class function TOrderRules.MethodText(const AMethod: TPaymentMethod): string;
begin
  Result := MethodNames[AMethod];
end;

class function TOrderRules.TryParseMethod(const AText: string; out AMethod: TPaymentMethod): Boolean;
var
  Method: TPaymentMethod;
begin
  AMethod := pmCash;
  for Method := Low(TPaymentMethod) to High(TPaymentMethod) do
    if MethodNames[Method] = AText then
    begin
      AMethod := Method;
      Exit(True);
    end;
  Result := False;
end;

class function TOrderRules.ServiceFee(const ABaseCents: Int64; const ABps: Integer): Int64;
begin
  if (ABaseCents < 0) or (ABps < 0) or (ABps > 10000) then
    raise EOrderRule.Create('invalid_service_fee');
  Result := (ABaseCents * ABps + 5000) div 10000;
end;

class function TOrderRules.Total(const ASubtotal, AServiceFee, ADiscount: Int64): Int64;
begin
  if ADiscount < 0 then
    raise EOrderRule.Create('invalid_field:discount_cents');
  if ADiscount > ASubtotal + AServiceFee then
    raise EOrderRule.Create('discount_exceeds_total');
  Result := ASubtotal + AServiceFee - ADiscount;
end;

class function TOrderRules.Change(const ABalance, AAmount: Int64; const AMethod: TPaymentMethod): Int64;
begin
  if AAmount <= 0 then
    raise EOrderRule.Create('invalid_field:amount_cents');
  if ABalance <= 0 then
    raise EOrderRule.Create('order_already_paid');
  if AAmount <= ABalance then
    Exit(0);
  if AMethod <> pmCash then
    raise EOrderRule.Create('amount_exceeds_balance');
  Result := AAmount - ABalance;
end;

function CheckDigits(const ADigits: string; const AWeights: array of Integer): Boolean;
var
  Base: string;
  Sum, Rest, Digit, I, J: Integer;
begin
  Base := Copy(ADigits, 1, Length(ADigits) - 2);
  for J := 0 to 1 do
  begin
    Sum := 0;
    for I := 1 to Length(Base) do
      Sum := Sum + (Ord(Base[I]) - Ord('0')) * AWeights[High(AWeights) - Length(Base) + I];
    Rest := Sum mod 11;
    if Rest < 2 then Digit := 0 else Digit := 11 - Rest;
    Base := Base + Chr(Ord('0') + Digit);
  end;
  Result := Base = ADigits;
end;

class function TOrderRules.ValidCustomerDocument(const ADocument: string): Boolean;
var
  C: Char;
begin
  if ADocument = '' then
    Exit(True);
  for C in ADocument do
    if not CharInSet(C, ['0'..'9']) then
      Exit(False);
  if Length(ADocument) = 11 then
    Result := (ADocument <> StringOfChar(ADocument[1], 11)) and
      CheckDigits(ADocument, [11, 10, 9, 8, 7, 6, 5, 4, 3, 2])
  else if Length(ADocument) = 14 then
    Result := (ADocument <> StringOfChar(ADocument[1], 14)) and
      CheckDigits(ADocument, [6, 5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2])
  else
    Result := False;
end;

end.
