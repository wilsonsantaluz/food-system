unit RhemAliceFood.Domain.People.Account;

// Regras puras da conta-corrente do cliente (fiado, Fase 3). Saldo positivo = o cliente deve.
// Débito: venda no fiado, só até o limite de crédito do cliente (sem limite = fiado bloqueado).
// Crédito: recebimento do fiado, até o saldo devedor (não gera saldo a favor do cliente).

interface

uses
  System.SysUtils;

type
  ECustomerRule = class(Exception);

  TLedgerKind = (lkDebit, lkCredit);

  // Cliente como a conta-corrente o enxerga (a linha fica travada durante o lançamento).
  TCustomerAccountInfo = record
    Id, CompanyId, Name, Phone: string;
    Active: Boolean;
    CreditLimitCents, BalanceCents: Int64;
  end;

  TLedgerEntry = record
    Id, CompanyId, CustomerId, EstablishmentId, OrderId, PaymentId, PaymentMethodId, MethodCode: string;
    CashSessionId, CashMovementId, IdempotencyKey, Note, CreatedBy, CreatedAt: string;
    Kind: TLedgerKind;
    AmountCents, BalanceCents: Int64;
  end;

  TCustomerRules = class
  public
    class function KindText(const AKind: TLedgerKind): string; static;
    class function ParseKind(const AText: string): TLedgerKind; static;
    // Novo saldo depois de uma venda no fiado; credit_limit_exceeded se passar do limite.
    class function Debit(const ABalanceCents, ALimitCents, AAmountCents: Int64): Int64; static;
    // Novo saldo depois de um recebimento; amount_exceeds_balance se passar da dívida.
    class function Credit(const ABalanceCents, AAmountCents: Int64): Int64; static;
    // Quanto ainda cabe no limite (nunca negativo).
    class function Available(const ABalanceCents, ALimitCents: Int64): Int64; static;
  end;

implementation

const
  KindNames: array[TLedgerKind] of string = ('debit', 'credit');

class function TCustomerRules.KindText(const AKind: TLedgerKind): string;
begin
  Result := KindNames[AKind];
end;

class function TCustomerRules.ParseKind(const AText: string): TLedgerKind;
begin
  for Result := Low(TLedgerKind) to High(TLedgerKind) do
    if KindNames[Result] = AText then
      Exit;
  raise ECustomerRule.Create('invalid_ledger_kind');
end;

class function TCustomerRules.Debit(const ABalanceCents, ALimitCents, AAmountCents: Int64): Int64;
begin
  if AAmountCents <= 0 then
    raise ECustomerRule.Create('invalid_field:amount_cents');
  if ABalanceCents + AAmountCents > ALimitCents then
    raise ECustomerRule.Create('credit_limit_exceeded');
  Result := ABalanceCents + AAmountCents;
end;

class function TCustomerRules.Credit(const ABalanceCents, AAmountCents: Int64): Int64;
begin
  if AAmountCents <= 0 then
    raise ECustomerRule.Create('invalid_field:amount_cents');
  if AAmountCents > ABalanceCents then
    raise ECustomerRule.Create('amount_exceeds_balance');
  Result := ABalanceCents - AAmountCents;
end;

class function TCustomerRules.Available(const ABalanceCents, ALimitCents: Int64): Int64;
begin
  Result := ALimitCents - ABalanceCents;
  if Result < 0 then
    Result := 0;
end;

end.
