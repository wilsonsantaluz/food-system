unit RhemAliceFood.Application.Printing.PrintOrderTicket;

// Impressão manual do pedido: production, bill ou receipt.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Domain.Rules.Printing, RhemAliceFood.Application.Printing.Ports,
  RhemAliceFood.Application.Printing.UseCase;

type
  TPrintOrderTicket = class(TPrintUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AOrderId, AKind, ARequestId, AOrigin: string): TArray<TPrintJob>;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, System.Generics.Collections,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Rules.Orders, RhemAliceFood.Domain.Core.Formats;

function TPrintOrderTicket.Execute(const AToken, AEstablishmentId, AOrderId, AKind, ARequestId,
  AOrigin: string): TArray<TPrintJob>;
var
  Context: TAccessContext;
  Order: TOrder;
  Kind: TTicketKind;
  Job: TPrintJob;
  Ticket: TTicket;
  Payment: TOrderPayment;
  Line: TTicketPayment;
  Sent: TArray<string>;
  Item: TOrderItem;
  I: Integer;
begin
  Context := Start(AToken, AEstablishmentId, 'print_jobs.write', ARequestId, AOrigin);
  try
    if not TPrintRules.ParseKind(AKind, Kind) then
      raise EDomainValidation.Create('invalid_field:kind');
    if not IsCanonicalId(LowerCase(AOrderId)) or
      not FOrders.Find(Context.Scope.EstablishmentId, LowerCase(AOrderId), True, Order) then
      raise ERecordNotFound.Create('not_found');
    if Kind = tkProduction then
    begin
      Sent := nil;
      for Item in Order.Items do
        if (Item.Kind = 'product') and (Item.Status = isSent) then Sent := Sent + [Item.Id];
      if Length(Sent) = 0 then
        raise EOrderConflict.Create('nothing_sent');
      // Reimpressão manual da produção: vai para os setores mesmo sem impressão automática.
      Result := EnqueueProduction(FRepository, Order, Sent, 'manual', True, False, Context.Identity.UserId);
    end
    else
    begin
      if Order.Status = osCancelled then
        raise EOrderConflict.Create('order_cancelled');
      if (Kind = tkReceipt) and (Length(Order.Payments) = 0) then
        raise EOrderConflict.Create('nothing_paid');
      Job := NewJob(Order, TPrintRules.KindText(Kind), 'manual', Context.Identity.UserId, False);
      Ticket := TicketFor(FRepository, Order, Kind, False, Job.Columns);
      Ticket.CompanyName := FRepository.CompanyName(Order.CompanyId);
      Ticket.Lines := TicketLines(Order, nil, True);
      Ticket.SubtotalCents := Order.SubtotalCents;
      Ticket.ServiceFeeCents := Order.ServiceFeeCents;
      Ticket.DeliveryFeeCents := Order.DeliveryFeeCents;
      Ticket.DiscountCents := Order.DiscountCents;
      Ticket.TotalCents := Order.TotalCents;
      Ticket.PaidCents := Order.PaidCents;
      Ticket.ChangeCents := Order.ChangeCents;
      for Payment in Order.Payments do
      begin
        Line.Description := Payment.MethodDescription;
        Line.AmountCents := Payment.AmountCents;
        Ticket.Payments := Ticket.Payments + [Line];
      end;
      Job.Content := TPrintRules.Build(Ticket);
      FRepository.InsertJob(Job);
      Result := [Job];
    end;
    FRecords.Audit('print_jobs.' + TPrintRules.KindText(Kind), Order.Id, Context);
    for I := 0 to High(Result) do
      Result[I] := LoadJob(Context, Result[I].Id);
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
