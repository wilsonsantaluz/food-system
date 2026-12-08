unit RhemAliceFood.Application.Production.StartProductionItem;

// Caso de uso: StartProductionItem.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, System.DateUtils,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Production.Rules,
  RhemAliceFood.Application.Production.Ports, RhemAliceFood.Application.Production.UseCase;

type
  TStartProductionItem = class(TProductionUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string): TProductionItem;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors;

function TStartProductionItem.Execute(const AToken, AEstablishmentId, AId: string;
  const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TProductionItem;
var
  Context: TAccessContext;
  Item: TProductionItem;
  Old, At: string;
begin
  Context := Start(AToken, AEstablishmentId, 'production.start', ARequestId, AOrigin);
  try
    Item := LoadLocked(Context, AId);
    // Repetição idempotente: já está em preparação.
    if Item.Status = TProductionRules.StatusText(psPreparing) then
      Exit(Reload(Context, Item.Id));
    CheckVersion(Item, AExpectedVersion);
    if Item.SectorMissing then
      raise EProductionConflict.Create('sector_missing');
    if not TProductionRules.CanStart(TProductionRules.ParseStatus(Item.Status)) then
      raise EProductionConflict.Create('invalid_transition');
    Old := Item.Status;
    At := UtcNowText;
    Item.Status := TProductionRules.StatusText(psPreparing);
    Item.StartedAt := At;
    Touch(Item, AExpectedVersion, 'started', Old, Item.Status, At, Context, Item.Quantity);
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
