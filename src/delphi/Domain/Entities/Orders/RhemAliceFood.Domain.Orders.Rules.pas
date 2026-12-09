unit RhemAliceFood.Domain.Orders.Rules;

// Regras puras de comandas (proposta D9, aprovada como recomendada em 2026-11-30).
// Valores sempre em centavos inteiros (AU-02); percentuais em pontos-base (1000 = 10%).

interface

uses
  System.SysUtils;

type
  EOrderRule = class(Exception);

  TOrderStatus = (osOpen, osClosing, osPaid, osCancelled);
  TItemStatus = (isPending, isSent, isCancelled);


  TOrderRules = class
  public
    class function StatusText(const AStatus: TOrderStatus): string; static;
    class function ParseStatus(const AText: string): TOrderStatus; static;
    class function ItemStatusText(const AStatus: TItemStatus): string; static;
    class function ParseItemStatus(const AText: string): TItemStatus; static;
    // FC-02: taxa sobre a base (itens não cancelados e não isentos), meio centavo para cima.
    class function ServiceFee(const ABaseCents: Int64; const ABps: Integer): Int64; static;
    // FC-04/FC-07: desconto não negativo e nunca maior que subtotal + taxas. A taxa de entrega
    // (Fase 4) entra no total, mas fica fora da base da taxa de serviço.
    class function Total(const ASubtotal, AServiceFee, ADeliveryFee, ADiscount: Int64): Int64; static;
    // PG-03/PG-04: troco só nas formas que o permitem (dinheiro); as demais não passam do saldo.
    class function Change(const ABalance, AAmount: Int64; const AAllowsChange: Boolean): Int64; static;
    // CPF (11) ou CNPJ (14) só com dígitos e dígitos verificadores válidos; '' = consumidor final.
    class function ValidCustomerDocument(const ADocument: string): Boolean; static;
    // FC-05 (Fase 7): divide o valor em N partes iguais (1..99); os centavos que sobram vão para a
    // primeira parte. Valor negativo conta como zero.
    class function Split(const AAmount: Int64; const AParts: Integer): TArray<Int64>; static;
    // "Conferir e rachar": parte do total que cabe aos itens escolhidos, proporcional ao subtotal
    // (taxas, entrega e desconto rateados), arredondada ao centavo e limitada ao que falta pagar.
    class function ItemsShare(const AItemsCents, ASubtotal, ATotal, ABalance: Int64): Int64; static;
    // Várias comandas por mesa: a principal não tem nome; as demais têm nome de 1 a 40 letras.
    // ARequired = True para uma comanda nova nomeada (vazio não vale).
    class function ValidTabName(const AName: string; const ARequired: Boolean): Boolean; static;
    class function TabLimitReached(const AOpenTabs: Integer): Boolean; static;
  end;

const
  MaxTabNameLength = 40;
  MaxTabsPerTable = 20;

implementation

const
  StatusNames: array[TOrderStatus] of string = ('open', 'closing', 'paid', 'cancelled');
  ItemNames: array[TItemStatus] of string = ('pending', 'sent', 'cancelled');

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

class function TOrderRules.ServiceFee(const ABaseCents: Int64; const ABps: Integer): Int64;
begin
  if (ABaseCents < 0) or (ABps < 0) or (ABps > 10000) then
    raise EOrderRule.Create('invalid_service_fee');
  // Evita overflow intermediario com grandes quantidades e adicionais.
  Result := (ABaseCents div 10000) * ABps +
    ((ABaseCents mod 10000) * ABps + 5000) div 10000;
end;

class function TOrderRules.Total(const ASubtotal, AServiceFee, ADeliveryFee, ADiscount: Int64): Int64;
begin
  if ADiscount < 0 then
    raise EOrderRule.Create('invalid_field:discount_cents');
  if ADiscount > ASubtotal + AServiceFee + ADeliveryFee then
    raise EOrderRule.Create('discount_exceeds_total');
  Result := ASubtotal + AServiceFee + ADeliveryFee - ADiscount;
end;

class function TOrderRules.Change(const ABalance, AAmount: Int64; const AAllowsChange: Boolean): Int64;
begin
  if AAmount <= 0 then
    raise EOrderRule.Create('invalid_field:amount_cents');
  if ABalance <= 0 then
    raise EOrderRule.Create('order_already_paid');
  if AAmount <= ABalance then
    Exit(0);
  if not AAllowsChange then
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


class function TOrderRules.Split(const AAmount: Int64; const AParts: Integer): TArray<Int64>;
var
  I: Integer;
  Amount: Int64;
begin
  if (AParts < 1) or (AParts > 99) then
    raise EOrderRule.Create('invalid_field:parts');
  Amount := AAmount;
  if Amount < 0 then Amount := 0;
  SetLength(Result, AParts);
  for I := 0 to AParts - 1 do
    Result[I] := Amount div AParts;
  Result[0] := Result[0] + Amount mod AParts;
end;

class function TOrderRules.ValidTabName(const AName: string; const ARequired: Boolean): Boolean;
var
  Name: string;
begin
  Name := Trim(AName);
  Result := (Length(Name) <= MaxTabNameLength) and (not ARequired or (Name <> ''));
end;

class function TOrderRules.TabLimitReached(const AOpenTabs: Integer): Boolean;
begin
  Result := AOpenTabs >= MaxTabsPerTable;
end;

class function TOrderRules.ItemsShare(const AItemsCents, ASubtotal, ATotal, ABalance: Int64): Int64;
var
  Whole, Rest: Int64;
begin
  if (AItemsCents <= 0) or (ABalance <= 0) then Exit(0);
  if ASubtotal <= 0 then Exit(0);
  // AItemsCents * ATotal / ASubtotal sem estourar Int64: parte inteira exata e o resto em
  // ponto flutuante estendido, meio centavo para cima (o erro fica abaixo de meio centavo nos valores do sistema).
  Whole := ATotal div ASubtotal;
  Rest := ATotal mod ASubtotal;
  Result := AItemsCents * Whole + Trunc(Extended(AItemsCents) * Rest / ASubtotal + 0.5);
  if Result > ABalance then Result := ABalance;
  if Result < 0 then Result := 0;
end;

end.
