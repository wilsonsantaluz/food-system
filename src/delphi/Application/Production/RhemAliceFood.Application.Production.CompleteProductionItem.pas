unit RhemAliceFood.Application.Production.CompleteProductionItem;

// Caso de uso: CompleteProductionItem.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, System.DateUtils,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Production.Rules,
  RhemAliceFood.Application.Production.Ports, RhemAliceFood.Application.Production.UseCase;

type
  TCompleteProductionItem = class(TProductionUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string): TProductionItem;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors;

function TCompleteProductionItem.Execute(const AToken, AEstablishmentId, AId: string;
  const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TProductionItem;
var
  Context: TAccessContext;
  Item: TProductionItem;
  Old, At: string;
begin
  Context := Start(AToken, AEstablishmentId, 'production.complete', ARequestId, AOrigin);
  try
    Item := LoadLocked(Context, AId);
    if Item.Status = TProductionRules.StatusText(psReady) then
      Exit(Reload(Context, Item.Id));
    CheckVersion(Item, AExpectedVersion);
    if not TProductionRules.CanComplete(TProductionRules.ParseStatus(Item.Status)) then
      raise EProductionConflict.Create('invalid_transition');
    At := UtcNowText;
    Old := Item.Status;
    Item.Status := TProductionRules.StatusText(psReady);
    Item.ReadyAt := At;
    Touch(Item, AExpectedVersion, 'ready', Old, Item.Status, At, Context, Item.Quantity);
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
