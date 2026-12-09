unit RhemAliceFood.Domain.Financial.Receivable;

// Contas a receber: regra de taxa e prazo das formas que não entram na gaveta, e o recebível (uma
// linha por parcela). Taxa em pontos-base, dinheiro em centavos, datas em AAAA-MM-DD.

interface

uses
  RhemAliceFood.Domain.Core.Entity;

type
  // Bandeira e adquirente vazios valem para qualquer um. Vigência vazia = sem limite.
  TCardFeeRuleData = record
    PaymentMethodId, Brand, Acquirer: string;
    MinInstallments, MaxInstallments, FeeBps, Days: Integer;
    ValidFrom, ValidUntil: string;
  end;

  TCardFeeRule = class(TRecordEntity<TCardFeeRuleData>)
  strict protected
    procedure Validate(const AData: TCardFeeRuleData); override;
  end;

  TReceivable = record
    Id, CompanyId, EstablishmentId, PaymentId, PaymentMethodId, CategoryId: string;
    Description, Brand, Acquirer, SaleDate, ExpectedDate, ReceivedOn, CancelledAt, CancelReason: string;
    MethodDescription, CategoryName: string;
    GrossCents, FeeCents, ReceivedCents: Int64;
    Installment, Installments, Version: Integer;
    // Havia regra de taxa quando foi calculado; sem regra, é recalculado enquanto não recebido.
    HasRule: Boolean;
    function NetCents: Int64;
    // cancelled, received, late ou pending.
    function Status(const AToday: string): string;
  end;

  TReceivableRules = record
  public
    // A regra mais específica (bandeira, depois adquirente) e mais recente que vale para a venda;
    // -1 quando nenhuma vale.
    class function Choose(const ARules: TArray<TCardFeeRuleData>; const AMethodId, ABrand, AAcquirer,
      ASaleDate: string; const AInstallments: Integer): Integer; static;
    class function FeeOf(const AGrossCents: Int64; const AFeeBps: Integer): Int64; static;
    // Parte AIndex (de 0) de um total dividido; as partes somam exatamente o total.
    class function Part(const ATotalCents: Int64; const ACount, AIndex: Integer): Int64; static;
    class function AddDays(const ADate: string; const ADays: Integer): string; static;
  end;

implementation

uses
  System.SysUtils, System.DateUtils, RhemAliceFood.Domain.Core.Validation;

procedure TCardFeeRule.Validate(const AData: TCardFeeRuleData);
begin
  CheckReference(AData.PaymentMethodId, 'payment_method_id', True);
  CheckText(AData.Brand, 'brand', False, 30);
  CheckText(AData.Acquirer, 'acquirer', False, 40);
  CheckRange(AData.MinInstallments, 'min_installments', 1, 99);
  CheckRange(AData.MaxInstallments, 'max_installments', AData.MinInstallments, 99);
  CheckRange(AData.FeeBps, 'fee_bps', 0, 10000);
  CheckRange(AData.Days, 'days', 0, 400);
  CheckText(AData.ValidFrom, 'valid_from', False, 24);
  CheckText(AData.ValidUntil, 'valid_until', False, 24);
  if (AData.ValidFrom <> '') and (AData.ValidUntil <> '') and (AData.ValidUntil < AData.ValidFrom) then
    InvalidField('valid_until');
end;

function TReceivable.NetCents: Int64;
begin
  Result := GrossCents - FeeCents;
end;

function TReceivable.Status(const AToday: string): string;
begin
  if CancelledAt <> '' then
    Result := 'cancelled'
  else if ReceivedOn <> '' then
    Result := 'received'
  else if ExpectedDate < AToday then
    Result := 'late'
  else
    Result := 'pending';
end;

class function TReceivableRules.Choose(const ARules: TArray<TCardFeeRuleData>; const AMethodId, ABrand,
  AAcquirer, ASaleDate: string; const AInstallments: Integer): Integer;
var
  I, Score, Best: Integer;
  Rule: TCardFeeRuleData;
begin
  Result := -1;
  Best := -1;
  for I := 0 to High(ARules) do
  begin
    Rule := ARules[I];
    if (Rule.PaymentMethodId <> AMethodId) or (AInstallments < Rule.MinInstallments) or
      (AInstallments > Rule.MaxInstallments) then
      Continue;
    if ((Rule.Brand <> '') and not SameText(Rule.Brand, ABrand)) or
      ((Rule.Acquirer <> '') and not SameText(Rule.Acquirer, AAcquirer)) then
      Continue;
    if ((Rule.ValidFrom <> '') and (ASaleDate < Copy(Rule.ValidFrom, 1, 10))) or
      ((Rule.ValidUntil <> '') and (ASaleDate > Copy(Rule.ValidUntil, 1, 10))) then
      Continue;
    Score := 2 * Ord(Rule.Brand <> '') + Ord(Rule.Acquirer <> '');
    if (Score > Best) or ((Score = Best) and (Rule.ValidFrom > ARules[Result].ValidFrom)) then
    begin
      Best := Score;
      Result := I;
    end;
  end;
end;

class function TReceivableRules.FeeOf(const AGrossCents: Int64; const AFeeBps: Integer): Int64;
begin
  Result := (AGrossCents * AFeeBps + 5000) div 10000;
end;

class function TReceivableRules.Part(const ATotalCents: Int64; const ACount, AIndex: Integer): Int64;
begin
  Result := ATotalCents div ACount;
  if AIndex < ATotalCents mod ACount then
    Inc(Result);
end;

class function TReceivableRules.AddDays(const ADate: string; const ADays: Integer): string;
var
  Value: TDateTime;
begin
  Value := EncodeDate(StrToInt(Copy(ADate, 1, 4)), StrToInt(Copy(ADate, 6, 2)), StrToInt(Copy(ADate, 9, 2)));
  Result := FormatDateTime('yyyy"-"mm"-"dd', IncDay(Value, ADays));
end;

end.
