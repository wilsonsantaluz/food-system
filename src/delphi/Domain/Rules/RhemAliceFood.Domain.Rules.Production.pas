unit RhemAliceFood.Domain.Rules.Production;

// Regras puras da produção (Fase D). O estado comercial do item continua em order_items
// (pending/sent/cancelled); aqui vive o estado da cozinha, independente do pagamento/fiscal.

interface

uses
  System.SysUtils;

type
  EProductionRule = class(Exception);

  TProductionStatus = (psWaiting, psPreparing, psReady, psDelivered, psCancelled);
  TDeliveryStatus = (dsPending, dsPartial, dsDelivered);

  TProductionRules = class
  public
    class function StatusText(const AStatus: TProductionStatus): string; static;
    class function ParseStatus(const AText: string): TProductionStatus; static;
    class function DeliveryText(const AStatus: TDeliveryStatus): string; static;
    // Transições do item de produção. A entrega é feita a partir de ready.
    class function CanStart(const AStatus: TProductionStatus): Boolean; static;
    class function CanComplete(const AStatus: TProductionStatus): Boolean; static;
    class function CanDeliver(const AStatus: TProductionStatus): Boolean; static;
    class function CanRequestCancel(const AStatus: TProductionStatus): Boolean; static;
    class function CanAuthorizeCancel(const AStatus: TProductionStatus): Boolean; static;
    // Entrega é uma quantidade; parcial mantém o item em ready.
    class function DeliveryStatus(const AQuantity, ADeliveredQuantity: Integer): TDeliveryStatus; static;
    class function NextDeliveryStatus(const AQuantity, ADeliveredQuantity: Integer): TProductionStatus; static;
    class procedure ValidateLimits(const AAttention, ACritical: Integer); static;
  end;

const
  StatusNames: array[TProductionStatus] of string =
    ('waiting', 'preparing', 'ready', 'delivered', 'cancelled');
  DeliveryNames: array[TDeliveryStatus] of string = ('pending', 'partial', 'delivered');

implementation

class function TProductionRules.StatusText(const AStatus: TProductionStatus): string;
begin
  Result := StatusNames[AStatus];
end;

class function TProductionRules.ParseStatus(const AText: string): TProductionStatus;
begin
  for Result := Low(TProductionStatus) to High(TProductionStatus) do
    if StatusNames[Result] = AText then
      Exit;
  raise EProductionRule.Create('invalid_production_status');
end;

class function TProductionRules.DeliveryText(const AStatus: TDeliveryStatus): string;
begin
  Result := DeliveryNames[AStatus];
end;

class function TProductionRules.CanStart(const AStatus: TProductionStatus): Boolean;
begin
  Result := AStatus = psWaiting;
end;

class function TProductionRules.CanComplete(const AStatus: TProductionStatus): Boolean;
begin
  Result := AStatus = psPreparing;
end;

class function TProductionRules.CanDeliver(const AStatus: TProductionStatus): Boolean;
begin
  Result := AStatus = psReady;
end;

class function TProductionRules.CanRequestCancel(const AStatus: TProductionStatus): Boolean;
begin
  Result := AStatus in [psWaiting, psPreparing, psReady];
end;

class function TProductionRules.CanAuthorizeCancel(const AStatus: TProductionStatus): Boolean;
begin
  Result := AStatus in [psWaiting, psPreparing, psReady];
end;

class function TProductionRules.DeliveryStatus(const AQuantity, ADeliveredQuantity: Integer): TDeliveryStatus;
begin
  if ADeliveredQuantity <= 0 then
    Result := dsPending
  else if ADeliveredQuantity < AQuantity then
    Result := dsPartial
  else
    Result := dsDelivered;
end;

class function TProductionRules.NextDeliveryStatus(const AQuantity, ADeliveredQuantity: Integer): TProductionStatus;
begin
  if ADeliveredQuantity >= AQuantity then
    Result := psDelivered
  else
    Result := psReady;
end;

class procedure TProductionRules.ValidateLimits(const AAttention, ACritical: Integer);
begin
  if (AAttention < 1) or (AAttention > 1440) or (ACritical < 1) or (ACritical > 1440) then
    raise EProductionRule.Create('invalid_production_limits');
  if ACritical <= AAttention then
    raise EProductionRule.Create('invalid_production_limits');
end;

end.
