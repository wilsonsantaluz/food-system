unit RhemAliceFood.Infrastructure.Financial.Repositories;

// Cadastros do contexto Financeiro no Trysil, pelo repositório genérico (migrações 034 e 043).

interface

uses
  Trysil.Types, Trysil.Attributes, RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Financial.Category,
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

  [TTable('financial_categories')]
  [TSequence('seq_financial_categories')]
  TFinancialCategoryRow = class(TScopedRow)
  public
    [TColumn('name')]
    Name: String;
    [TColumn('parent_id')]
    ParentId: TTNullable<String>;
    [TColumn('kind')]
    Kind: String;
    [TColumn('dre_group')]
    DreGroup: TTNullable<String>;
    [TColumn('position')]
    Position: Integer;
  end;

  TFinancialCategoryRepository = class(TRecordRepository<TFinancialCategoryRow, TFinancialCategoryData,
    TFinancialCategory>, IScopedRepository<TFinancialCategory>)
  strict protected
    function ListSpec: TListSpec; override;
    function ReferenceSpec: TArray<TTableReference>; override;
  end;

implementation

function TFinancialCategoryRepository.ListSpec: TListSpec;
begin
  Result.ScopeColumn := 'company_id';
  Result.SearchColumns := ['name'];
  Result.SortColumns := ['name', 'kind', 'dre_group', 'position'];
  Result.NumericColumns := ['position'];
  Result.FilterColumns := ['kind', 'parent_id'];
  Result.DefaultOrder := '"POSITION", name';
end;

function TFinancialCategoryRepository.ReferenceSpec: TArray<TTableReference>;
begin
  Result := [TTableReference.Create('parent_id', 'financial_categories')];
end;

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
