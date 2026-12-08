unit RhemAliceFood.Domain.Dashboard.SalesRules;

// Regras puras do relatório de vendas: interpretação do período (limites ISO opcionais) e
// ticket médio. Sem banco, sem relógio embutido: a data corrente é injetada pelo serviço para
// que a regra seja determinística nos testes. Nenhum ponto flutuante.

interface

uses
  System.SysUtils;

type
  // Período inclusivo já resolvido, com limites no formato ISO yyyy-mm-dd.
  TSalesPeriod = record
    FromDate, ToDate: string;
  end;

  TSalesReportRules = class
  public
    // Data ISO yyyy-mm-dd válida. Mesma checagem usada pelo serviço de caixa.
    class function IsIsoDate(const AText: string): Boolean; static;
    // Resolve o período a partir dos limites opcionais e da data corrente (yyyy-mm-dd, data
    // comercial local). Vazio usa o padrão: to = hoje e from = to - 29 dias (30 dias
    // inclusivos). Devolve False somente quando from > to; formatos inválidos devem ser
    // checados antes com IsIsoDate.
    class function ResolvePeriod(const AFrom, ATo, AToday: string;
      out APeriod: TSalesPeriod): Boolean; static;
    // Ticket médio em centavos por pedido, divisão inteira; zero quando não há pedidos.
    class function AverageTicketCents(const APaidCents: Int64;
      const AOrdersCount: Integer): Int64; static;
  end;

implementation

uses
  System.DateUtils;

const
  IsoDateFormat = 'yyyy"-"mm"-"dd';

function IsoSettings: TFormatSettings;
begin
  Result := TFormatSettings.Invariant;
  Result.DateSeparator := '-';
  Result.ShortDateFormat := 'yyyy-mm-dd';
end;

function IsoToDate(const AText: string): TDateTime;
begin
  Result := StrToDate(AText, IsoSettings);
end;

class function TSalesReportRules.IsIsoDate(const AText: string): Boolean;
var
  Value: TDateTime;
begin
  if (Length(AText) <> 10) or (AText[5] <> '-') or (AText[8] <> '-') then Exit(False);
  Result := TryStrToDate(AText, Value, IsoSettings);
end;

class function TSalesReportRules.ResolvePeriod(const AFrom, ATo, AToday: string;
  out APeriod: TSalesPeriod): Boolean;
var
  FromText, ToText: string;
begin
  FromText := Trim(AFrom);
  ToText := Trim(ATo);
  if ToText = '' then ToText := AToday;
  if FromText = '' then
    FromText := FormatDateTime(IsoDateFormat, IncDay(IsoToDate(ToText), -29));
  // Datas ISO comparam corretamente como texto.
  if FromText > ToText then Exit(False);
  APeriod.FromDate := FromText;
  APeriod.ToDate := ToText;
  Result := True;
end;

class function TSalesReportRules.AverageTicketCents(const APaidCents: Int64;
  const AOrdersCount: Integer): Int64;
begin
  if AOrdersCount <= 0 then Exit(0);
  Result := APaidCents div AOrdersCount;
end;

end.
