unit RhemAliceFood.Domain.Stock.Entities;

// Cadastros do estoque por filial: depósitos, políticas por produto, conversões de unidade,
// fichas técnicas e suas linhas. Quantidades em milésimos da unidade. Texto vazio = não
// informado.

interface

uses
  RhemAliceFood.Domain.Core.Entity;

type
  TStockWarehouseData = record
    Code, Name: string;
    IsDefault: Boolean;
  end;

  TStockWarehouse = class(TRecordEntity<TStockWarehouseData>)
  strict protected
    procedure Validate(const AData: TStockWarehouseData); override;
  end;

  TStockPolicyData = record
    ProductId, Mode, BaseUnitId: string;
    MinimumMilli: Integer;
    AllowNegative: Boolean;
  end;

  TStockPolicy = class(TRecordEntity<TStockPolicyData>)
  strict protected
    procedure Validate(const AData: TStockPolicyData); override;
  end;

  TStockConversionData = record
    ProductId, UnitId: string;
    FactorMilli: Integer;
  end;

  TStockConversion = class(TRecordEntity<TStockConversionData>)
  strict protected
    procedure Validate(const AData: TStockConversionData); override;
  end;

  TStockRecipeData = record
    ProductId, Name: string;
    YieldMilli: Integer;
    Notes: string;
  end;

  // Rendimento não informado = uma unidade (1000 milésimos).
  TStockRecipe = class(TRecordEntity<TStockRecipeData>)
  strict protected
    procedure Prepare(var AData: TStockRecipeData); override;
    procedure Validate(const AData: TStockRecipeData); override;
  end;

  TStockRecipeLineData = record
    RecipeId, ComponentProductId: string;
    QuantityMilli, LossMilli: Integer;
  end;

  // Linha da ficha técnica (o record TStockRecipeLine das regras é a leitura usada na explosão).
  TStockRecipeComponent = class(TRecordEntity<TStockRecipeLineData>)
  strict protected
    procedure Validate(const AData: TStockRecipeLineData); override;
  end;

implementation

uses
  RhemAliceFood.Domain.Core.Validation;

procedure TStockWarehouse.Validate(const AData: TStockWarehouseData);
begin
  CheckCode(AData.Code, 'code', True, 20);
  CheckText(AData.Name, 'name', True, 80);
end;

procedure TStockPolicy.Validate(const AData: TStockPolicyData);
begin
  CheckReference(AData.ProductId, 'product_id', True);
  CheckChoice(AData.Mode, 'mode', True, ['none', 'direct', 'recipe', 'batch']);
  CheckReference(AData.BaseUnitId, 'base_unit_id', True);
  CheckRange(AData.MinimumMilli, 'minimum_milli', 0, 1000000000);
end;

procedure TStockConversion.Validate(const AData: TStockConversionData);
begin
  CheckReference(AData.ProductId, 'product_id', True);
  CheckReference(AData.UnitId, 'unit_id', True);
  CheckRange(AData.FactorMilli, 'factor_milli', 1, 1000000000);
end;

procedure TStockRecipe.Prepare(var AData: TStockRecipeData);
begin
  if AData.YieldMilli = 0 then
    AData.YieldMilli := 1000;
end;

procedure TStockRecipe.Validate(const AData: TStockRecipeData);
begin
  CheckReference(AData.ProductId, 'product_id', True);
  CheckText(AData.Name, 'name', True, 80);
  CheckRange(AData.YieldMilli, 'yield_milli', 1, 1000000000);
  CheckText(AData.Notes, 'notes', False, 255);
end;

procedure TStockRecipeComponent.Validate(const AData: TStockRecipeLineData);
begin
  CheckReference(AData.RecipeId, 'recipe_id', True);
  CheckReference(AData.ComponentProductId, 'component_product_id', True);
  CheckRange(AData.QuantityMilli, 'quantity_milli', 1, 1000000000);
  CheckRange(AData.LossMilli, 'loss_milli', 0, 1000000000);
end;

end.
