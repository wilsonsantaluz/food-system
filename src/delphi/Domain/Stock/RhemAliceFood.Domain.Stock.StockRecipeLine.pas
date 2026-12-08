unit RhemAliceFood.Domain.Stock.StockRecipeLine;

// Insumo da ficha. Texto vazio = não informado.

interface

type
  TStockRecipeLine = record
    Id, CompanyId, EstablishmentId, RecipeId, ComponentProductId: string;
    QuantityMilli: Integer;
    LossMilli: Integer;
    Active: Boolean;
    Version: Integer;
    CreatedAt, UpdatedAt: string;
  end;

// EDomainValidation com o código do campo quando inválido.
procedure ValidateStockRecipeLine(const AStockRecipeLine: TStockRecipeLine);

implementation

uses
  RhemAliceFood.Domain.Core.Validation;

procedure ValidateStockRecipeLine(const AStockRecipeLine: TStockRecipeLine);
begin
  CheckReference(AStockRecipeLine.RecipeId, 'recipe_id', True);
  CheckReference(AStockRecipeLine.ComponentProductId, 'component_product_id', True);
  CheckRange(AStockRecipeLine.QuantityMilli, 'quantity_milli', 1, 1000000000);
  CheckRange(AStockRecipeLine.LossMilli, 'loss_milli', 0, 1000000000);
end;

end.
