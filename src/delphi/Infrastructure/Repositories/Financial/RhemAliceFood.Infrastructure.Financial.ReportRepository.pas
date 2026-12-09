unit RhemAliceFood.Infrastructure.Financial.ReportRepository;

// Somas por mês do relatório financeiro (uma consulta, datas em texto AAAA-MM-DD).

interface

uses
  System.SysUtils, FireDAC.Comp.Client, RhemAliceFood.Domain.Financial.Report,
  RhemAliceFood.Domain.Financial.Repositories, RhemAliceFood.Infrastructure.Core.AppDbContext;

type
  TFinancialReportRepository = class(TInterfacedObject, IFinancialReportRepository)
  private
    FConnection: TFDConnection;
    FDbRef: IInterface; // mantém o contexto da requisição vivo enquanto o repositório existir
  public
    constructor Create(const ADb: TAppDbContext);
    function Amounts(const AEstablishmentId: string; const AYear: Integer): TArray<TReportAmount>;
  end;

implementation

uses
  FireDAC.Stan.Param;

const
  // Pagamentos de venda confirmados.
  Sales = ' FROM order_payments p JOIN orders o ON o.id = p.order_id ' +
    'JOIN payment_methods m ON m.id = p.payment_method_id ' +
    'WHERE o.establishment_id = :e AND p.status = ''confirmed''';
  // Baixas de contas a pagar que valem (nem estorno nem estornadas).
  Paid = ' FROM payable_payments x JOIN payables a ON a.id = x.payable_id WHERE a.establishment_id = :e ' +
    'AND x.reversal_of IS NULL AND NOT EXISTS (SELECT 1 FROM payable_payments r WHERE r.reversal_of = x.id)';
  // Grupo do DRE: o da categoria, ou o da principal.
  Grouped = 'JOIN financial_categories c ON c.id = a.category_id ' +
    'LEFT JOIN financial_categories g ON g.id = c.parent_id ';

  Source =
    'SELECT o.business_date AS d, CAST(''sales'' AS VARCHAR(24)) AS bucket, ' +
      'CAST(m.description AS VARCHAR(200)) AS name, p.amount_cents - p.change_cents AS cents' + Sales +
    ' UNION ALL SELECT a.sale_date, ''fee'', m.description, a.fee_cents FROM receivables a ' +
      'JOIN payment_methods m ON m.id = a.payment_method_id ' +
      'WHERE a.establishment_id = :e AND a.cancelled_at IS NULL AND a.payment_id IS NOT NULL AND a.fee_cents > 0' +
    ' UNION ALL SELECT a.expected_date, ''income:'' || COALESCE(c.dre_group, g.dre_group), c.name, a.gross_cents ' +
      'FROM receivables a ' + Grouped +
      'WHERE a.establishment_id = :e AND a.cancelled_at IS NULL AND a.payment_id IS NULL' +
    ' UNION ALL SELECT a.competence_date, ''expense:'' || COALESCE(c.dre_group, g.dre_group), c.name, ' +
      'a.amount_cents FROM payables a ' + Grouped +
      'WHERE a.establishment_id = :e AND a.cancelled_at IS NULL' +
    ' UNION ALL SELECT x.paid_on, ''interest'', '''', x.interest_cents + x.fine_cents' + Paid +
    ' UNION ALL SELECT x.paid_on, ''discount'', '''', x.discount_cents' + Paid +
    // Fluxo: dinheiro das vendas, depósitos conferidos, fiado recebido e o que foi pago.
    ' UNION ALL SELECT o.business_date, ''flow:in'', '''', p.amount_cents - p.change_cents' + Sales +
      ' AND m.fiscal_code = ''01''' +
    ' UNION ALL SELECT a.received_on, ''flow:in'', '''', a.received_cents FROM receivables a ' +
      'WHERE a.establishment_id = :e AND a.cancelled_at IS NULL AND a.received_on IS NOT NULL' +
    ' UNION ALL SELECT SUBSTRING(l.created_at FROM 1 FOR 10), ''flow:in'', '''', l.amount_cents ' +
      'FROM customer_ledger l WHERE l.establishment_id = :e AND l.kind = ''credit''' +
    ' UNION ALL SELECT x.paid_on, ''flow:out'', '''', x.amount_cents' + Paid;

constructor TFinancialReportRepository.Create(const ADb: TAppDbContext);
begin
  inherited Create;
  FDbRef := ADb;
  FConnection := ADb.Connection;
end;

function TFinancialReportRepository.Amounts(const AEstablishmentId: string;
  const AYear: Integer): TArray<TReportAmount>;
var
  Q: TFDQuery;
  Amount: TReportAmount;
begin
  Q := TFDQuery.Create(nil);
  try
    Q.Connection := FConnection;
    Q.SQL.Text := 'SELECT CAST(SUBSTRING(q.d FROM 6 FOR 2) AS INTEGER) AS m, q.bucket, q.name, ' +
      'CAST(SUM(q.cents) AS BIGINT) AS cents FROM (' + Source + ') q WHERE SUBSTRING(q.d FROM 1 FOR 4) = :y ' +
      'GROUP BY 1, 2, 3 ORDER BY 2, 3, 1';
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('y').AsString := IntToStr(AYear);
    Q.Open;
    Result := nil;
    while not Q.Eof do
    begin
      Amount.Month := Q.FieldByName('m').AsInteger;
      Amount.Bucket := Trim(Q.FieldByName('bucket').AsString);
      Amount.Name := Q.FieldByName('name').AsString;
      Amount.Cents := Q.FieldByName('cents').AsLargeInt;
      if Amount.Cents <> 0 then
        Result := Result + [Amount];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

end.
