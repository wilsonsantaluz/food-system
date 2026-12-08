unit RhemAliceFood.Domain.Stock.StockPolicy;

// Política de estoque. Texto vazio = não informado.

interface

type
  TStockPolicy = record
    Id, CompanyId, EstablishmentId, ProductId, Mode, BaseUnitId: string;
    MinimumMilli: Integer;
    AllowNegative: Boolean;
    Active: Boolean;
    Version: Integer;
    CreatedAt, UpdatedAt: string;
  end;

// EDomainValidation com o código do campo quando inválido.
procedure ValidateStockPolicy(const AStockPolicy: TStockPolicy);

implementation

uses
  RhemAliceFood.Domain.Core.Validation;

procedure ValidateStockPolicy(const AStockPolicy: TStockPolicy);
begin
  CheckReference(AStockPolicy.ProductId, 'product_id', True);
  CheckChoice(AStockPolicy.Mode, 'mode', True, ['none', 'direct', 'recipe', 'batch']);
  CheckReference(AStockPolicy.BaseUnitId, 'base_unit_id', True);
  CheckRange(AStockPolicy.MinimumMilli, 'minimum_milli', 0, 1000000000);
end;

end.
