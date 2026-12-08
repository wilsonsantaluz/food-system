unit RhemAliceFood.Application.Production.DenyProductionCancel;

// Caso de uso: DenyProductionCancel.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, System.DateUtils,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Production.Rules,
  RhemAliceFood.Application.Production.Ports, RhemAliceFood.Application.Production.UseCase;

type
  TDenyProductionCancel = class(TProductionUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId, AReason: string;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TProductionItem;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors;

function TDenyProductionCancel.Execute(const AToken, AEstablishmentId, AId, AReason: string;
  const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TProductionItem;
var
  Context: TAccessContext;
  Item: TProductionItem;
  Old, At: string;
begin
  Context := Start(AToken, AEstablishmentId, 'production.cancel.authorize', ARequestId, AOrigin);
  try
    Item := LoadLocked(Context, AId);
    CheckVersion(Item, AExpectedVersion);
    if Item.CancelRequestStatus <> 'pending' then
      raise EProductionConflict.Create('cancel_not_requested');
    At := UtcNowText;
    Old := Item.Status;
    Item.CancelRequestStatus := 'denied';
    Item.CancelDeniedBy := Context.Identity.UserId;
    Item.CancelDeniedAt := At;
    Item.CancelDeniedReason := Trim(AReason);
    Touch(Item, AExpectedVersion, 'cancel_denied', Old, Item.Status, At, Context, Item.Quantity, Trim(AReason));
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
