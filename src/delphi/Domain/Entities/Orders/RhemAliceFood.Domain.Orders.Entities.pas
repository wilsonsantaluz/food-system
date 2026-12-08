unit RhemAliceFood.Domain.Orders.Entities;

// Cadastro de vendas por filial: zonas de entrega (taxa em centavos e prazo estimado).

interface

uses
  RhemAliceFood.Domain.Core.Entity;

type
  TDeliveryZoneData = record
    Description: string;
    FeeCents: Int64;
    EstimatedMinutes: Integer;
  end;

  // Prazo não informado = 0 (sem estimativa).
  TDeliveryZone = class(TRecordEntity<TDeliveryZoneData>)
  strict protected
    procedure Validate(const AData: TDeliveryZoneData); override;
  end;

implementation

uses
  RhemAliceFood.Domain.Core.Validation;

procedure TDeliveryZone.Validate(const AData: TDeliveryZoneData);
begin
  CheckText(AData.Description, 'description', True, 80);
  CheckRange(AData.FeeCents, 'fee_cents', 0, 999999);
  CheckRange(AData.EstimatedMinutes, 'estimated_minutes', 0, 1440);
end;

end.
