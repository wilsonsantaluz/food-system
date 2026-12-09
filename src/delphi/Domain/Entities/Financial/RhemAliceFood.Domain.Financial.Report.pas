unit RhemAliceFood.Domain.Financial.Report;

// Relatório anual do financeiro: DRE simplificado, fluxo e quebras por categoria e forma, a partir
// de somas por mês. Valores em centavos; no DRE o que reduz o resultado sai negativo.
// Margem em pontos-base sobre o total de entradas do mês, então nunca passa de 100%.

interface

type
  // Soma de um mês. Bucket: sales, fee, income:<grupo>, expense:<grupo>, interest, discount, flow:in, flow:out.
  TReportAmount = record
    Month: Integer;
    Bucket, Name: string;
    Cents: Int64;
  end;

  // Linha do relatório: um valor por mês (12) e o total do ano.
  TReportRow = record
    Key, Name: string;
    Months: TArray<Int64>;
    TotalCents: Int64;
  end;

  TFinancialReport = record
    Year: Integer;
    Dre, Flow, Expenses, Incomes, Methods, Fees: TArray<TReportRow>;
  end;

  TFinancialReportRules = record
  public
    class function Build(const AYear: Integer; const AAmounts: TArray<TReportAmount>): TFinancialReport; static;
  end;

implementation

uses
  System.StrUtils;

function NewRow(const AKey, AName: string): TReportRow;
begin
  Result.Key := AKey;
  Result.Name := AName;
  SetLength(Result.Months, 12);
  Result.TotalCents := 0;
end;

procedure Total(var ARow: TReportRow);
var
  Value: Int64;
begin
  ARow.TotalCents := 0;
  for Value in ARow.Months do
    Inc(ARow.TotalCents, Value);
end;

// Soma dos buckets que começam por APrefix.
function Sum(const AAmounts: TArray<TReportAmount>; const AKey, AName, APrefix: string): TReportRow;
var
  Amount: TReportAmount;
begin
  Result := NewRow(AKey, AName);
  for Amount in AAmounts do
    if StartsStr(APrefix, Amount.Bucket) and (Amount.Month >= 1) and (Amount.Month <= 12) then
      Inc(Result.Months[Amount.Month - 1], Amount.Cents);
  Total(Result);
end;

// Uma linha por nome dentro dos buckets que começam por APrefix.
function Breakdown(const AAmounts: TArray<TReportAmount>; const APrefix: string): TArray<TReportRow>;
var
  Amount: TReportAmount;
  I, Found: Integer;
begin
  Result := nil;
  for Amount in AAmounts do
  begin
    if not StartsStr(APrefix, Amount.Bucket) or (Amount.Month < 1) or (Amount.Month > 12) then
      Continue;
    Found := -1;
    for I := 0 to High(Result) do
      if Result[I].Name = Amount.Name then
        Found := I;
    if Found < 0 then
    begin
      Result := Result + [NewRow(Amount.Name, Amount.Name)];
      Found := High(Result);
    end;
    Inc(Result[Found].Months[Amount.Month - 1], Amount.Cents);
  end;
  for I := 0 to High(Result) do
    Total(Result[I]);
end;

// A + ASign * B, mês a mês.
function Combine(const AKey, AName: string; const A, B: TReportRow; const ASign: Integer): TReportRow;
var
  I: Integer;
begin
  Result := NewRow(AKey, AName);
  for I := 0 to 11 do
    Result.Months[I] := A.Months[I] + ASign * B.Months[I];
  Total(Result);
end;

function Negated(const AKey, AName: string; const ARow: TReportRow): TReportRow;
begin
  Result := Combine(AKey, AName, NewRow('', ''), ARow, -1);
end;

class function TFinancialReportRules.Build(const AYear: Integer;
  const AAmounts: TArray<TReportAmount>): TFinancialReport;
var
  Sales, Taxes, Fees, Net, OperatingIn, OperatingOut, Operating, FinancialRow, Other, BeforeTax: TReportRow;
  IncomeTax, Profit, Entries, Margin: TReportRow;
  I: Integer;
begin
  Sales := Sum(AAmounts, 'sales', 'Receita de vendas', 'sales');
  Taxes := Negated('taxes', 'Impostos', Sum(AAmounts, '', '', 'expense:tax'));
  Fees := Negated('fees', 'Taxas de cartão e Pix', Sum(AAmounts, '', '', 'fee'));
  Net := Combine('net', 'Receita líquida', Combine('', '', Sales, Taxes, 1), Fees, 1);
  OperatingIn := Sum(AAmounts, 'operating_income', 'Outras receitas operacionais', 'income:operating');
  OperatingOut := Negated('operating_expense', 'Despesas operacionais',
    Sum(AAmounts, '', '', 'expense:operating'));
  Operating := Combine('operating', 'Resultado operacional', Combine('', '', Net, OperatingIn, 1), OperatingOut, 1);
  FinancialRow := Combine('financial', 'Resultado financeiro',
    Combine('', '', Sum(AAmounts, '', '', 'income:financial'), Sum(AAmounts, '', '', 'discount'), 1),
    Combine('', '', Sum(AAmounts, '', '', 'expense:financial'), Sum(AAmounts, '', '', 'interest'), 1), -1);
  Other := Combine('other', 'Outras receitas e despesas',
    Combine('', '', Sum(AAmounts, '', '', 'income:other'), Sum(AAmounts, '', '', 'income:tax'), 1),
    Sum(AAmounts, '', '', 'expense:other'), -1);
  Other := Combine('other', Other.Name, Other, Sum(AAmounts, '', '', 'income:income_tax'), 1);
  BeforeTax := Combine('before_tax', 'Resultado antes do IR/CSLL',
    Combine('', '', Operating, FinancialRow, 1), Other, 1);
  IncomeTax := Negated('income_tax', 'IR/CSLL', Sum(AAmounts, '', '', 'expense:income_tax'));
  Profit := Combine('result', 'Resultado líquido', BeforeTax, IncomeTax, 1);

  Entries := Combine('', '', Combine('', '', Sales, Sum(AAmounts, '', '', 'income:'), 1),
    Sum(AAmounts, '', '', 'discount'), 1);
  Margin := NewRow('margin', 'Margem');
  for I := 0 to 11 do
    if Entries.Months[I] > 0 then
      Margin.Months[I] := Profit.Months[I] * 10000 div Entries.Months[I];
  if Entries.TotalCents > 0 then
    Margin.TotalCents := Profit.TotalCents * 10000 div Entries.TotalCents;

  Result.Year := AYear;
  Result.Dre := [Sales, Taxes, Fees, Net, OperatingIn, OperatingOut, Operating, FinancialRow, Other, BeforeTax,
    IncomeTax, Profit, Margin];
  Result.Flow := [Sum(AAmounts, 'in', 'Entradas', 'flow:in'), Sum(AAmounts, 'out', 'Saídas', 'flow:out')];
  Result.Flow := Result.Flow + [Combine('balance', 'Saldo do mês', Result.Flow[0], Result.Flow[1], -1)];
  Result.Expenses := Breakdown(AAmounts, 'expense:');
  Result.Incomes := Breakdown(AAmounts, 'income:');
  Result.Methods := Breakdown(AAmounts, 'sales');
  Result.Fees := Breakdown(AAmounts, 'fee');
end;

end.
