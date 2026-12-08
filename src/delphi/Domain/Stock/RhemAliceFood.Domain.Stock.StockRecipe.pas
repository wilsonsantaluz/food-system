unit RhemAliceFood.Domain.Stock.StockRecipe;

// Ficha técnica. Texto vazio = não informado.

interface

type
  TStockRecipe = record
    Id, CompanyId, EstablishmentId, ProductId, Name, Notes: string;
    YieldMilli: Integer;
    Active: Boolean;
    Version: Integer;
    CreatedAt, UpdatedAt: string;
  end;

// EDomainValidation com o código do campo quando inválido.
procedure ValidateStockRecipe(const AStockRecipe: TStockRecipe);

implementation

uses
  RhemAliceFood.Domain.Core.Validation;

procedure ValidateStockRecipe(const AStockRecipe: TStockRecipe);
begin
  CheckReference(AStockRecipe.ProductId, 'product_id', True);
  CheckText(AStockRecipe.Name, 'name', True, 80);
  CheckRange(AStockRecipe.YieldMilli, 'yield_milli', 1, 1000000000);
  CheckText(AStockRecipe.Notes, 'notes', False, 255);
end;

end.
