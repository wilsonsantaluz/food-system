unit RhemAliceFood.Domain.Stock.StockConversion;

// Conversão de unidade. Texto vazio = não informado.

interface

type
  TStockConversion = record
    Id, CompanyId, EstablishmentId, ProductId, UnitId: string;
    FactorMilli: Integer;
    Active: Boolean;
    Version: Integer;
    CreatedAt, UpdatedAt: string;
  end;

// EDomainValidation com o código do campo quando inválido.
procedure ValidateStockConversion(const AStockConversion: TStockConversion);

implementation

uses
  RhemAliceFood.Domain.Core.Validation;

procedure ValidateStockConversion(const AStockConversion: TStockConversion);
begin
  CheckReference(AStockConversion.ProductId, 'product_id', True);
  CheckReference(AStockConversion.UnitId, 'unit_id', True);
  CheckRange(AStockConversion.FactorMilli, 'factor_milli', 1, 1000000000);
end;

end.
