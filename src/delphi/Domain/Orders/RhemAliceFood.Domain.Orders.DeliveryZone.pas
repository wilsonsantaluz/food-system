unit RhemAliceFood.Domain.Orders.DeliveryZone;

// Região de entrega. Texto vazio = não informado.

interface

type
  TDeliveryZone = record
    Id, CompanyId, EstablishmentId, Description: string;
    FeeCents: Int64;
    EstimatedMinutes: Integer;
    Active: Boolean;
    Version: Integer;
    CreatedAt, UpdatedAt: string;
  end;

// EDomainValidation com o código do campo quando inválido.
procedure ValidateDeliveryZone(const ADeliveryZone: TDeliveryZone);

implementation

uses
  RhemAliceFood.Domain.Core.Validation;

procedure ValidateDeliveryZone(const ADeliveryZone: TDeliveryZone);
begin
  CheckText(ADeliveryZone.Description, 'description', True, 80);
  CheckRange(ADeliveryZone.FeeCents, 'fee_cents', 0, 999999);
  CheckRange(ADeliveryZone.EstimatedMinutes, 'estimated_minutes', 0, 1440);
end;

end.
