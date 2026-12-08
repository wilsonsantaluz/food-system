unit RhemAliceFood.Domain.Catalog.ProductAvailability;

// Disponibilidade. Texto vazio = não informado.

interface

type
  TProductAvailability = record
    Id, CompanyId, EstablishmentId, ProductId: string;
    Available: Boolean;
    Active: Boolean;
    Version: Integer;
    CreatedAt, UpdatedAt: string;
  end;

// EDomainValidation com o código do campo quando inválido.
procedure ValidateProductAvailability(const AProductAvailability: TProductAvailability);

implementation

uses
  RhemAliceFood.Domain.Core.Validation;

procedure ValidateProductAvailability(const AProductAvailability: TProductAvailability);
begin
  CheckReference(AProductAvailability.ProductId, 'product_id', True);
end;

end.
