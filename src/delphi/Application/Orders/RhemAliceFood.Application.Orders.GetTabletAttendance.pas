unit RhemAliceFood.Application.Orders.GetTabletAttendance;

// Fase 9.4 (credencial do tablet). Atendimento atual da mesa do terminal.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.SelfService.TerminalRules, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.Customers.Account, RhemAliceFood.Domain.Orders.DeliveryRules,
  RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Orders.UseCase;

type
  TGetTabletAttendance = class(TOrderUseCase)
  public
    function Execute(const ASecret, ARequestId, AOrigin: string): TTabletAttendance;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, RhemAliceFood.Domain.Core.Formats;

function TGetTabletAttendance.Execute(const ASecret, ARequestId, AOrigin: string): TTabletAttendance;
var
  Actor: TTabletActor;
  Order: TOrder;
  Id: string;
begin
  Actor := StartTablet(ASecret);
  try
    Result := Default(TTabletAttendance);
    // Fase 9.7: sem sessão de mesa (e sem mesa fixa legada) não há atendimento a consultar.
    if Actor.TableId = '' then
    begin
      FWork.Commit;
      Exit;
    end;
    // A comanda é aberta pelo funcionário (CM-01/CM-02) ou pelo garçom ao iniciar a sessão.
    Id := FRepository.CurrentTableOrder(Actor.EstablishmentId, Actor.TableId);
    if (Id <> '') and FRepository.Find(Actor.EstablishmentId, Id, True, Order) then
    begin
      Result.Present := True;
      Result.Order := Order;
      Result.Id := Order.Id;
      Result.Status := TOrderRules.StatusText(Order.Status);
      Result.OpenedAt := Order.OpenedAt;
      Result.Number := Order.Number;
      Result.Production := FRepository.ProductionProgress(Actor.EstablishmentId, Order.Id);
    end;
    Result.SelfOpen := FRepository.TabletSelfOpen(Actor.EstablishmentId);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

end.
