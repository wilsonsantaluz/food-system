unit RhemAliceFood.Application.Services.Orders;

// Caso de uso: comandas de salão e balcão (proposta D9). Mesmo padrão dos cadastros:
// transação curta → autenticação → escopo → autorização auditada → regra → repositório →
// auditoria → commit. A comanda é travada (SELECT ... WITH LOCK) em toda alteração, para que
// garçons simultâneos somem lançamentos sem conflito (OP-01). Mudanças de estado exigem
// If-Match (412 se a comanda mudou). A emissão fiscal acontece depois, fora desta transação.

interface

uses
  System.SysUtils, RhemAliceFood.Application.Interfaces.UnitOfWork,
  RhemAliceFood.Application.Services.Security, RhemAliceFood.Application.Services.Records,
  RhemAliceFood.Domain.Rules.Orders, RhemAliceFood.Domain.Rules.Customers;

type
  TOrderItem = record
    Id, ProductId, Code, Description, UnitCode, Note, CreatedBy, SentAt, CancelledAt, CancelReason, CreatedAt: string;
    LineNumber, Quantity: Integer;
    UnitPriceCents, TotalCents: Int64;
    Status: TItemStatus;
    ServiceFeeExempt: Boolean;
  end;

  TOrderPayment = record
    Id, Reference, Note, IdempotencyKey, CreatedBy, CreatedAt, Status, CashSessionId: string;
    // Cliente do fiado (Fase 3): só nos pagamentos em forma on_account.
    CustomerId: string;
    // Forma cadastrada (Fase 2); FiscalCode é o tPag gravado no momento do pagamento.
    PaymentMethodId, MethodCode, MethodDescription, FiscalCode: string;
    AmountCents, ChangeCents: Int64;
  end;

  // Forma de pagamento cadastrada (recurso payment-methods), como o pagamento a enxerga.
  TPaymentMethodInfo = record
    Id, Code, Description, FiscalCode: string;
    Active, RequiresReference, AllowsChange, OnAccount: Boolean;
  end;

  TOrderFiscal = record
    Present: Boolean;
    DocumentId, Status, AccessKey: string;
    Series, Number: Integer;
  end;

  TOrder = record
    Id, CompanyId, EstablishmentId, BusinessDate, Channel, TableId, TableIdentification: string;
    CustomerDocument, OpenedBy, ClosedBy, OpenedAt, ClosedAt, PaidAt, DiscountReason, CancelReason: string;
    Number, People, ServiceFeeBps, Version: Integer;
    Status: TOrderStatus;
    SubtotalCents, ServiceFeeCents, DiscountCents, TotalCents, PaidCents, ChangeCents: Int64;
    Items: TArray<TOrderItem>;
    Payments: TArray<TOrderPayment>;
    Fiscal: TOrderFiscal;
    function BalanceCents: Int64;
  end;

  TCloseRequest = record
    ServiceFee: Boolean;     // FC-02: o cliente pode recusar a taxa
    DiscountCents: Int64;
    DiscountReason, CustomerDocument: string;
  end;

  TPaymentRequest = record
    PaymentMethodId: string;
    AmountCents: Int64;
    Reference, Note, IdempotencyKey: string;
    CustomerId: string;   // obrigatório no fiado; proibido nas outras formas
  end;

  // Conflitos de estado da comanda (mesa ocupada, comanda fechada...): 409.
  EOrderConflict = class(Exception);

  IOrderRepository = interface
    ['{8C3A1F52-6B0E-4D27-9A41-2E7D5C9B0F13}']
    function NextNumber(const AEstablishmentId, ABusinessDate: string): Integer;
    function TableIsUsable(const AEstablishmentId, ATableId: string): Boolean;
    function ServiceFeeBps(const AEstablishmentId: string): Integer;
    function ServiceFeeExempt(const ACompanyId, AProductId: string): Boolean;
    procedure Insert(const AOrder: TOrder);
    // Trava a linha da comanda até o fim da transação; False se não existir no escopo.
    function Lock(const AEstablishmentId, AId: string): Boolean;
    function Find(const AEstablishmentId, AId: string; const ADetails: Boolean; out AOrder: TOrder): Boolean;
    function List(const AEstablishmentId, AStatus: string): TArray<TOrder>;
    procedure Update(const AOrder: TOrder);
    procedure InsertItem(const AOrderId, ACompanyId: string; const AItem: TOrderItem);
    procedure CancelItem(const AOrderId, AItemId, AUserId, AReason, AAt: string);
    function MarkSent(const AOrderId, AAt: string): Integer;
    // CX-01: trava e devolve o caixa aberto do operador na filial ('' se não houver).
    function LockOpenCashSession(const AEstablishmentId, AUserId: string): string;
    // Forma de pagamento da empresa (ativa ou não); False se não existir.
    function FindPaymentMethod(const ACompanyId, AId: string; out AMethod: TPaymentMethodInfo): Boolean;
    // Forma 01 (dinheiro) da empresa: a gaveta do caixa, de onde sai o troco ('' se não houver).
    function CashMethodId(const ACompanyId: string): string;
    // Grava o pagamento e os movimentos do caixa: recebimento na forma do pagamento e, se houver,
    // troco saindo da gaveta (AChangeMethodId).
    // Fiado não gera movimento de caixa (não entra dinheiro): só o pagamento com o cliente.
    procedure InsertPayment(const AOrderId: string; const APayment: TOrderPayment; const AChangeMethodId: string);
    // Fase 3: cliente da empresa com o saldo atual, linha travada até o fim da transação.
    function LockCustomer(const ACompanyId, AId: string; out ACustomer: TCustomerAccountInfo): Boolean;
    procedure InsertLedgerEntry(const AEntry: TLedgerEntry);
  end;

  TOrderService = class
  private
    FWork: IUnitOfWork;
    FRepository: IOrderRepository;
    FRecords: IRecordRepository;
    FAuthorizer: IAuthorizer;
    FSecurity: TSecurityService;
    function Start(const AToken, AEstablishmentId, APermission, ARequestId, AOrigin: string): TAccessContext;
    procedure Fail(const E: Exception);
    function LockOrder(const AContext: TAccessContext; const AId: string): TOrder;
    function Load(const AContext: TAccessContext; const AId: string): TOrder;
    procedure CheckVersion(const AOrder: TOrder; const AExpected: Integer);
    procedure Recalculate(var AOrder: TOrder);
    function Finish(const AContext: TAccessContext; var AOrder: TOrder; const AAction: string): TOrder;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IOrderRepository;
      const ARecords: IRecordRepository; const AAuthorizer: IAuthorizer; ASecurity: TSecurityService);
    destructor Destroy; override;
    function Open(const AToken, AEstablishmentId, AChannel, ATableId: string; const APeople: Integer;
      const ARequestId, AOrigin: string): TOrder;
    function List(const AToken, AEstablishmentId, AStatus, ARequestId, AOrigin: string): TArray<TOrder>;
    function Read(const AToken, AEstablishmentId, AId, ARequestId, AOrigin: string): TOrder;
    function AddItem(const AToken, AEstablishmentId, AId, AProductId: string; const AQuantity: Integer;
      const ANote, ARequestId, AOrigin: string): TOrder;
    function CancelItem(const AToken, AEstablishmentId, AId, AItemId, AReason, ARequestId, AOrigin: string): TOrder;
    function Send(const AToken, AEstablishmentId, AId, ARequestId, AOrigin: string): TOrder;
    function Transfer(const AToken, AEstablishmentId, AId, ATableId: string; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string): TOrder;
    function Close(const AToken, AEstablishmentId, AId: string; const ARequest: TCloseRequest;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TOrder;
    function Reopen(const AToken, AEstablishmentId, AId: string; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string): TOrder;
    function Pay(const AToken, AEstablishmentId, AId: string; const ARequest: TPaymentRequest;
      const ARequestId, AOrigin: string): TOrder;
    function Cancel(const AToken, AEstablishmentId, AId, AReason: string; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string): TOrder;
  end;

  IOrderServiceFactory = interface
    ['{0E6B9D24-3A7C-4F18-B5D2-91C4E8A7F360}']
    function CreateOrderService: TOrderService;
  end;

function UtcNowText: string;
function LocalBusinessDate: string;

implementation

uses
  System.DateUtils, RhemAliceFood.Domain.Exceptions, RhemAliceFood.Domain.Rules.Resources;

function UtcNowText: string;
begin
  Result := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"', TTimeZone.Local.ToUniversalTime(Now));
end;

function LocalBusinessDate: string;
begin
  // Dia de operação = data local do servidor (o "dia de operação" com abertura e fechamento
  // pelo gerente, CX-05, chega com o módulo de caixa).
  Result := FormatDateTime('yyyy"-"mm"-"dd', Now);
end;

function TOrder.BalanceCents: Int64;
begin
  Result := TotalCents - (PaidCents - ChangeCents);
end;

constructor TOrderService.Create(const AWork: IUnitOfWork; const ARepository: IOrderRepository;
  const ARecords: IRecordRepository; const AAuthorizer: IAuthorizer; ASecurity: TSecurityService);
begin
  inherited Create;
  FWork := AWork;
  FRepository := ARepository;
  FRecords := ARecords;
  FAuthorizer := AAuthorizer;
  FSecurity := ASecurity;
end;

destructor TOrderService.Destroy;
begin
  FSecurity.Free;
  inherited;
end;

procedure TOrderService.Fail(const E: Exception);
begin
  if not FWork.IsActive then
    Exit;
  if (E is EAccessForbidden) or (E is ESessionDenied) then
    FWork.Commit
  else
    FWork.Rollback;
end;

function TOrderService.Start(const AToken, AEstablishmentId, APermission, ARequestId,
  AOrigin: string): TAccessContext;
var
  Identity: TSessionIdentity;
  Scope: TRecordScope;
  CompanyId, Establishment: string;
begin
  Identity := FSecurity.Authenticate(AToken, AOrigin, ARequestId);
  FWork.BeginTransaction;
  try
    Establishment := LowerCase(AEstablishmentId);
    if not IsCanonicalId(Establishment) or not FRecords.ResolveEstablishment(Establishment, CompanyId) then
      raise ERecordNotFound.Create('not_found');
    Scope.EstablishmentId := Establishment;
    Scope.CompanyId := CompanyId;
    Result := FAuthorizer.Demand(Identity, APermission, Scope, False, ARequestId, AOrigin);
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TOrderService.Load(const AContext: TAccessContext; const AId: string): TOrder;
begin
  if not IsCanonicalId(LowerCase(AId)) or
    not FRepository.Find(AContext.Scope.EstablishmentId, LowerCase(AId), True, Result) then
    raise ERecordNotFound.Create('not_found');
end;

function TOrderService.LockOrder(const AContext: TAccessContext; const AId: string): TOrder;
begin
  if not IsCanonicalId(LowerCase(AId)) or not FRepository.Lock(AContext.Scope.EstablishmentId, LowerCase(AId)) then
    raise ERecordNotFound.Create('not_found');
  Result := Load(AContext, AId);
end;

procedure TOrderService.CheckVersion(const AOrder: TOrder; const AExpected: Integer);
begin
  if AOrder.Version <> AExpected then
    raise EVersionConflict.Create('version_conflict');
end;

procedure TOrderService.Recalculate(var AOrder: TOrder);
var
  Item: TOrderItem;
  Base: Int64;
begin
  AOrder.SubtotalCents := 0;
  Base := 0;
  for Item in AOrder.Items do
    if Item.Status <> isCancelled then
    begin
      AOrder.SubtotalCents := AOrder.SubtotalCents + Item.TotalCents;
      if not Item.ServiceFeeExempt then
        Base := Base + Item.TotalCents;
    end;
  AOrder.ServiceFeeCents := TOrderRules.ServiceFee(Base, AOrder.ServiceFeeBps);
  AOrder.TotalCents := TOrderRules.Total(AOrder.SubtotalCents, AOrder.ServiceFeeCents, AOrder.DiscountCents);
end;

function TOrderService.Finish(const AContext: TAccessContext; var AOrder: TOrder; const AAction: string): TOrder;
begin
  Inc(AOrder.Version);
  FRepository.Update(AOrder);
  FRecords.Audit(AAction, AOrder.Id, AContext);
  if not FRepository.Find(AContext.Scope.EstablishmentId, AOrder.Id, True, Result) then
    raise ERecordNotFound.Create('not_found');
  FWork.Commit;
end;

function TOrderService.Open(const AToken, AEstablishmentId, AChannel, ATableId: string; const APeople: Integer;
  const ARequestId, AOrigin: string): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
begin
  Context := Start(AToken, AEstablishmentId, 'orders.write', ARequestId, AOrigin);
  try
    if (AChannel <> 'salon') and (AChannel <> 'counter') then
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
    Order.BusinessDate := LocalBusinessDate;
    Order.Number := FRepository.NextNumber(Order.EstablishmentId, Order.BusinessDate);
    Order.OpenedBy := Context.Identity.UserId;
    Order.OpenedAt := UtcNowText;
    Order.Version := 1;
    FRepository.Insert(Order);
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

function TOrderService.List(const AToken, AEstablishmentId, AStatus, ARequestId, AOrigin: string): TArray<TOrder>;
begin
  Start(AToken, AEstablishmentId, 'orders.read', ARequestId, AOrigin);
  try
    if AStatus <> '' then
      TOrderRules.ParseStatus(AStatus);
    Result := FRepository.List(LowerCase(AEstablishmentId), AStatus);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TOrderService.Read(const AToken, AEstablishmentId, AId, ARequestId, AOrigin: string): TOrder;
var
  Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'orders.read', ARequestId, AOrigin);
  try
    Result := Load(Context, AId);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TOrderService.AddItem(const AToken, AEstablishmentId, AId, AProductId: string; const AQuantity: Integer;
  const ANote, ARequestId, AOrigin: string): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
  Menu: TArray<TMenuViewItem>;
  Entry: TMenuViewItem;
  Item: TOrderItem;
  Found: Boolean;
  Product: string;
begin
  Context := Start(AToken, AEstablishmentId, 'orders.write', ARequestId, AOrigin);
  try
    Order := LockOrder(Context, AId);
    if Order.Status <> osOpen then
      raise EOrderConflict.Create('order_not_open');
    if (AQuantity < 1) or (AQuantity > 9999) then
      raise EDomainValidation.Create('invalid_field:quantity');
    if Length(ANote) > 140 then
      raise EDomainValidation.Create('invalid_field:note');
    Product := LowerCase(AProductId);
    if not IsCanonicalId(Product) then
      raise EDomainValidation.Create('invalid_reference:product_id');
    // IT-01/IT-03: produto do cardápio ativo do salão, disponível e com preço vigente agora.
    // O balcão usa o cardápio e os preços do salão.
    Menu := FRecords.MenuView(Context.Scope, 'salon', UtcNowText);
    Found := False;
    for Entry in Menu do
      if Entry.ProductId = Product then
      begin
        Found := True;
        if not Entry.HasPrice then
          raise EDomainValidation.Create('product_without_price');
        Item := Default(TOrderItem);
        Item.Id := LowerCase(TGUID.NewGuid.ToString.Substring(1, 36));
        Item.ProductId := Product;
        Item.Code := Entry.Code;
        Item.Description := Entry.Description;
        Item.UnitCode := Entry.UnitCode;
        Item.Quantity := AQuantity;
        Item.UnitPriceCents := Entry.AmountCents; // IT-02: preço congelado no lançamento
        Item.TotalCents := Entry.AmountCents * AQuantity;
        Item.Note := Trim(ANote);
        Item.Status := isPending;
        Item.ServiceFeeExempt := FRepository.ServiceFeeExempt(Order.CompanyId, Product);
        Item.CreatedBy := Context.Identity.UserId;
        Break;
      end;
    if not Found then
      raise EDomainValidation.Create('product_not_in_menu');
    FRepository.InsertItem(Order.Id, Order.CompanyId, Item);
    Order.Items := Order.Items + [Item];
    Recalculate(Order);
    Result := Finish(Context, Order, 'orders.item.add');
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TOrderService.CancelItem(const AToken, AEstablishmentId, AId, AItemId, AReason, ARequestId,
  AOrigin: string): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
  I, Index: Integer;
begin
  Context := Start(AToken, AEstablishmentId, 'orders.write', ARequestId, AOrigin);
  try
    Order := LockOrder(Context, AId);
    if Order.Status <> osOpen then
      raise EOrderConflict.Create('order_not_open');
    Index := -1;
    for I := 0 to High(Order.Items) do
      if Order.Items[I].Id = LowerCase(AItemId) then
        Index := I;
    if Index < 0 then
      raise ERecordNotFound.Create('not_found');
    if Order.Items[Index].Status = isCancelled then
      raise EOrderConflict.Create('item_already_cancelled');
    // IT-07: item já enviado à produção exige permissão própria e motivo.
    if Order.Items[Index].Status = isSent then
    begin
      if Length(Trim(AReason)) < 3 then
        raise EDomainValidation.Create('required_field:reason');
      FAuthorizer.Demand(Context.Identity, 'orders.cancel_item', Context.Scope, False, ARequestId, AOrigin);
    end;
    if Length(AReason) > 140 then
      raise EDomainValidation.Create('invalid_field:reason');
    FRepository.CancelItem(Order.Id, Order.Items[Index].Id, Context.Identity.UserId, Trim(AReason), UtcNowText);
    Order.Items[Index].Status := isCancelled;
    Recalculate(Order);
    Result := Finish(Context, Order, 'orders.item.cancel');
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TOrderService.Send(const AToken, AEstablishmentId, AId, ARequestId, AOrigin: string): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
begin
  Context := Start(AToken, AEstablishmentId, 'orders.write', ARequestId, AOrigin);
  try
    Order := LockOrder(Context, AId);
    if Order.Status <> osOpen then
      raise EOrderConflict.Create('order_not_open');
    if FRepository.MarkSent(Order.Id, UtcNowText) = 0 then
      raise EOrderConflict.Create('nothing_to_send');
    Result := Finish(Context, Order, 'orders.send');
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TOrderService.Transfer(const AToken, AEstablishmentId, AId, ATableId: string;
  const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
begin
  Context := Start(AToken, AEstablishmentId, 'orders.write', ARequestId, AOrigin);
  try
    Order := LockOrder(Context, AId);
    CheckVersion(Order, AExpectedVersion);
    if not (Order.Status in [osOpen, osClosing]) or (Order.Channel <> 'salon') then
      raise EOrderConflict.Create('order_not_open');
    if not IsCanonicalId(LowerCase(ATableId)) or
      not FRepository.TableIsUsable(Order.EstablishmentId, LowerCase(ATableId)) then
      raise EDomainValidation.Create('invalid_reference:table_id');
    Order.TableId := LowerCase(ATableId);
    Result := Finish(Context, Order, 'orders.transfer');
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TOrderService.Close(const AToken, AEstablishmentId, AId: string; const ARequest: TCloseRequest;
  const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
  Item: TOrderItem;
  HasItems: Boolean;
begin
  Context := Start(AToken, AEstablishmentId, 'orders.close', ARequestId, AOrigin);
  try
    Order := LockOrder(Context, AId);
    CheckVersion(Order, AExpectedVersion);
    if Order.Status <> osOpen then
      raise EOrderConflict.Create('order_not_open');
    HasItems := False;
    for Item in Order.Items do
      HasItems := HasItems or (Item.Status <> isCancelled);
    if not HasItems then
      raise EOrderConflict.Create('order_without_items');
    if not TOrderRules.ValidCustomerDocument(ARequest.CustomerDocument) then
      raise EDomainValidation.Create('invalid_field:customer_document');
    if (ARequest.DiscountCents > 0) and (Length(Trim(ARequest.DiscountReason)) < 3) then
      raise EDomainValidation.Create('required_field:discount_reason');
    if Length(ARequest.DiscountReason) > 140 then
      raise EDomainValidation.Create('invalid_field:discount_reason');
    if not ARequest.ServiceFee then
      Order.ServiceFeeBps := 0; // recusa registrada na auditoria (orders.close) com quem fechou
    Order.DiscountCents := ARequest.DiscountCents;
    Order.DiscountReason := Trim(ARequest.DiscountReason);
    Order.CustomerDocument := ARequest.CustomerDocument;
    Recalculate(Order);
    Order.Status := osClosing;
    Order.ClosedBy := Context.Identity.UserId;
    Order.ClosedAt := UtcNowText;
    Result := Finish(Context, Order, 'orders.close');
  except
    on E: EOrderRule do
    begin
      Fail(E);
      raise EDomainValidation.Create(E.Message);
    end;
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TOrderService.Reopen(const AToken, AEstablishmentId, AId: string; const AExpectedVersion: Integer;
  const ARequestId, AOrigin: string): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
begin
  Context := Start(AToken, AEstablishmentId, 'orders.reopen', ARequestId, AOrigin);
  try
    Order := LockOrder(Context, AId);
    CheckVersion(Order, AExpectedVersion);
    if Order.Status <> osClosing then
      raise EOrderConflict.Create('order_not_closing');
    if Length(Order.Payments) > 0 then
      raise EOrderConflict.Create('order_has_payments');
    Order.Status := osOpen;
    Order.ServiceFeeBps := FRepository.ServiceFeeBps(Order.EstablishmentId);
    if Order.Channel = 'counter' then
      Order.ServiceFeeBps := 0;
    Order.DiscountCents := 0;
    Order.DiscountReason := '';
    Order.ClosedBy := '';
    Order.ClosedAt := '';
    Recalculate(Order);
    Result := Finish(Context, Order, 'orders.reopen');
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TOrderService.Pay(const AToken, AEstablishmentId, AId: string; const ARequest: TPaymentRequest;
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

function TOrderService.Cancel(const AToken, AEstablishmentId, AId, AReason: string;
  const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
  Item: TOrderItem;
begin
  Context := Start(AToken, AEstablishmentId, 'orders.write', ARequestId, AOrigin);
  try
    Order := LockOrder(Context, AId);
    CheckVersion(Order, AExpectedVersion);
    if not (Order.Status in [osOpen, osClosing]) then
      raise EOrderConflict.Create('order_not_open');
    if Length(Order.Payments) > 0 then
      raise EOrderConflict.Create('order_has_payments');
    for Item in Order.Items do
      if Item.Status <> isCancelled then
        raise EOrderConflict.Create('order_has_items');
    if (Length(Trim(AReason)) < 3) or (Length(AReason) > 140) then
      raise EDomainValidation.Create('required_field:reason');
    Order.Status := osCancelled;
    Order.CancelReason := Trim(AReason);
    Order.ClosedBy := Context.Identity.UserId;
    Order.ClosedAt := UtcNowText;
    Result := Finish(Context, Order, 'orders.cancel');
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

end.
