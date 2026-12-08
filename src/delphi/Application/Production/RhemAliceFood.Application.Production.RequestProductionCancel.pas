unit RhemAliceFood.Application.Production.RequestProductionCancel;

// Caso de uso: RequestProductionCancel.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, System.DateUtils,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Production.Rules,
  RhemAliceFood.Application.Production.Ports, RhemAliceFood.Application.Production.UseCase;

type
  TRequestProductionCancel = class(TProductionUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId, AReason: string;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TProductionItem;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors;

function TRequestProductionCancel.Execute(const AToken, AEstablishmentId, AId, AReason: string;
  const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TProductionItem;
var
  Context: TAccessContext;
  Item: TProductionItem;
  Old, At: string;
begin
  Context := Start(AToken, AEstablishmentId, 'production.cancel.request', ARequestId, AOrigin);
  try
    Item := LoadLocked(Context, AId);
    if Item.CancelRequestStatus = 'pending' then
      Exit(Reload(Context, Item.Id));
    CheckVersion(Item, AExpectedVersion);
    if Length(Trim(AReason)) < 3 then
      raise EDomainValidation.Create('required_field:reason');
    if not TProductionRules.CanRequestCancel(TProductionRules.ParseStatus(Item.Status)) then
      raise EProductionConflict.Create('invalid_transition');
    if FRepository.OrderPaid(Item.EstablishmentId, Item.OrderId) then
      raise EProductionConflict.Create('order_paid');
    At := UtcNowText;
    Old := Item.Status;
    Item.CancelRequestStatus := 'pending';
    Item.CancelRequestedBy := Context.Identity.UserId;
    Item.CancelRequestedAt := At;
    Item.CancelReason := Trim(AReason);
    Touch(Item, AExpectedVersion, 'cancel_requested', Old, Item.Status, At, Context, Item.Quantity, Item.CancelReason);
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
