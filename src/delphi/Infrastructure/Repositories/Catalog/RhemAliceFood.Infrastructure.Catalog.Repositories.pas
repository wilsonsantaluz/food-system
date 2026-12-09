unit RhemAliceFood.Infrastructure.Catalog.Repositories;

// Cadastros do catálogo no Trysil, pelo repositório genérico (migração 036). Colunas opcionais
// em TTNullable: texto vazio é gravado como NULL.

interface

uses
  Trysil.Types, Trysil.Attributes, RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.Entities,
  RhemAliceFood.Infrastructure.Core.TrysilRepository;

type
  [TTable('categories')]
  [TSequence('seq_categories')]
  TCategoryRow = class(TScopedRow)
  public
    [TColumn('name')]
    Name: String;
    [TColumn('position')]
    Position: Integer;
  end;

  [TTable('units')]
  [TSequence('seq_units')]
  TUnitOfMeasureRow = class(TScopedRow)
  public
    [TColumn('code')]
    Code: String;
    [TColumn('description')]
    Description: String;
  end;

  [TTable('products')]
  [TSequence('seq_products')]
  TProductRow = class(TScopedRow)
  public
    [TColumn('code')]
    Code: String;
    [TColumn('description')]
    Description: String;
    [TColumn('category_id')]
    CategoryId: String;
    [TColumn('unit_id')]
    UnitId: String;
    [TColumn('requires_preparation')]
    RequiresPreparation: Integer;
    [TColumn('composition')]
    Composition: TTNullable<String>;
  end;

  [TTable('menus')]
  [TSequence('seq_menus')]
  TMenuRow = class(TEstablishmentRow)
  public
    [TColumn('name')]
    Name: String;
    [TColumn('channel')]
    Channel: String;
  end;

  [TTable('menu_items')]
  [TSequence('seq_menu_items')]
  TMenuEntryRow = class(TEstablishmentRow)
  public
    [TColumn('menu_id')]
    MenuId: String;
    [TColumn('product_id')]
    ProductId: String;
    [TColumn('position')]
    Position: Integer;
    [TColumn('available')]
    Available: Integer;
  end;

  [TTable('option_groups')]
  [TSequence('seq_option_groups')]
  TOptionGroupRow = class(TScopedRow)
  public
    [TColumn('question')]
    Question: String;
    [TColumn('min_answers')]
    MinAnswers: Integer;
    [TColumn('max_answers')]
    MaxAnswers: Integer;
    [TColumn('min_quantity')]
    MinQuantity: Integer;
    [TColumn('max_quantity')]
    MaxQuantity: Integer;
    [TColumn('pricing')]
    Pricing: String;
  end;

  [TTable('option_group_items')]
  [TSequence('seq_option_group_items')]
  TOptionGroupItemRow = class(TScopedRow)
  public
    [TColumn('option_group_id')]
    OptionGroupId: String;
    [TColumn('product_id')]
    ProductId: TTNullable<String>;
    [TColumn('description')]
    Description: String;
    [TColumn('additional_cents')]
    AdditionalCents: Int64;
    [TColumn('included')]
    Included: Integer;
    [TColumn('position')]
    Position: Integer;
  end;

  [TTable('prices')]
  [TSequence('seq_prices')]
  TPriceRow = class(TEstablishmentRow)
  public
    [TColumn('product_id')]
    ProductId: String;
    [TColumn('size_id')]
    SizeId: TTNullable<String>;
    [TColumn('channel')]
    Channel: String;
    [TColumn('valid_from')]
    ValidFrom: String;
    [TColumn('valid_until')]
    ValidUntil: TTNullable<String>;
    [TColumn('amount_cents')]
    AmountCents: Int64;
  end;

  [TTable('product_availability')]
  [TSequence('seq_product_availability')]
  TProductAvailabilityRow = class(TEstablishmentRow)
  public
    [TColumn('product_id')]
    ProductId: String;
    [TColumn('available')]
    Available: Integer;
  end;

  [TTable('product_fiscal')]
  [TSequence('seq_product_fiscal')]
  TProductFiscalRow = class(TScopedRow)
  public
    [TColumn('product_id')]
    ProductId: String;
    [TColumn('tax_profile_id')]
    TaxProfileId: TTNullable<String>;
    [TColumn('ncm')]
    Ncm: TTNullable<String>;
    [TColumn('cest')]
    Cest: TTNullable<String>;
    [TColumn('cfop')]
    Cfop: TTNullable<String>;
    [TColumn('origin')]
    Origin: TTNullable<String>;
    [TColumn('icms_cst')]
    IcmsCst: TTNullable<String>;
    [TColumn('pis_cst')]
    PisCst: TTNullable<String>;
    [TColumn('cofins_cst')]
    CofinsCst: TTNullable<String>;
    [TColumn('ibs_cbs_cst')]
    IbsCbsCst: TTNullable<String>;
    [TColumn('ibs_cbs_class')]
    IbsCbsClass: TTNullable<String>;
    [TColumn('service_fee_exempt')]
    ServiceFeeExempt: Integer;
  end;

  [TTable('product_sizes')]
  [TSequence('seq_product_sizes')]
  TProductSizeRow = class(TScopedRow)
  public
    [TColumn('product_id')]
    ProductId: String;
    [TColumn('name')]
    Name: String;
    [TColumn('code')]
    Code: TTNullable<String>;
    [TColumn('position')]
    Position: Integer;
  end;

  [TTable('product_option_groups')]
  [TSequence('seq_product_option_groups')]
  TProductOptionGroupRow = class(TScopedRow)
  public
    [TColumn('product_id')]
    ProductId: String;
    [TColumn('option_group_id')]
    OptionGroupId: String;
    [TColumn('position')]
    Position: Integer;
  end;

  [TTable('tax_profiles')]
  [TSequence('seq_tax_profiles')]
  TTaxProfileRow = class(TScopedRow)
  public
    [TColumn('name')]
    Name: String;
    [TColumn('ncm')]
    Ncm: TTNullable<String>;
    [TColumn('cest')]
    Cest: TTNullable<String>;
    [TColumn('cfop')]
    Cfop: String;
    [TColumn('origin')]
    Origin: TTNullable<String>;
    [TColumn('icms_cst')]
    IcmsCst: String;
    [TColumn('icms_rate_bps')]
    IcmsRateBps: Integer;
    [TColumn('pis_cst')]
    PisCst: TTNullable<String>;
    [TColumn('pis_rate_bps')]
    PisRateBps: Integer;
    [TColumn('cofins_cst')]
    CofinsCst: TTNullable<String>;
    [TColumn('cofins_rate_bps')]
    CofinsRateBps: Integer;
    [TColumn('ibs_cbs_cst')]
    IbsCbsCst: TTNullable<String>;
    [TColumn('ibs_cbs_class')]
    IbsCbsClass: TTNullable<String>;
    [TColumn('is_default')]
    IsDefault: Integer;
  end;

  TCategoryRepository = class(TRecordRepository<TCategoryRow, TCategoryData, TCategory>,
    IScopedRepository<TCategory>)
  strict protected
    function ListSpec: TListSpec; override;
  end;

  TUnitOfMeasureRepository = class(TRecordRepository<TUnitOfMeasureRow, TUnitOfMeasureData, TUnitOfMeasure>,
    IScopedRepository<TUnitOfMeasure>)
  strict protected
    function ListSpec: TListSpec; override;
  end;

  TProductRepository = class(TRecordRepository<TProductRow, TProductData, TProduct>, IScopedRepository<TProduct>)
  strict protected
    function ListSpec: TListSpec; override;
    function ReferenceSpec: TArray<TTableReference>; override;
  end;

  TMenuRepository = class(TRecordRepository<TMenuRow, TMenuData, TMenu>, IScopedRepository<TMenu>)
  strict protected
    function ListSpec: TListSpec; override;
  end;

  TMenuEntryRepository = class(TRecordRepository<TMenuEntryRow, TMenuEntryData, TMenuEntry>,
    IScopedRepository<TMenuEntry>)
  strict protected
    function ListSpec: TListSpec; override;
    function ReferenceSpec: TArray<TTableReference>; override;
  end;

  TOptionGroupRepository = class(TRecordRepository<TOptionGroupRow, TOptionGroupData, TOptionGroup>,
    IScopedRepository<TOptionGroup>)
  strict protected
    function ListSpec: TListSpec; override;
  end;

  TOptionGroupItemRepository = class(TRecordRepository<TOptionGroupItemRow, TOptionGroupItemData, TOptionGroupItem>,
    IScopedRepository<TOptionGroupItem>)
  strict protected
    function ListSpec: TListSpec; override;
    function ReferenceSpec: TArray<TTableReference>; override;
  end;

  TPriceRepository = class(TRecordRepository<TPriceRow, TPriceData, TPrice>, IScopedRepository<TPrice>)
  strict protected
    function ConflictRules: TArray<string>; override;
    function ListSpec: TListSpec; override;
    function ReferenceSpec: TArray<TTableReference>; override;
  end;

  TProductAvailabilityRepository = class(TRecordRepository<TProductAvailabilityRow, TProductAvailabilityData,
    TProductAvailability>, IScopedRepository<TProductAvailability>)
  strict protected
    function ListSpec: TListSpec; override;
    function ReferenceSpec: TArray<TTableReference>; override;
  end;

  TProductFiscalRepository = class(TRecordRepository<TProductFiscalRow, TProductFiscalData, TProductFiscal>,
    IScopedRepository<TProductFiscal>)
  strict protected
    function ListSpec: TListSpec; override;
    function ReferenceSpec: TArray<TTableReference>; override;
  end;

  TProductSizeRepository = class(TRecordRepository<TProductSizeRow, TProductSizeData, TProductSize>,
    IScopedRepository<TProductSize>)
  strict protected
    function ListSpec: TListSpec; override;
    function ReferenceSpec: TArray<TTableReference>; override;
  end;

  TProductOptionGroupRepository = class(TRecordRepository<TProductOptionGroupRow, TProductOptionGroupData,
    TProductOptionGroup>, IScopedRepository<TProductOptionGroup>)
  strict protected
    function ListSpec: TListSpec; override;
    function ReferenceSpec: TArray<TTableReference>; override;
  end;

  TTaxProfileRepository = class(TRecordRepository<TTaxProfileRow, TTaxProfileData, TTaxProfile>,
    IScopedRepository<TTaxProfile>)
  strict protected
    function ListSpec: TListSpec; override;
  end;

implementation

function Spec(const AScope: string; const ASearch, ASort, ANumeric, AFilter: TArray<string>;
  const ADefaultOrder: string): TListSpec;
begin
  Result := Default(TListSpec);
  Result.ScopeColumn := AScope;
  Result.SearchColumns := ASearch;
  Result.SortColumns := ASort;
  Result.NumericColumns := ANumeric;
  Result.FilterColumns := AFilter;
  Result.DefaultOrder := ADefaultOrder;
end;

function TCategoryRepository.ListSpec: TListSpec;
begin
  Result := Spec('company_id', ['name'], ['name', 'position'], ['position'], [], '"POSITION", name');
end;

function TUnitOfMeasureRepository.ListSpec: TListSpec;
begin
  Result := Spec('company_id', ['description'], ['code', 'description'], [], [], 'code');
end;

function TProductRepository.ListSpec: TListSpec;
begin
  Result := Spec('company_id', ['description'], ['code', 'description', 'category_id', 'unit_id',
    'requires_preparation', 'composition'], ['requires_preparation'], ['category_id', 'unit_id'], 'code');
end;

function TProductRepository.ReferenceSpec: TArray<TTableReference>;
begin
  Result := [TTableReference.Create('category_id', 'categories'), TTableReference.Create('unit_id', 'units')];
end;

function TMenuRepository.ListSpec: TListSpec;
begin
  Result := Spec('establishment_id', ['name'], ['name', 'channel'], [], ['channel'], 'channel, name');
end;

function TMenuEntryRepository.ListSpec: TListSpec;
begin
  Result := Spec('establishment_id', [], ['menu_id', 'product_id', 'position', 'available'],
    ['position', 'available'], ['menu_id', 'product_id'], 'menu_id, "POSITION"');
end;

function TMenuEntryRepository.ReferenceSpec: TArray<TTableReference>;
begin
  Result := [TTableReference.Create('menu_id', 'menus', True), TTableReference.Create('product_id', 'products')];
end;

function TOptionGroupRepository.ListSpec: TListSpec;
begin
  Result := Spec('company_id', ['question'], ['question', 'min_answers', 'max_answers', 'min_quantity',
    'max_quantity', 'pricing'], ['min_answers', 'max_answers', 'min_quantity', 'max_quantity'], [], 'question');
end;

function TOptionGroupItemRepository.ListSpec: TListSpec;
begin
  Result := Spec('company_id', ['description'], ['option_group_id', 'product_id', 'description', 'additional_cents',
    'included', 'position'], ['additional_cents', 'included', 'position'], ['option_group_id', 'product_id'],
    'option_group_id, "POSITION", description');
end;

function TOptionGroupItemRepository.ReferenceSpec: TArray<TTableReference>;
begin
  Result := [TTableReference.Create('option_group_id', 'option_groups'),
    TTableReference.Create('product_id', 'products')];
end;

// Vigências sobrepostas são recusadas pelo gatilho prices_no_overlap.
function TPriceRepository.ConflictRules: TArray<string>;
begin
  Result := ['price_overlap', 'price_size_mismatch'];
end;

function TPriceRepository.ListSpec: TListSpec;
begin
  Result := Spec('establishment_id', [], ['product_id', 'size_id', 'channel', 'valid_from', 'valid_until', 'amount_cents'],
    ['amount_cents'], ['product_id', 'channel', 'size_id'], 'product_id, channel, valid_from');
end;

function TPriceRepository.ReferenceSpec: TArray<TTableReference>;
begin
  Result := [TTableReference.Create('product_id', 'products')];
end;

function TProductAvailabilityRepository.ListSpec: TListSpec;
begin
  Result := Spec('establishment_id', [], ['product_id', 'available'], ['available'], ['product_id'], 'product_id');
end;

function TProductAvailabilityRepository.ReferenceSpec: TArray<TTableReference>;
begin
  Result := [TTableReference.Create('product_id', 'products')];
end;

function TProductFiscalRepository.ListSpec: TListSpec;
begin
  Result := Spec('company_id', [], ['product_id', 'tax_profile_id', 'ncm', 'cest', 'cfop', 'origin', 'icms_cst',
    'pis_cst', 'cofins_cst', 'ibs_cbs_cst', 'ibs_cbs_class', 'service_fee_exempt'], ['service_fee_exempt'],
    ['product_id', 'tax_profile_id'], 'product_id');
end;

function TProductFiscalRepository.ReferenceSpec: TArray<TTableReference>;
begin
  Result := [TTableReference.Create('product_id', 'products'),
    TTableReference.Create('tax_profile_id', 'tax_profiles')];
end;

function TProductSizeRepository.ListSpec: TListSpec;
begin
  Result := Spec('company_id', ['name'], ['product_id', 'name', 'code', 'position'], ['position'],
    ['product_id'], 'product_id, "POSITION", name');
end;

function TProductSizeRepository.ReferenceSpec: TArray<TTableReference>;
begin
  Result := [TTableReference.Create('product_id', 'products')];
end;

function TProductOptionGroupRepository.ListSpec: TListSpec;
begin
  Result := Spec('company_id', [], ['product_id', 'option_group_id', 'position'], ['position'],
    ['product_id', 'option_group_id'], 'product_id, "POSITION"');
end;

function TProductOptionGroupRepository.ReferenceSpec: TArray<TTableReference>;
begin
  Result := [TTableReference.Create('product_id', 'products'),
    TTableReference.Create('option_group_id', 'option_groups')];
end;

function TTaxProfileRepository.ListSpec: TListSpec;
begin
  Result := Spec('company_id', ['name'], ['name', 'ncm', 'cest', 'cfop', 'origin', 'icms_cst', 'icms_rate_bps',
    'pis_cst', 'pis_rate_bps', 'cofins_cst', 'cofins_rate_bps', 'ibs_cbs_cst', 'ibs_cbs_class', 'is_default'],
    ['icms_rate_bps', 'pis_rate_bps', 'cofins_rate_bps', 'is_default'], [], 'name');
end;

end.
