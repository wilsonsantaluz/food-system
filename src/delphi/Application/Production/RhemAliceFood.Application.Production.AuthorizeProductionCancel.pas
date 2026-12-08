unit RhemAliceFood.Application.Production.AuthorizeProductionCancel;

// Caso de uso: AuthorizeProductionCancel.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, System.DateUtils,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Rules.Production,
  RhemAliceFood.Application.Production.Ports, RhemAliceFood.Application.Production.UseCase;

type
  TAuthorizeProductionCancel = class(TProductionUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string): TProductionItem;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors;

function TAuthorizeProductionCancel.Execute(const AToken, AEstablishmentId, AId: string;
  const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TProductionItem;
var
  Context: TAccessContext;
  Item: TProductionItem;
  Old, At: string;
  Waste: Integer;
begin
  Context := Start(AToken, AEstablishmentId, 'production.cancel.authorize', ARequestId, AOrigin);
  try
    Item := LoadLocked(Context, AId);
    if (Item.Status = TProductionRules.StatusText(psCancelled)) and
      (Item.CancelRequestStatus = 'authorized') then
      Exit(Reload(Context, Item.Id));
    CheckVersion(Item, AExpectedVersion);
    if Item.CancelRequestStatus <> 'pending' then
      raise EProductionConflict.Create('cancel_not_requested');
    if FRepository.OrderPaid(Item.EstablishmentId, Item.OrderId) then
      raise EProductionConflict.Create('order_paid');
    if not TProductionRules.CanAuthorizeCancel(TProductionRules.ParseStatus(Item.Status)) then
      raise EProductionConflict.Create('invalid_transition');
    At := UtcNowText;
    Old := Item.Status;
    if (Old = TProductionRules.StatusText(psPreparing)) or (Old = TProductionRules.StatusText(psReady)) then
      Waste := Item.Quantity
    else
      Waste := 0;
    Item.Status := TProductionRules.StatusText(psCancelled);
    Item.CancelRequestStatus := 'authorized';
    Item.CancelAuthorizedBy := Context.Identity.UserId;
    Item.CancelAuthorizedAt := At;
    Item.CancelledAt := At;
    // O item comercial não é alterado aqui; a comanda fica com pendência até a regularização.
    Item.CommercialResolution := 'pending';
    Touch(Item, AExpectedVersion, 'cancel_authorized', Old, Item.Status, At, Context, Item.Quantity, Item.CancelReason, Waste);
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
