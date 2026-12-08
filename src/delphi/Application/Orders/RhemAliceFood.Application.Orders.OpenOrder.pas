unit RhemAliceFood.Application.Orders.OpenOrder;

// Caso de uso: OpenOrder.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.SelfService.TerminalRules, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.Customers.Account, RhemAliceFood.Domain.Orders.DeliveryRules,
  RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Orders.UseCase;

type
  TOpenOrder = class(TOrderUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AChannel, ATableId: string; const APeople: Integer;
      const ADetails: TOrderDetails; const ARequestId, AOrigin: string): TOrder;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, RhemAliceFood.Domain.Core.Formats;

function TOpenOrder.Execute(const AToken, AEstablishmentId, AChannel, ATableId: string; const APeople: Integer;
  const ADetails: TOrderDetails; const ARequestId, AOrigin: string): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
begin
  Context := Start(AToken, AEstablishmentId, 'orders.write', ARequestId, AOrigin);
  try
    if not TDeliveryRules.ValidChannel(AChannel) then
      raise EDomainValidation.Create('invalid_field:channel');
    if (APeople < 0) or (APeople > 999) then
      raise EDomainValidation.Create('invalid_field:people');
    Order := Default(TOrder);
    Order.Id := LowerCase(TGUID.NewGuid.ToString.Substring(1, 36));
    Order.CompanyId := Context.Scope.CompanyId;
    Order.EstablishmentId := Context.Scope.EstablishmentId;
    Order.Channel := AChannel;
    if AChannel = 'salon' then
    begin
      // CM-02: mesa ativa da filial; CM-01: a unicidade da mesa ocupada é garantida pelo índice.
      if (ATableId = '') or not IsCanonicalId(LowerCase(ATableId)) then
        raise EDomainValidation.Create('required_field:table_id');
      if not FRepository.TableIsUsable(Order.EstablishmentId, LowerCase(ATableId)) then
        raise EDomainValidation.Create('invalid_reference:table_id');
      Order.TableId := LowerCase(ATableId);
      Order.ServiceFeeBps := FRepository.ServiceFeeBps(Order.EstablishmentId);
    end
    else if ATableId <> '' then
      raise EDomainValidation.Create('invalid_field:table_id');
    Order.People := APeople;
    Order.Status := osOpen;
    // Fase 4: dados de retirada e entrega; a taxa de entrega já entra no total.
    Order.EstimatedMinutes := -1;
    ApplyDetails(Order, ADetails);
    Recalculate(Order);
    if TDeliveryRules.HasStages(Order.Channel) then
      Order.Stage := TDeliveryRules.StageText(stStarted);
    Order.BusinessDate := LocalBusinessDate;
    Order.Number := FRepository.NextNumber(Order.EstablishmentId, Order.BusinessDate);
    // Fase 7: balcão e retirada ganham a senha do dia, se o atendente não informou outra.
    if ((Order.Channel = 'counter') or (Order.Channel = 'pickup')) and not ADetails.Has('call_number') then
      Order.CallNumber := IntToStr(FRepository.NextCallNumber(Order.EstablishmentId, Order.BusinessDate));
    Order.OpenedBy := Context.Identity.UserId;
    Order.OpenedAt := UtcNowText;
    Order.Version := 1;
    FRepository.Insert(Order);
    if Order.Stage <> '' then
      AddStage(Order, stStarted, Order.OpenedBy);
    FRecords.Audit('orders.open', Order.Id, Context);
    if not FRepository.Find(Order.EstablishmentId, Order.Id, True, Result) then
      raise ERecordNotFound.Create('not_found');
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
