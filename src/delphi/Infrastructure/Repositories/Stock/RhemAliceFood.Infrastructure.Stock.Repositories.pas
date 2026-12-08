unit RhemAliceFood.Infrastructure.Stock.Repositories;

// Cadastros do estoque no Trysil, pelo repositório genérico (migração 037). O razão, os saldos
// e os documentos de estoque ficam em Infrastructure.Stock.Repository (SQL próprio).

interface

uses
  Trysil.Types, Trysil.Attributes, RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.Entities,
  RhemAliceFood.Infrastructure.Core.TrysilRepository;

type
  [TTable('stock_warehouses')]
  [TSequence('seq_stock_warehouses')]
  TStockWarehouseRow = class(TEstablishmentRow)
  public
    [TColumn('code')]
    Code: String;
    [TColumn('name')]
    Name: String;
    [TColumn('is_default')]
    IsDefault: Integer;
  end;

  [TTable('stock_policies')]
  [TSequence('seq_stock_policies')]
  TStockPolicyRow = class(TEstablishmentRow)
  public
    [TColumn('product_id')]
    ProductId: String;
    [TColumn('mode')]
    Mode: String;
    [TColumn('base_unit_id')]
    BaseUnitId: String;
    [TColumn('minimum_milli')]
    MinimumMilli: Int64;
    [TColumn('allow_negative')]
    AllowNegative: Integer;
  end;

  [TTable('stock_conversions')]
  [TSequence('seq_stock_conversions')]
  TStockConversionRow = class(TEstablishmentRow)
  public
    [TColumn('product_id')]
    ProductId: String;
    [TColumn('unit_id')]
    UnitId: String;
    [TColumn('factor_milli')]
    FactorMilli: Int64;
  end;

  [TTable('stock_recipes')]
  [TSequence('seq_stock_recipes')]
  TStockRecipeRow = class(TEstablishmentRow)
  public
    [TColumn('product_id')]
    ProductId: String;
    [TColumn('name')]
    Name: String;
    [TColumn('yield_milli')]
    YieldMilli: Int64;
    [TColumn('notes')]
    Notes: TTNullable<String>;
  end;

  [TTable('stock_recipe_lines')]
  [TSequence('seq_stock_recipe_lines')]
  TStockRecipeLineRow = class(TEstablishmentRow)
  public
    [TColumn('recipe_id')]
    RecipeId: String;
    [TColumn('component_product_id')]
    ComponentProductId: String;
    [TColumn('quantity_milli')]
    QuantityMilli: Int64;
    [TColumn('loss_milli')]
    LossMilli: Int64;
  end;

  TStockWarehouseRepository = class(TRecordRepository<TStockWarehouseRow, TStockWarehouseData, TStockWarehouse>,
    IScopedRepository<TStockWarehouse>)
  strict protected
    function ListSpec: TListSpec; override;
  end;

  TStockPolicyRepository = class(TRecordRepository<TStockPolicyRow, TStockPolicyData, TStockPolicy>,
    IScopedRepository<TStockPolicy>)
  strict protected
    function ListSpec: TListSpec; override;
    function ReferenceSpec: TArray<TTableReference>; override;
  end;

  TStockConversionRepository = class(TRecordRepository<TStockConversionRow, TStockConversionData, TStockConversion>,
    IScopedRepository<TStockConversion>)
  strict protected
    function ListSpec: TListSpec; override;
    function ReferenceSpec: TArray<TTableReference>; override;
  end;

  TStockRecipeRepository = class(TRecordRepository<TStockRecipeRow, TStockRecipeData, TStockRecipe>,
    IScopedRepository<TStockRecipe>)
  strict protected
    function ListSpec: TListSpec; override;
    function ReferenceSpec: TArray<TTableReference>; override;
  end;

  TStockRecipeLineRepository = class(TRecordRepository<TStockRecipeLineRow, TStockRecipeLineData, TStockRecipeComponent>,
    IScopedRepository<TStockRecipeComponent>)
  strict protected
    function ListSpec: TListSpec; override;
    function ReferenceSpec: TArray<TTableReference>; override;
  end;

implementation

function Spec(const ASearch, ASort, ANumeric, AFilter: TArray<string>; const ADefaultOrder: string): TListSpec;
begin
  Result := Default(TListSpec);
  Result.ScopeColumn := 'establishment_id';
  Result.SearchColumns := ASearch;
  Result.SortColumns := ASort;
  Result.NumericColumns := ANumeric;
  Result.FilterColumns := AFilter;
  Result.DefaultOrder := ADefaultOrder;
end;

function TStockWarehouseRepository.ListSpec: TListSpec;
begin
  Result := Spec(['code', 'name'], ['code', 'name', 'is_default'], ['is_default'], [], 'is_default DESC, code');
end;

function TStockPolicyRepository.ListSpec: TListSpec;
begin
  Result := Spec([], ['product_id', 'mode', 'base_unit_id', 'minimum_milli', 'allow_negative'],
    ['minimum_milli', 'allow_negative'], ['product_id', 'base_unit_id'], 'product_id');
end;

function TStockPolicyRepository.ReferenceSpec: TArray<TTableReference>;
begin
  Result := [TTableReference.Create('product_id', 'products'), TTableReference.Create('base_unit_id', 'units')];
end;

function TStockConversionRepository.ListSpec: TListSpec;
begin
  Result := Spec([], ['product_id', 'unit_id', 'factor_milli'], ['factor_milli'], ['product_id', 'unit_id'],
    'product_id, unit_id');
end;

function TStockConversionRepository.ReferenceSpec: TArray<TTableReference>;
begin
  Result := [TTableReference.Create('product_id', 'products'), TTableReference.Create('unit_id', 'units')];
end;

function TStockRecipeRepository.ListSpec: TListSpec;
begin
  Result := Spec(['name'], ['product_id', 'name', 'yield_milli', 'notes'], ['yield_milli'], ['product_id'], 'name');
end;

function TStockRecipeRepository.ReferenceSpec: TArray<TTableReference>;
begin
  Result := [TTableReference.Create('product_id', 'products')];
end;

function TStockRecipeLineRepository.ListSpec: TListSpec;
begin
  Result := Spec([], ['recipe_id', 'component_product_id', 'quantity_milli', 'loss_milli'],
    ['quantity_milli', 'loss_milli'], ['recipe_id', 'component_product_id'], 'recipe_id');
end;

function TStockRecipeLineRepository.ReferenceSpec: TArray<TTableReference>;
begin
  Result := [TTableReference.Create('recipe_id', 'stock_recipes', True),
    TTableReference.Create('component_product_id', 'products')];
end;

end.
