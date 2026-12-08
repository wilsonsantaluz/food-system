unit RhemAliceFood.Domain.Financial.CashRules;

// Regras puras do caixa (CX-01..04). Valores em centavos inteiros. O esperado de cada forma
// de pagamento é calculado a partir do saldo inicial e dos movimentos; a diferença do
// fechamento é contado - esperado (negativa = falta, positiva = sobra).

interface

uses
  System.SysUtils;

type
  ECashRule = class(Exception);

  TCashMovementKind = (ckSupply, ckWithdrawal, ckPayment, ckChange);

  TCashEntry = record
    Kind: TCashMovementKind;
    Method: string;
    AmountCents: Int64;
  end;

  TCashCount = record
    Method: string;
    AmountCents: Int64;
  end;

  TCashTotal = record
    Method: string;                 // id da forma de pagamento cadastrada
    Code, Description: string;      // rótulo da forma (preenchido na leitura, só para exibição)
    ExpectedCents, CountedCents, DifferenceCents: Int64;
  end;

  TCashRules = class
  public
    class function KindText(const AKind: TCashMovementKind): string; static;
    class function ParseKind(const AText: string): TCashMovementKind; static;
    // Esperado por forma: dinheiro (ACashMethod, a gaveta) = inicial + suprimentos - sangrias +
    // recebimentos - troco; demais formas = recebimentos. Dinheiro sempre aparece; as formas
    // saem em ordem alfabética da chave.
    class function Expected(const ACashMethod: string; const AOpeningCents: Int64;
      const AEntries: array of TCashEntry): TArray<TCashTotal>; static;
    // Junta o esperado aos valores contados (forma não informada conta zero; forma contada
    // sem movimento tem esperado zero). Contagem negativa ou forma repetida é rejeitada.
    class function Reconcile(const AExpected: array of TCashTotal; const ACounts: array of TCashCount): TArray<TCashTotal>; static;
  end;

implementation

uses
  System.Generics.Collections, System.Generics.Defaults;

const
  KindNames: array[TCashMovementKind] of string = ('supply', 'withdrawal', 'payment', 'change');

class function TCashRules.KindText(const AKind: TCashMovementKind): string;
begin
  Result := KindNames[AKind];
end;

class function TCashRules.ParseKind(const AText: string): TCashMovementKind;
begin
  for Result := Low(TCashMovementKind) to High(TCashMovementKind) do
    if KindNames[Result] = AText then
      Exit;
  raise ECashRule.Create('invalid_field:kind');
end;

function IndexOfMethod(const ATotals: TArray<TCashTotal>; const AMethod: string): Integer;
var
  I: Integer;
begin
  for I := 0 to High(ATotals) do
    if ATotals[I].Method = AMethod then
      Exit(I);
  Result := -1;
end;

procedure SortByMethod(var ATotals: TArray<TCashTotal>);
begin
  TArray.Sort<TCashTotal>(ATotals, TComparer<TCashTotal>.Construct(
    function(const A, B: TCashTotal): Integer
    begin
      Result := CompareStr(A.Method, B.Method);
    end));
end;

class function TCashRules.Expected(const ACashMethod: string; const AOpeningCents: Int64;
  const AEntries: array of TCashEntry): TArray<TCashTotal>;
var
  Entry: TCashEntry;
  Index: Integer;
  Total: TCashTotal;
begin
  if AOpeningCents < 0 then
    raise ECashRule.Create('invalid_field:opening_cents');
  if ACashMethod = '' then
    raise ECashRule.Create('cash_method_missing');
  Total := Default(TCashTotal);
  Total.Method := ACashMethod;
  Total.ExpectedCents := AOpeningCents;
  Result := [Total];
  for Entry in AEntries do
  begin
    Index := IndexOfMethod(Result, Entry.Method);
    if Index < 0 then
    begin
      Total := Default(TCashTotal);
      Total.Method := Entry.Method;
      Result := Result + [Total];
      Index := High(Result);
    end;
    case Entry.Kind of
      ckSupply, ckPayment: Inc(Result[Index].ExpectedCents, Entry.AmountCents);
      ckWithdrawal, ckChange: Dec(Result[Index].ExpectedCents, Entry.AmountCents);
    end;
  end;
  SortByMethod(Result);
end;

class function TCashRules.Reconcile(const AExpected: array of TCashTotal;
  const ACounts: array of TCashCount): TArray<TCashTotal>;
var
  Total: TCashTotal;
  Count: TCashCount;
  Index, I, J: Integer;
begin
  for I := 0 to High(ACounts) do
  begin
    if ACounts[I].AmountCents < 0 then
      raise ECashRule.Create('invalid_field:counted');
    for J := 0 to I - 1 do
      if ACounts[J].Method = ACounts[I].Method then
        raise ECashRule.Create('duplicate_method');
  end;
  Result := nil;
  for Total in AExpected do
    Result := Result + [Total];
  for I := 0 to High(Result) do
    Result[I].CountedCents := 0;
  for Count in ACounts do
  begin
    Index := IndexOfMethod(Result, Count.Method);
    if Index < 0 then
    begin
      Total := Default(TCashTotal);
      Total.Method := Count.Method;
      Result := Result + [Total];
      Index := High(Result);
    end;
    Result[Index].CountedCents := Count.AmountCents;
  end;
  for I := 0 to High(Result) do
    Result[I].DifferenceCents := Result[I].CountedCents - Result[I].ExpectedCents;
  SortByMethod(Result);
end;

end.
