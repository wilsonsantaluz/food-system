unit RhemAliceFood.Domain.Financial.Payable;

// Contas a pagar da filial: título, baixas e regras de valor. Datas em AAAA-MM-DD, dinheiro em
// centavos. Baixa quita "valor pago + desconto - juros - multa" do título; nada se apaga: o
// estorno é uma baixa nova ligada à original.

interface

type
  TPayableData = record
    CategoryId, SupplierId, Description, Document, DueDate, CompetenceDate: string;
    AmountCents: Int64;
  end;

  TPayable = record
    Id, CompanyId, EstablishmentId, GroupId: string;
    Data: TPayableData;
    CategoryName, SupplierName: string;
    Installment, Installments, Version: Integer;
    // Quanto do título está quitado e quanto saiu de dinheiro (sem os estornados).
    SettledCents, PaidCents: Int64;
    CancelledAt, CancelReason: string;
    function OpenCents: Int64;
    // cancelled, paid, overdue ou open.
    function Status(const AToday: string): string;
  end;

  TPayablePayment = record
    Id, PayableId, PaidOn, PaymentMethodId, MethodDescription, Note, ReversalOf: string;
    CashMovementId, IdempotencyKey, CreatedBy, CreatedAt: string;
    AmountCents, DiscountCents, InterestCents, FineCents: Int64;
    // Já estornada por outro lançamento.
    Reversed: Boolean;
    function SettledCents: Int64;
  end;

  TPayableRules = record
  public const
    MaxCents = 10000000000;
    MaxCount = 120;
    class procedure Validate(const AData: TPayableData); static;
    class function ValidDate(const AText: string): Boolean; static;
    // Mesmo dia nos meses seguintes (31/01 + 1 = último dia de fevereiro).
    class function AddMonths(const ADate: string; const AMonths: Integer): string; static;
    // Divide o total em parcelas que somam exatamente o total (centavos de sobra nas primeiras).
    class function Split(const ATotalCents: Int64; const ACount: Integer): TArray<Int64>; static;
    // Quanto a baixa quita; EDomainValidation quando os valores não fecham com o saldo.
    class function Settle(const AOpenCents: Int64; const APayment: TPayablePayment): Int64; static;
  end;

implementation

uses
  System.SysUtils, System.DateUtils, RhemAliceFood.Domain.Core.Validation, RhemAliceFood.Domain.Core.Exceptions;

function TPayable.OpenCents: Int64;
begin
  if CancelledAt <> '' then
    Result := 0
  else
    Result := Data.AmountCents - SettledCents;
end;

function TPayable.Status(const AToday: string): string;
begin
  if CancelledAt <> '' then
    Result := 'cancelled'
  else if OpenCents <= 0 then
    Result := 'paid'
  else if Data.DueDate < AToday then
    Result := 'overdue'
  else
    Result := 'open';
end;

function TPayablePayment.SettledCents: Int64;
begin
  Result := AmountCents + DiscountCents - InterestCents - FineCents;
end;

function ParseDate(const AText: string; out AValue: TDateTime): Boolean;
var
  Settings: TFormatSettings;
begin
  if (Length(AText) <> 10) or (AText[5] <> '-') or (AText[8] <> '-') then
    Exit(False);
  Settings := TFormatSettings.Invariant;
  Settings.DateSeparator := '-';
  Settings.ShortDateFormat := 'yyyy-mm-dd';
  Result := TryStrToDate(AText, AValue, Settings) and (YearOf(AValue) >= 2000) and (YearOf(AValue) <= 2100);
end;

class function TPayableRules.ValidDate(const AText: string): Boolean;
var
  Value: TDateTime;
begin
  Result := ParseDate(AText, Value);
end;

class procedure TPayableRules.Validate(const AData: TPayableData);
begin
  CheckReference(AData.CategoryId, 'category_id', True);
  CheckReference(AData.SupplierId, 'supplier_id', False);
  CheckText(AData.Description, 'description', True, 120);
  CheckText(AData.Document, 'document', False, 30);
  if not ValidDate(AData.DueDate) then
    InvalidField('due_date');
  if not ValidDate(AData.CompetenceDate) then
    InvalidField('competence_date');
  CheckRange(AData.AmountCents, 'amount_cents', 1, MaxCents);
end;

class function TPayableRules.AddMonths(const ADate: string; const AMonths: Integer): string;
var
  Value: TDateTime;
begin
  if not ParseDate(ADate, Value) then
    InvalidField('due_date');
  Result := FormatDateTime('yyyy"-"mm"-"dd', IncMonth(Value, AMonths));
end;

class function TPayableRules.Split(const ATotalCents: Int64; const ACount: Integer): TArray<Int64>;
var
  I: Integer;
begin
  if (ACount < 1) or (ACount > MaxCount) or (ATotalCents < ACount) then
    InvalidField('count');
  SetLength(Result, ACount);
  for I := 0 to ACount - 1 do
  begin
    Result[I] := ATotalCents div ACount;
    if I < ATotalCents mod ACount then
      Inc(Result[I]);
  end;
end;

class function TPayableRules.Settle(const AOpenCents: Int64; const APayment: TPayablePayment): Int64;
begin
  CheckRange(APayment.AmountCents, 'amount_cents', 0, MaxCents);
  CheckRange(APayment.DiscountCents, 'discount_cents', 0, MaxCents);
  CheckRange(APayment.InterestCents, 'interest_cents', 0, MaxCents);
  CheckRange(APayment.FineCents, 'fine_cents', 0, MaxCents);
  Result := APayment.SettledCents;
  if Result <= 0 then
    InvalidField('amount_cents');
  if Result > AOpenCents then
    raise EDomainValidation.Create('amount_exceeds_balance');
end;

end.
