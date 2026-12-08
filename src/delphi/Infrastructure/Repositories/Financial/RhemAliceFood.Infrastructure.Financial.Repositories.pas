unit RhemAliceFood.Infrastructure.Financial.Repositories;

// Cadastros do contexto Financeiro no Trysil, pelo repositório genérico (migração 034).

interface

uses
  Trysil.Types, Trysil.Attributes, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Financial.PaymentMethod, RhemAliceFood.Infrastructure.Core.TrysilRepository;

type
  [TTable('payment_methods')]
  [TSequence('seq_payment_methods')]
  TPaymentMethodRow = class(TScopedRow)
  public
    [TColumn('code')]
    Code: String;
    [TColumn('description')]
    Description: String;
    [TColumn('fiscal_code')]
    FiscalCode: String;
    [TColumn('requires_reference')]
    RequiresReference: Integer;
    [TColumn('allows_change')]
    AllowsChange: Integer;
    [TColumn('on_account')]
    OnAccount: Integer;
    [TColumn('position')]
    Position: Integer;
  end;

  TPaymentMethodRepository = class(TRecordRepository<TPaymentMethodRow, TPaymentMethodData, TPaymentMethod>,
    IScopedRepository<TPaymentMethod>)
  strict protected
    function ListSpec: TListSpec; override;
  end;

implementation

function TPaymentMethodRepository.ListSpec: TListSpec;
begin
  Result.ScopeColumn := 'company_id';
  Result.SearchColumns := ['description'];
  Result.SortColumns := ['code', 'description', 'fiscal_code', 'requires_reference', 'allows_change', 'on_account',
    'position'];
  Result.NumericColumns := ['requires_reference', 'allows_change', 'on_account', 'position'];
  Result.FilterColumns := ['fiscal_code'];
  Result.DefaultOrder := '"POSITION", description';
end;

end.
