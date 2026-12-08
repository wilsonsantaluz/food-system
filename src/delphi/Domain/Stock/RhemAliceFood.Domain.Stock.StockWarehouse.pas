unit RhemAliceFood.Domain.Stock.StockWarehouse;

// Depósito. Texto vazio = não informado.

interface

type
  TStockWarehouse = record
    Id, CompanyId, EstablishmentId, Code, Name: string;
    IsDefault: Boolean;
    Active: Boolean;
    Version: Integer;
    CreatedAt, UpdatedAt: string;
  end;

// EDomainValidation com o código do campo quando inválido.
procedure ValidateStockWarehouse(const AStockWarehouse: TStockWarehouse);

implementation

uses
  RhemAliceFood.Domain.Core.Validation;

procedure ValidateStockWarehouse(const AStockWarehouse: TStockWarehouse);
begin
  CheckCode(AStockWarehouse.Code, 'code', True, 20);
  CheckText(AStockWarehouse.Name, 'name', True, 80);
end;

end.
