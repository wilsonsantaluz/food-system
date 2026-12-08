unit RhemAliceFood.Application.Production.DeliverProductionItem;

// Caso de uso: DeliverProductionItem.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, System.DateUtils,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Rules.Production,
  RhemAliceFood.Application.Production.Ports, RhemAliceFood.Application.Production.UseCase;

type
  TDeliverProductionItem = class(TProductionUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const AQuantity,
      AExpectedVersion: Integer; const ARequestId, AOrigin: string): TProductionItem;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors;

function TDeliverProductionItem.Execute(const AToken, AEstablishmentId, AId: string; const AQuantity,
  AExpectedVersion: Integer; const ARequestId, AOrigin: string): TProductionItem;
var
  Context: TAccessContext;
  Item: TProductionItem;
  Remaining: Integer;
  Old, At: string;
begin
  Context := Start(AToken, AEstablishmentId, 'production.delivery.confirm', ARequestId, AOrigin);
  try
    Item := LoadLocked(Context, AId);
    CheckVersion(Item, AExpectedVersion);
    if not TProductionRules.CanDeliver(TProductionRules.ParseStatus(Item.Status)) then
      raise EProductionConflict.Create('invalid_transition');
    Remaining := Item.Quantity - Item.DeliveredQuantity;
    if AQuantity <= 0 then
      raise EDomainValidation.Create('invalid_field:quantity');
    if AQuantity > Remaining then
      raise EDomainValidation.Create('quantity_exceeds_remaining');
    At := UtcNowText;
    Old := Item.Status;
    Item.DeliveredQuantity := Item.DeliveredQuantity + AQuantity;
    if Item.DeliveredQuantity >= Item.Quantity then
    begin
      Item.Status := TProductionRules.StatusText(psDelivered);
      Item.DeliveredAt := At;
    end;
    Touch(Item, AExpectedVersion, 'delivered', Old, Item.Status, At, Context, AQuantity);
    Result := Reload(Context, Item.Id);
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

end.
