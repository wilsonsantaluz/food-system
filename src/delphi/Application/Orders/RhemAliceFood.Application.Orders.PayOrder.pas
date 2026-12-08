unit RhemAliceFood.Application.Orders.PayOrder;

// Caso de uso: PayOrder.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.SelfService.TerminalRules, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.Customers.Account, RhemAliceFood.Domain.Orders.DeliveryRules,
  RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Orders.UseCase;

type
  TPayOrder = class(TOrderUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const ARequest: TPaymentRequest;
      const ARequestId, AOrigin: string): TOrder;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, RhemAliceFood.Domain.Core.Formats;

function TPayOrder.Execute(const AToken, AEstablishmentId, AId: string; const ARequest: TPaymentRequest;
  const ARequestId, AOrigin: string): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
  Payment: TOrderPayment;
  Existing: TOrderPayment;
  Method: TPaymentMethodInfo;
  ChangeMethod: string;
  Customer: TCustomerAccountInfo;
  Entry: TLedgerEntry;
  ItemsCents: Int64;
begin
  Context := Start(AToken, AEstablishmentId, 'payments.write', ARequestId, AOrigin);
  try
    Order := LockOrder(Context, AId);
    if (Length(ARequest.IdempotencyKey) < 8) or (Length(ARequest.IdempotencyKey) > 64) then
      raise EDomainValidation.Create('invalid_field:idempotency_key');
    // PG-06: reenvio do mesmo pagamento (falha de rede) devolve o estado atual, sem duplicar.
    for Existing in Order.Payments do
      if Existing.IdempotencyKey = ARequest.IdempotencyKey then
      begin
        FWork.Commit;
        Exit(Order);
      end;
    if Order.Status <> osClosing then
      raise EOrderConflict.Create('order_not_closing');
    // CX-01: só recebe quem está com o caixa aberto; o caixa fica travado até o commit, para
    // que um fechamento simultâneo não perca este recebimento.
    Payment := Default(TOrderPayment);
    Payment.CashSessionId := FRepository.LockOpenCashSession(Order.EstablishmentId, Context.Identity.UserId);
    if Payment.CashSessionId = '' then
      raise EOrderConflict.Create('cash_not_open');
    if Length(ARequest.Reference) > 60 then
      raise EDomainValidation.Create('invalid_field:reference');
    if Length(ARequest.Note) > 140 then
      raise EDomainValidation.Create('invalid_field:note');
    // Fase 2: forma cadastrada da empresa, ativa; a referência (NSU, nº do cheque) pode ser exigida.
    if not IsCanonicalId(LowerCase(ARequest.PaymentMethodId)) or
      not FRepository.FindPaymentMethod(Order.CompanyId, LowerCase(ARequest.PaymentMethodId), Method) then
      raise EDomainValidation.Create('invalid_reference:payment_method_id');
    if not Method.Active then
      raise EDomainValidation.Create('payment_method_inactive');
    if Method.RequiresReference and (Trim(ARequest.Reference) = '') then
      raise EDomainValidation.Create('required_field:reference');
    // Fase 3: fiado exige cliente ativo da empresa e lança o débito na conta-corrente,
    // respeitando o limite (o cliente fica travado até o commit). Outras formas não têm cliente.
    Customer := Default(TCustomerAccountInfo);
    if Method.OnAccount then
    begin
      if ARequest.CustomerId = '' then
        raise EDomainValidation.Create('customer_required');
      if not IsCanonicalId(LowerCase(ARequest.CustomerId)) or
        not FRepository.LockCustomer(Order.CompanyId, LowerCase(ARequest.CustomerId), Customer) then
        raise EDomainValidation.Create('invalid_reference:customer_id');
      if not Customer.Active then
        raise EDomainValidation.Create('customer_inactive');
    end
    else if ARequest.CustomerId <> '' then
      raise EDomainValidation.Create('invalid_field:customer_id');
    Payment.Id := LowerCase(TGUID.NewGuid.ToString.Substring(1, 36));
    // Fase 7: pagamento por item. O valor continua sendo o informado (pode ter gorjeta ou ser parcial);
    // os itens ficam registrados e não podem ser quitados duas vezes.
    if Length(ARequest.Items) > 0 then
      Payment.Items := PriceItems(Order, ARequest.Items, ItemsCents);
    Payment.PaymentMethodId := Method.Id;
    Payment.MethodCode := Method.Code;
    Payment.MethodDescription := Method.Description;
    Payment.FiscalCode := Method.FiscalCode;
    Payment.AmountCents := ARequest.AmountCents;
    try
      Payment.ChangeCents := TOrderRules.Change(Order.BalanceCents, ARequest.AmountCents, Method.AllowsChange);
    except
      on E: EOrderRule do
        raise EDomainValidation.Create(E.Message);
    end;
    Payment.Reference := Trim(ARequest.Reference);
    Payment.Note := Trim(ARequest.Note);
    Payment.IdempotencyKey := ARequest.IdempotencyKey;
    Payment.CreatedBy := Context.Identity.UserId;
    Payment.CustomerId := Customer.Id;
    ChangeMethod := '';
    if Payment.ChangeCents > 0 then
    begin
      ChangeMethod := FRepository.CashMethodId(Order.CompanyId);
      if ChangeMethod = '' then
        raise EOrderConflict.Create('cash_method_missing');
    end;
    if Method.OnAccount then
    begin
      Entry := Default(TLedgerEntry);
      try
        Entry.BalanceCents := TCustomerRules.Debit(Customer.BalanceCents, Customer.CreditLimitCents,
          Payment.AmountCents);
      except
        on E: ECustomerRule do
          raise EDomainValidation.Create(E.Message);
      end;
    end;
    FRepository.InsertPayment(Order.Id, Payment, ChangeMethod);
    if Method.OnAccount then
    begin
      Entry.Id := LowerCase(TGUID.NewGuid.ToString.Substring(1, 36));
      Entry.CompanyId := Order.CompanyId;
      Entry.CustomerId := Customer.Id;
      Entry.EstablishmentId := Order.EstablishmentId;
      Entry.Kind := lkDebit;
      Entry.AmountCents := Payment.AmountCents;
      Entry.OrderId := Order.Id;
      Entry.PaymentId := Payment.Id;
      Entry.CashSessionId := Payment.CashSessionId;
      Entry.Note := Payment.Note;
      Entry.CreatedBy := Payment.CreatedBy;
      FRepository.InsertLedgerEntry(Entry);
    end;
    Order.PaidCents := Order.PaidCents + Payment.AmountCents;
    Order.ChangeCents := Order.ChangeCents + Payment.ChangeCents;
    if Order.BalanceCents <= 0 then
    begin
      Order.Status := osPaid;
      Order.PaidAt := UtcNowText;
      // Fase 4: "finalizar ao pagar" leva a retirada ou entrega à etapa final.
      if Order.FinishOnPayment and TDeliveryRules.HasStages(Order.Channel) and
        (Order.Stage <> TDeliveryRules.StageText(TDeliveryRules.FinalStage(Order.Channel))) then
        AddStage(Order, TDeliveryRules.FinalStage(Order.Channel), Context.Identity.UserId);
      // ST04: baixa de estoque uma única vez, na transição para pago e na mesma transação.
      // O cancelamento financeiro posterior NÃO devolve o produto consumido (invariante do
      // domínio: o insumo já saiu; devolução exige comando explícito de estoque).
      ConsumeStock(Context, Order);
    end;
    Result := Finish(Context, Order, 'payments.register');
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

end.
