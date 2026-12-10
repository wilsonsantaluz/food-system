unit RhemAliceFood.Application.Orders.Services;

// Comanda (Sales, ADR-0028): abertura, itens, envio à produção, estágios, divisão, pagamento,
// fechamento, reabertura, transferência e o pedido do tablet da mesa. Um serviço coeso; cada
// operação abre e fecha a própria transação (Start/Fail) e a baixa de estoque roda na mesma
// transação do pagamento que quita a comanda.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.SelfService.TerminalRules, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.People.Account, RhemAliceFood.Domain.Orders.DeliveryRules,
  RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Application.Core.Service,
  RhemAliceFood.Application.Core.RecordService, RhemAliceFood.Domain.Orders.Entities;

function ProductionSources(const AOrder: TOrder; const AItemIds: TArray<string>;
  const ASentAt: string): TArray<TProductionSource>;

type
  // Zonas de entrega da filial (delivery_zones.read/write).
  TDeliveryZoneService = class(TRecordService<TDeliveryZoneData, TDeliveryZone>)
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TDeliveryZone>;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
  end;

  TOrderService = class
  strict private
    FWork: IUnitOfWork;
    FRepository: IOrderRepository;
    FPrintQueue: IOrderPrintQueue;
    FProductionQueue: IOrderProductionQueue;
    FRecords: IScopeDirectory;
    FCatalog: ICatalogViews;
    FAuthorizer: IAuthorizer;
    FSecurity: ISessionAuthenticator;
    FTablet: ITabletAuthenticator;
    FStockConsumer: IOrderStockConsumer;
    function Start(const AToken, AEstablishmentId, APermission, ARequestId, AOrigin: string): TAccessContext;
    function StartTablet(const ASecret: string): TTabletActor;
    function OpenTabletOrder(const AActor: TTabletActor): string;
    // Cartão-comanda: do código digitado à comanda (ETabCardRejected se não vale). Código livre abre a
    // comanda na mesa do tablet quando AOpen; com comanda aberta devolve a dela, em qualquer mesa.
    function CardOrderOf(const AActor: TTabletActor; const ACode: string; const AOpen: Boolean): string;
    function OpenCardOrder(const AActor: TTabletActor; const ACard: TTabCardRef): string;
    procedure Fail(const E: Exception);
    function LockOrder(const AContext: TAccessContext; const AId: string): TOrder;
    function Load(const AContext: TAccessContext; const AId: string): TOrder;
    procedure CheckVersion(const AOrder: TOrder; const AExpected: Integer);
    procedure Recalculate(var AOrder: TOrder);
    // Item do cardápio vigente com preço congelado (IT-01..03) e as escolhas de complementos/perguntas
    // (C4): devolve os adicionais/inclusos e ajusta o preço do item (média de sabores). Não grava.
    function NewProductItem(const AOrder: TOrder; const AMenu: TArray<TMenuViewItem>; const AProductId: string;
      const AQuantity: Integer; const ANote, ASizeId: string): TOrderItem;
    function PriceOptions(const AOrder: TOrder; var AItem: TOrderItem; const AMenu: TArray<TMenuViewItem>;
      const ASelections: TArray<TOptionSelection>): TArray<TOrderItem>;
    procedure InsertLine(var AOrder: TOrder; const AItem: TOrderItem; const AChildren: TArray<TOrderItem>);
    function SubmissionResult(const AOrder: TOrder; const ARow: TTabletSubmissionRow): TTabletSubmission;
    function Finish(const AContext: TAccessContext; var AOrder: TOrder; const AAction: string): TOrder;
    function UserReference(const AId, AField: string): string;
    procedure ApplyDetails(var AOrder: TOrder; const ADetails: TOrderDetails);
    procedure AddStage(var AOrder: TOrder; const AStage: TOrderStage; const AUserId: string);
    // Confere os itens de um pagamento por item e calcula a parte de cada um (Fase 7).
    function PriceItems(const AOrder: TOrder; const AItems: TArray<TPaymentItem>;
      out AItemsCents: Int64): TArray<TPaymentItem>;
    // ST04: baixa os itens vendidos no estoque na MESMA transação, quando a comanda é quitada.
    procedure ConsumeStock(const AContext: TAccessContext; const AOrder: TOrder);
    // Regras comuns do recebimento (manual e maquininha), na transação do chamador, com a comanda
    // e o caixa já travados.
    procedure Settle(const AContext: TAccessContext; var AOrder: TOrder; const ARequest: TPaymentRequest;
      const ACashSessionId: string; out APaymentId: string);
    procedure Store(const AContext: TAccessContext; var AOrder: TOrder; const AAction: string);
    procedure DemandNoCardPending(const AOrderId: string);
    function ReversalSession(const AOrder: TOrder; const APayment: TOrderPayment; const AFallback: string): string;
  public
    // Cobrança em maquininha, sem autenticação nem commit: o chamador já autorizou e é dono da
    // transação. Confere antes de cobrar tudo o que o lançamento vai exigir.
    function CheckCardPayment(const AContext: TAccessContext; const AOrderId: string;
      const ARequest: TPaymentRequest; out ACashSessionId: string): TOrder;
    // Lança o recebimento já aprovado no caixa informado; devolve o id do pagamento.
    function RecordCardPayment(const AContext: TAccessContext; const AOrderId: string;
      const ARequest: TPaymentRequest; const ACashSessionId: string): string;
    // Estorno: devolve o caixa que receberá a saída ('' se não há o que estornar).
    function CheckCardReversal(const AContext: TAccessContext; const AOrderId, APaymentId: string): string;
    procedure ReverseCardPayment(const AContext: TAccessContext; const AOrderId, APaymentId,
      ACashSessionId: string);
    // Caixa aberto do operador, travado ('' se não houver).
    function OpenCashSession(const AContext: TAccessContext): string;
    // Forma cadastrada da empresa, para a configuração da integração.
    function FindCardMethod(const ACompanyId, AId: string; out AMethod: TPaymentMethodInfo): Boolean;
    constructor Create(const AWork: IUnitOfWork; const ARepository: IOrderRepository;
      const ARecords: IScopeDirectory; const ACatalog: ICatalogViews; const AAuthorizer: IAuthorizer; const ASecurity: ISessionAuthenticator;
      const APrintQueue: IOrderPrintQueue = nil; const ATablet: ITabletAuthenticator = nil;
      const AProductionQueue: IOrderProductionQueue = nil;
      const AStockConsumer: IOrderStockConsumer = nil);
    destructor Destroy; override;
    function AddOrderItem(const ACaller: TCaller; const AEstablishmentId: string; const AId: string; const AProductId: string; const AQuantity: Integer; const ANote: string; const AOptions: TArray<TOptionSelection> = nil; const ASizeId: string = ''): TOrder;
    function CancelOrder(const ACaller: TCaller; const AEstablishmentId: string; const AId: string; const AReason: string; const AExpectedVersion: Integer): TOrder;
    function CancelOrderItem(const ACaller: TCaller; const AEstablishmentId: string; const AId: string; const AItemId: string; const AReason: string): TOrder;
    function ChangeOrderItemQuantity(const ACaller: TCaller; const AEstablishmentId: string; const AId: string; const AItemId: string; const AQuantity: Integer; const AExpectedVersion: Integer): TOrder;
    function ChangeOrderStage(const ACaller: TCaller; const AEstablishmentId: string; const AId: string; const AStage: string; const ACourierGiven: Boolean; const ACourierId: string): TOrder;
    function CloseOrder(const ACaller: TCaller; const AEstablishmentId: string; const AId: string; const ARequest: TCloseRequest; const AExpectedVersion: Integer): TOrder;
    function GetOrder(const ACaller: TCaller; const AEstablishmentId: string; const AId: string): TOrder;
    function GetOrderProductOptions(const ACaller: TCaller; const AEstablishmentId: string; const AProductId: string): TArray<TOptionGroup>;
    function GetOrderTimeline(const ACaller: TCaller; const AEstablishmentId: string; const AId: string; const AIncludeFinancial: Boolean): TArray<TTimelineEntry>;
    function GetSalonBoard(const ACaller: TCaller; const AEstablishmentId: string; const ARoomId: string): TSalonBoard;
    function GetTabletAttendance(const ACaller: TCaller; const ASecret: string;
      const ATabCode: string = ''): TTabletAttendance;
    function GetTabletSubmission(const ACaller: TCaller; const ASecret: string; const AKey: string): TTabletSubmission;
    function ListOrders(const ACaller: TCaller; const AEstablishmentId: string; const AStatus: string; const AChannel: string; const ATableId: string; const ALimit: Integer): TArray<TOrder>;
    function OpenOrder(const ACaller: TCaller; const AEstablishmentId: string; const AChannel: string; const ATableId: string; const APeople: Integer; const ADetails: TOrderDetails): TOrder;
    function PayOrder(const ACaller: TCaller; const AEstablishmentId: string; const AId: string; const ARequest: TPaymentRequest): TOrder;
    function ReopenOrder(const ACaller: TCaller; const AEstablishmentId: string; const AId: string; const AExpectedVersion: Integer): TOrder;
    function ResolveOrderProductionPending(const ACaller: TCaller; const AEstablishmentId: string; const AId: string; const AProductionItemId: string; const ADecision: string; const AReason: string; const AExpectedVersion: Integer): TOrder;
    function SendOrder(const ACaller: TCaller; const AEstablishmentId: string; const AId: string): TOrder;
    function SplitOrder(const ACaller: TCaller; const AEstablishmentId: string; const AId: string; const AParts: Integer; const AItems: TArray<TPaymentItem>): TSplitResult;
    function SubmitTabletOrder(const ACaller: TCaller; const ASecret: string; const ARequest: TTabletSubmissionRequest): TTabletSubmission;
    function TransferOrder(const ACaller: TCaller; const AEstablishmentId: string; const AId: string; const ATableId: string; const AExpectedVersion: Integer): TOrder;
    // Cartão-comanda: unir duas comandas (os itens da origem passam para o destino e a origem é encerrada sem
    // cobrança) e mover itens entre comandas. Exigem motivo e ficam em order_item_moves; nada é apagado.
    function MergeOrders(const ACaller: TCaller; const AEstablishmentId, ATargetId, ASourceId, AReason: string;
      const ATargetVersion, ASourceVersion: Integer): TOrder;
    function MoveOrderItems(const ACaller: TCaller; const AEstablishmentId, ASourceId, ATargetId, AReason: string;
      const AItemIds: TArray<string>; const ASourceVersion, ATargetVersion: Integer): TOrderMoveResult;
    function UpdateOrderDetails(const ACaller: TCaller; const AEstablishmentId: string; const AId: string; const ADetails: TOrderDetails; const AExpectedVersion: Integer): TOrder;
  end;


implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, RhemAliceFood.Domain.Core.Formats,
  RhemAliceFood.Domain.Floor.Entities;

constructor TDeliveryZoneService.Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TDeliveryZone>;
  const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
var
  Policy: TRecordPolicy;
begin
  Policy := Default(TRecordPolicy);
  Policy.ReadPermission := 'delivery_zones.read';
  Policy.WritePermission := 'delivery_zones.write';
  Policy.Audit := 'delivery-zones';
  Policy.BranchRead := True;
  Policy.ByEstablishment := True;
  Policy.SortFields := ['description', 'fee_cents', 'estimated_minutes'];
  inherited Create(AWork, ARepository, Policy, ADirectory, AAuthorizer, ASessions);
end;

function ProductionSources(const AOrder: TOrder; const AItemIds: TArray<string>;
  const ASentAt: string): TArray<TProductionSource>;
var
  Item: TOrderItem;
  Id: string;
  Found: Boolean;
  Source: TProductionSource;
begin
  Result := nil;
  for Id in AItemIds do
  begin
    Found := False;
    for Item in AOrder.Items do
      if Item.Id = Id then
      begin
        Found := True;
        Break;
      end;
    if not Found or (Item.Kind <> 'product') then
      Continue;
    Source := Default(TProductionSource);
    Source.CompanyId := AOrder.CompanyId;
    Source.EstablishmentId := AOrder.EstablishmentId;
    Source.OrderId := AOrder.Id;
    Source.OrderItemId := Item.Id;
    Source.ProductId := Item.ProductId;
    Source.Channel := AOrder.Channel;
    Source.TableIdentification := AOrder.TableIdentification;
    Source.CallNumber := AOrder.CallNumber;
    Source.SentAt := ASentAt;
    Source.Quantity := Item.Quantity;
    Result := Result + [Source];
  end;
end;

constructor TOrderService.Create(const AWork: IUnitOfWork; const ARepository: IOrderRepository;
  const ARecords: IScopeDirectory; const ACatalog: ICatalogViews; const AAuthorizer: IAuthorizer; const ASecurity: ISessionAuthenticator;
  const APrintQueue: IOrderPrintQueue; const ATablet: ITabletAuthenticator;
  const AProductionQueue: IOrderProductionQueue; const AStockConsumer: IOrderStockConsumer);
begin
  inherited Create;
  FTablet := ATablet;
  FWork := AWork;
  FRepository := ARepository;
  FPrintQueue := APrintQueue;
  FProductionQueue := AProductionQueue;
  FRecords := ARecords;
  FCatalog := ACatalog;
  FAuthorizer := AAuthorizer;
  FSecurity := ASecurity;
  FStockConsumer := AStockConsumer;
end;

destructor TOrderService.Destroy;
begin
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
  AOrder.TotalCents := TOrderRules.Total(AOrder.SubtotalCents, AOrder.ServiceFeeCents, AOrder.DeliveryFeeCents,
    AOrder.DiscountCents);
end;

function TOrderService.UserReference(const AId, AField: string): string;
begin
  Result := LowerCase(AId);
  if Result = '' then
    Exit;
  if not IsCanonicalId(Result) or not FRepository.UserIsActive(Result) then
    raise EDomainValidation.Create('invalid_reference:' + AField);
end;

procedure TOrderService.ApplyDetails(var AOrder: TOrder; const ADetails: TOrderDetails);
var
  Contact: TCustomerContact;
  Zone: TDeliveryZoneInfo;
  Address: TDeliveryAddress;
  Id: string;
  IsDelivery, Staged: Boolean;
begin
  IsDelivery := AOrder.Channel = 'delivery';
  Staged := TDeliveryRules.HasStages(AOrder.Channel);
  // Cliente: opcional em todos os canais, obrigatório na entrega. Nome e telefone são copiados.
  if ADetails.Has('customer_id') then
  begin
    Id := LowerCase(ADetails.CustomerId);
    if Id = '' then
    begin
      AOrder.CustomerId := '';
      AOrder.CustomerName := '';
      AOrder.CustomerPhone := '';
    end
    else
    begin
      if not IsCanonicalId(Id) or not FRepository.FindCustomerContact(AOrder.CompanyId, Id, Contact) then
        raise EDomainValidation.Create('invalid_reference:customer_id');
      if not Contact.Active then
        raise EDomainValidation.Create('customer_inactive');
      // Trocar o cliente da entrega exige o endereço do novo cliente.
      if IsDelivery and (Id <> AOrder.CustomerId) and not ADetails.Has('address_id') then
        raise EDomainValidation.Create('required_field:address_id');
      AOrder.CustomerId := Contact.Id;
      AOrder.CustomerName := Contact.Name;
      AOrder.CustomerPhone := Contact.Phone;
    end;
  end;
  // Endereço (só entrega): endereço ativo do cliente do pedido, copiado.
  if ADetails.Has('address_id') then
  begin
    Id := LowerCase(ADetails.AddressId);
    if (Id <> '') and not IsDelivery then
      raise EDomainValidation.Create('invalid_field:address_id');
    if Id = '' then
    begin
      AOrder.AddressId := '';
      AOrder.DeliveryAddress := Default(TDeliveryAddress);
    end
    else
    begin
      if AOrder.CustomerId = '' then
        raise EDomainValidation.Create('required_field:customer_id');
      if not IsCanonicalId(Id) or
        not FRepository.FindCustomerAddress(AOrder.CompanyId, AOrder.CustomerId, Id, Address) then
        raise EDomainValidation.Create('invalid_reference:address_id');
      AOrder.AddressId := Id;
      AOrder.DeliveryAddress := Address;
    end;
  end;
  // Região (só entrega): taxa e tempo estimado vêm da região; reenviar a mesma atualiza a taxa.
  if ADetails.Has('delivery_zone_id') then
  begin
    Id := LowerCase(ADetails.DeliveryZoneId);
    if (Id <> '') and not IsDelivery then
      raise EDomainValidation.Create('invalid_field:delivery_zone_id');
    if Id = '' then
    begin
      AOrder.DeliveryZoneId := '';
      AOrder.DeliveryZoneDescription := '';
      AOrder.DeliveryFeeCents := 0;
      AOrder.EstimatedMinutes := -1;
    end
    else
    begin
      if not IsCanonicalId(Id) or not FRepository.FindDeliveryZone(AOrder.EstablishmentId, Id, Zone) then
        raise EDomainValidation.Create('invalid_reference:delivery_zone_id');
      if not Zone.Active then
        raise EDomainValidation.Create('delivery_zone_inactive');
      AOrder.DeliveryZoneId := Zone.Id;
      AOrder.DeliveryZoneDescription := Zone.Description;
      AOrder.DeliveryFeeCents := TDeliveryRules.DeliveryFee(AOrder.Channel, Zone.FeeCents);
      AOrder.EstimatedMinutes := Zone.EstimatedMinutes;
    end;
  end;
  if ADetails.Has('scheduled_for') then
  begin
    if (ADetails.ScheduledFor <> '') and not Staged then
      raise EDomainValidation.Create('invalid_field:scheduled_for');
    if ADetails.ScheduledFor = '' then
      AOrder.ScheduledFor := ''
    else
      try
        AOrder.ScheduledFor := TResourceValidator.NormalizeInstant(ADetails.ScheduledFor);
      except
        on EResourceValidation do
          raise EDomainValidation.Create('invalid_field:scheduled_for');
      end;
  end;
  if ADetails.Has('courier_id') then
  begin
    if (ADetails.CourierId <> '') and not IsDelivery then
      raise EDomainValidation.Create('invalid_field:courier_id');
    AOrder.CourierId := UserReference(ADetails.CourierId, 'courier_id');
  end;
  if ADetails.Has('attendant_id') then
    AOrder.AttendantId := UserReference(ADetails.AttendantId, 'attendant_id');
  if ADetails.Has('note') then
  begin
    if Length(ADetails.Note) > 250 then
      raise EDomainValidation.Create('invalid_field:note');
    AOrder.Note := Trim(ADetails.Note);
  end;
  if ADetails.Has('call_number') then
  begin
    if Length(Trim(ADetails.CallNumber)) > 10 then
      raise EDomainValidation.Create('invalid_field:call_number');
    AOrder.CallNumber := Trim(ADetails.CallNumber);
  end;
  if ADetails.Has('tab_name') then
  begin
    if not TOrderRules.ValidTabName(ADetails.TabName, False) or ((Trim(ADetails.TabName) <> '') and (AOrder.Channel <> 'salon')) then
      raise EDomainValidation.Create('invalid_field:tab_name');
    AOrder.TabName := Trim(ADetails.TabName);
  end;
  if ADetails.Has('finish_on_payment') then
  begin
    if ADetails.FinishOnPayment and not Staged then
      raise EDomainValidation.Create('invalid_field:finish_on_payment');
    AOrder.FinishOnPayment := ADetails.FinishOnPayment;
  end;
  if IsDelivery then
  begin
    if AOrder.CustomerId = '' then
      raise EDomainValidation.Create('required_field:customer_id');
    if AOrder.AddressId = '' then
      raise EDomainValidation.Create('required_field:address_id');
    if AOrder.DeliveryZoneId = '' then
      raise EDomainValidation.Create('required_field:delivery_zone_id');
  end;
end;

procedure TOrderService.AddStage(var AOrder: TOrder; const AStage: TOrderStage; const AUserId: string);
var
  Entry: TOrderStageEntry;
begin
  Entry := Default(TOrderStageEntry);
  Entry.Stage := TDeliveryRules.StageText(AStage);
  Entry.CourierId := AOrder.CourierId;
  Entry.CreatedBy := AUserId;
  Entry.CreatedAt := UtcNowText;
  FRepository.InsertStage(AOrder.Id, Entry);
  AOrder.Stage := Entry.Stage;
end;

function TOrderService.Finish(const AContext: TAccessContext; var AOrder: TOrder; const AAction: string): TOrder;
begin
  Store(AContext, AOrder, AAction);
  if not FRepository.Find(AContext.Scope.EstablishmentId, AOrder.Id, True, Result) then
    raise ERecordNotFound.Create('not_found');
  FWork.Commit;
end;

function TOrderService.NewProductItem(const AOrder: TOrder; const AMenu: TArray<TMenuViewItem>;
  const AProductId: string; const AQuantity: Integer; const ANote, ASizeId: string): TOrderItem;
var
  Entry: TMenuViewItem;
  Size: TMenuSize;
  Product, Wanted: string;
  Found: Boolean;
begin
  Product := LowerCase(AProductId);
  if not IsCanonicalId(Product) then
    raise EDomainValidation.Create('invalid_reference:product_id');
  // IT-01/IT-03: produto do cardápio ativo, disponível e com preço vigente agora. O preço é da
  // filial/canal (não do cardápio): o mesmo produto em dois cardápios tem o mesmo preço.
  for Entry in AMenu do
    if Entry.ProductId = Product then
    begin
      if not Entry.HasPrice then
        raise EDomainValidation.Create('product_without_price');
      Result := Default(TOrderItem);
      Result.Id := LowerCase(TGUID.NewGuid.ToString.Substring(1, 36));
      Result.Kind := 'product';
      Result.ProductId := Product;
      Result.Code := Entry.Code;
      Result.Description := Entry.Description;
      Result.UnitCode := Entry.UnitCode;
      Result.Quantity := AQuantity;
      Result.UnitPriceCents := Entry.AmountCents; // IT-02: preço congelado no lançamento
      Wanted := LowerCase(Trim(ASizeId));
      if Entry.HasSizes then
      begin
        // Produto com tamanhos: o tamanho é obrigatório e o preço é o dele (vigente agora).
        if Wanted = '' then
          raise EDomainValidation.Create('size_required');
        Found := False;
        for Size in Entry.Sizes do
          if Size.Id = Wanted then
          begin
            Found := True;
            Result.SizeId := Size.Id;
            Result.Description := Entry.Description + ' - ' + Size.Name;
            Result.UnitPriceCents := Size.AmountCents;
          end;
        if not Found then
          raise EDomainValidation.Create('invalid_field:size_id');
      end
      else if Wanted <> '' then
        raise EDomainValidation.Create('invalid_field:size_id');
      Result.TotalCents := Result.UnitPriceCents * AQuantity;
      Result.Note := Trim(ANote);
      Result.Status := isPending;
      Result.ServiceFeeExempt := FRepository.ServiceFeeExempt(AOrder.CompanyId, Product);
      Exit;
    end;
  raise EDomainValidation.Create('product_not_in_menu');
end;

function TOrderService.PriceOptions(const AOrder: TOrder; var AItem: TOrderItem;
  const AMenu: TArray<TMenuViewItem>; const ASelections: TArray<TOptionSelection>): TArray<TOrderItem>;
var
  Groups: TArray<TOptionGroup>;
  Group: TOptionGroup;
  Option: TOptionDefinition;
  Selection: TOptionSelection;
  Child: TOrderItem;
  Entry: TMenuViewItem;
  Prices: TArray<Int64>;
  Quantities: TArray<Integer>;
  Price: Int64;
  Found, HasAverage: Boolean;
begin
  Groups := FRepository.OptionGroups(AOrder.CompanyId, AItem.ProductId);
  try
    TOptionRules.Validate(Groups, ASelections);
  except
    on E: EOptionRule do raise EDomainValidation.Create(E.Message);
  end;
  HasAverage := False;
  Result := nil;
  for Group in Groups do
  begin
    Prices := nil; Quantities := nil;
    for Selection in ASelections do
      for Option in Group.Options do
        if Option.Id = Selection.OptionId then
        begin
          Child := Default(TOrderItem);
          Child.Id := LowerCase(TGUID.NewGuid.ToString.Substring(1, 36));
          Child.ParentItemId := AItem.Id;
          Child.OptionId := Option.Id;
          Child.ProductId := Option.ProductId;
          Child.Description := Option.Description;
          Child.Code := AItem.Code;
          Child.UnitCode := AItem.UnitCode;
          Child.Kind := 'addon';
          Child.Status := isPending;
          Child.CreatedBy := AItem.CreatedBy;
          Child.Origin := AItem.Origin;
          Child.SubmissionId := AItem.SubmissionId;
          // Quantidade da escolha por unidade do produto principal.
          if Int64(AItem.Quantity) * Selection.Quantity > 9999 then
            raise EDomainValidation.Create('invalid_field:options.quantity');
          Child.Quantity := AItem.Quantity * Selection.Quantity;
          Child.ServiceFeeExempt := AItem.ServiceFeeExempt;
          if Option.ProductId <> '' then
            Child.ServiceFeeExempt := FRepository.ServiceFeeExempt(AOrder.CompanyId, Option.ProductId);
          if Group.Pricing = 'average' then
          begin
            Found := False; Price := 0;
            for Entry in AMenu do
              if Entry.ProductId = Option.ProductId then
              begin
                Found := Entry.HasPrice;
                Price := Entry.AmountCents;
                Break;
              end;
            if not Found then raise EDomainValidation.Create('flavor_without_price');
            Prices := Prices + [Price];
            Quantities := Quantities + [Selection.Quantity];
            Child.Kind := 'included';
          end
          else if Option.Included then
            Child.Kind := 'included'
          else
            Child.UnitPriceCents := Option.AdditionalCents;
          Child.TotalCents := Child.UnitPriceCents * Child.Quantity;
          Result := Result + [Child];
        end;
    if Length(Prices) > 0 then
    begin
      if HasAverage then raise EDomainValidation.Create('multiple_flavor_groups');
      HasAverage := True;
      try
        AItem.UnitPriceCents := TOptionRules.Average(Prices, Quantities);
      except
        on E: EOptionRule do raise EDomainValidation.Create(E.Message);
      end;
      AItem.TotalCents := AItem.UnitPriceCents * AItem.Quantity;
    end;
  end;
end;

procedure TOrderService.InsertLine(var AOrder: TOrder; const AItem: TOrderItem; const AChildren: TArray<TOrderItem>);
var
  Child: TOrderItem;
begin
  FRepository.InsertItem(AOrder.Id, AOrder.CompanyId, AItem);
  AOrder.Items := AOrder.Items + [AItem];
  for Child in AChildren do
  begin
    FRepository.InsertItem(AOrder.Id, AOrder.CompanyId, Child);
    AOrder.Items := AOrder.Items + [Child];
  end;
end;

function TOrderService.PriceItems(const AOrder: TOrder; const AItems: TArray<TPaymentItem>;
  out AItemsCents: Int64): TArray<TPaymentItem>;
var
  Wanted: TPaymentItem;
  Item, Child: TOrderItem;
  Found: Boolean;
  I, J: Integer;
  LineCents: Int64;
begin
  if Length(AItems) > 200 then
    raise EDomainValidation.Create('invalid_field:items');
  AItemsCents := 0;
  SetLength(Result, Length(AItems));
  for I := 0 to High(AItems) do
  begin
    Wanted := AItems[I];
    Wanted.ItemId := LowerCase(Wanted.ItemId);
    for J := 0 to I - 1 do
      if Result[J].ItemId = Wanted.ItemId then
        raise EDomainValidation.Create('invalid_field:items');
    Found := False;
    for Item in AOrder.Items do
      if Item.Id = Wanted.ItemId then
      begin
        Found := True;
        // Só o item principal é escolhido; adicionais e inclusos vão junto, na mesma proporção.
        if (Item.Kind <> 'product') or (Item.Status = isCancelled) then
          raise EDomainValidation.Create('invalid_field:items');
        if (Wanted.Quantity < 1) or (Wanted.Quantity > Item.Quantity) then
          raise EDomainValidation.Create('invalid_field:items');
        if Wanted.Quantity > Item.Quantity - Item.PaidQuantity then
          raise EOrderConflict.Create('item_already_paid');
        LineCents := Item.TotalCents;
        for Child in AOrder.Items do
          if (Child.ParentItemId = Item.Id) and (Child.Status <> isCancelled) then
            Inc(LineCents, Child.TotalCents);
        Wanted.AmountCents := TOrderRules.ItemsShare(LineCents * Wanted.Quantity div Item.Quantity,
          AOrder.SubtotalCents, AOrder.TotalCents, High(Int64));
        Inc(AItemsCents, LineCents * Wanted.Quantity div Item.Quantity);
      end;
    if not Found then
      raise EDomainValidation.Create('invalid_reference:items');
    Result[I] := Wanted;
  end;
end;

procedure TOrderService.ConsumeStock(const AContext: TAccessContext; const AOrder: TOrder);
var
  Lines: TArray<TOrderStockLine>;
  Item: TOrderItem;
  Line: TOrderStockLine;
begin
  if FStockConsumer = nil then Exit;
  Lines := nil;
  for Item in AOrder.Items do
  begin
    // Só o item principal vendido baixa estoque; adicionais/inclusos são parte do principal e
    // itens cancelados não foram vendidos.
    if (Item.Kind <> 'product') or (Item.ParentItemId <> '') or (Item.Status = isCancelled) then
      Continue;
    if (Item.ProductId = '') or (Item.Quantity <= 0) then Continue;
    Line := Default(TOrderStockLine);
    Line.ItemId := Item.Id;
    Line.ProductId := Item.ProductId;
    Line.UnitCode := Item.UnitCode;
    Line.Quantity := Item.Quantity;
    Lines := Lines + [Line];
  end;
  if Length(Lines) = 0 then Exit;
  // Mesma transação do pagamento: se a baixa falhar, o pagamento também é desfeito.
  FStockConsumer.ConsumeOrder(AContext, AOrder.Id, Lines);
end;

{ Fase 9.4: autoatendimento da mesa (credencial do tablet) }

// Abre a transação e autentica o terminal no banco (revogação vale já nesta requisição).
function TOrderService.StartTablet(const ASecret: string): TTabletActor;
begin
  if FTablet = nil then
    raise ENotSupportedException.Create('tablet_orders_not_configured');
  FWork.BeginTransaction;
  try
    if not FTablet.Identify(ASecret, Result) then
      raise ETerminalDenied.Create('invalid_terminal');
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TOrderService.SubmissionResult(const AOrder: TOrder; const ARow: TTabletSubmissionRow): TTabletSubmission;
var
  Item: TOrderItem;
begin
  Result := Default(TTabletSubmission);
  Result.Id := ARow.Id;
  Result.AttendanceId := AOrder.Id;
  Result.IdempotencyKey := ARow.IdempotencyKey;
  Result.CreatedAt := ARow.CreatedAt;
  Result.OrderNumber := AOrder.Number;
  Result.TabName := AOrder.TabName;
  Result.TotalCents := ARow.TotalCents;
  for Item in AOrder.Items do
    if Item.SubmissionId = ARow.Id then
      Result.Items := Result.Items + [Item];
end;

// Autoatendimento: comanda da mesa aberta pelo próprio tablet no primeiro envio (mesmas regras do
// Open de salão; opened_by = terminal). Se o funcionário abriu a mesa nesse meio tempo, usa a dele.
function TOrderService.OpenTabletOrder(const AActor: TTabletActor): string;
var
  Order: TOrder;
begin
  Result := AActor.AttendanceId;
  if Result = '' then
    Result := FRepository.CurrentTableOrder(AActor.EstablishmentId, AActor.TableId);
  if Result <> '' then
  begin
    if not FRepository.Lock(AActor.EstablishmentId, Result) then
      raise EOrderConflict.Create('attendance_changed');
    Exit;
  end;
  if not FRepository.TabletSelfOpen(AActor.EstablishmentId) then
    raise EOrderConflict.Create('attendance_required');
  if not FRepository.TableIsUsable(AActor.EstablishmentId, AActor.TableId) then
    raise EOrderConflict.Create('attendance_changed');
  Order := Default(TOrder);
  Order.Id := LowerCase(TGUID.NewGuid.ToString.Substring(1, 36));
  Order.CompanyId := AActor.CompanyId;
  Order.EstablishmentId := AActor.EstablishmentId;
  Order.Channel := 'salon';
  Order.TableId := AActor.TableId;
  Order.ServiceFeeBps := FRepository.ServiceFeeBps(Order.EstablishmentId);
  Order.Status := osOpen;
  Order.EstimatedMinutes := -1;
  Recalculate(Order);
  Order.BusinessDate := LocalBusinessDate;
  Order.Number := FRepository.NextNumber(Order.EstablishmentId, Order.BusinessDate);
  Order.OpenedBy := AActor.TerminalId;
  Order.OpenedAt := UtcNowText;
  Order.Version := 1;
  try
    FRepository.Insert(Order);
  except
    // ux_orders_open_table: outro envio (ou o funcionário) abriu a mesa ao mesmo tempo.
    on E: EOrderConflict do
      if E.Message = 'table_occupied' then raise EOrderConflict.Create('attendance_changed') else raise;
  end;
  FTablet.Audit('tablet.orders.open', 'success', AActor, '', '');
  Result := Order.Id;
end;

function TOrderService.CardOrderOf(const AActor: TTabletActor; const ACode: string; const AOpen: Boolean): string;
var
  Key: string;
  Card: TTabCardRef;
begin
  Key := TTabCardRules.Key(ACode);
  Card := Default(TTabCardRef);
  if Key <> '' then
    Card := FRepository.ResolveTabCard(AActor.EstablishmentId, Key);
  if not Card.Found then
    raise ETabCardRejected.Create('tab_card_unknown',
      TTabCardRules.Suggest(Key, FRepository.ActiveTabCodes(AActor.EstablishmentId)));
  if not Card.Active then
    raise ETabCardRejected.Create('tab_card_inactive', nil);
  Result := Card.OpenOrderId;
  if (Result = '') and AOpen then
    Result := OpenCardOrder(AActor, Card);
end;

// Comanda nova de um cartão livre: na mesa do tablet, com o código como nome (único na filial, então
// também cumpre o índice de uma comanda por nome e mesa). O garçom já abriu a mesa com o PIN.
function TOrderService.OpenCardOrder(const AActor: TTabletActor; const ACard: TTabCardRef): string;
var
  Order: TOrder;
begin
  if not FRepository.TableIsUsable(AActor.EstablishmentId, AActor.TableId) then
    raise EOrderConflict.Create('attendance_changed');
  Order := Default(TOrder);
  Order.Id := LowerCase(TGUID.NewGuid.ToString.Substring(1, 36));
  Order.CompanyId := AActor.CompanyId;
  Order.EstablishmentId := AActor.EstablishmentId;
  Order.Channel := 'salon';
  Order.TableId := AActor.TableId;
  Order.TabName := ACard.Code;
  Order.TabCardId := ACard.CardId;
  Order.ServiceFeeBps := FRepository.ServiceFeeBps(Order.EstablishmentId);
  Order.Status := osOpen;
  Order.EstimatedMinutes := -1;
  Recalculate(Order);
  Order.BusinessDate := LocalBusinessDate;
  Order.Number := FRepository.NextNumber(Order.EstablishmentId, Order.BusinessDate);
  Order.OpenedBy := AActor.TerminalId;
  Order.OpenedAt := UtcNowText;
  Order.Version := 1;
  try
    FRepository.Insert(Order);
  except
    // ux_orders_open_card: outro tablet abriu a comanda deste cartão no mesmo instante.
    on E: EOrderConflict do
      if E.Message = 'table_occupied' then raise EOrderConflict.Create('attendance_changed') else raise;
  end;
  FTablet.Audit('tablet.orders.open', 'success', AActor, '', '');
  Result := Order.Id;
end;

function TOrderService.AddOrderItem(const ACaller: TCaller; const AEstablishmentId: string; const AId: string; const AProductId: string; const AQuantity: Integer; const ANote: string; const AOptions: TArray<TOptionSelection>; const ASizeId: string): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
  Menu: TArray<TMenuViewItem>;
  Item: TOrderItem;
  Children: TArray<TOrderItem>;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'orders.write', ACaller.RequestId, ACaller.Origin);
  try
    Order := LockOrder(Context, AId);
    if Order.Status <> osOpen then
      raise EOrderConflict.Create('order_not_open');
    if (AQuantity < 1) or (AQuantity > 9999) then
      raise EDomainValidation.Create('invalid_field:quantity');
    if Length(ANote) > 140 then
      raise EDomainValidation.Create('invalid_field:note');
    // O balcão usa o cardápio e os preços do salão; retirada e entrega, os do delivery (Fase 4).
    if TDeliveryRules.HasStages(Order.Channel) then
      Menu := FCatalog.MenuView(Context.Scope.CompanyId, Context.Scope.EstablishmentId, 'delivery', UtcNowText)
    else
      Menu := FCatalog.MenuView(Context.Scope.CompanyId, Context.Scope.EstablishmentId, 'salon', UtcNowText);
    Item := NewProductItem(Order, Menu, AProductId, AQuantity, ANote, ASizeId);
    Item.CreatedBy := Context.Identity.UserId;
    Item.Origin := 'staff';
    Children := PriceOptions(Order, Item, Menu, AOptions);
    InsertLine(Order, Item, Children);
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

function TOrderService.CancelOrder(const ACaller: TCaller; const AEstablishmentId: string; const AId: string; const AReason: string; const AExpectedVersion: Integer): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
  Item: TOrderItem;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'orders.write', ACaller.RequestId, ACaller.Origin);
  try
    Order := LockOrder(Context, AId);
    CheckVersion(Order, AExpectedVersion);
    if not (Order.Status in [osOpen, osClosing]) then
      raise EOrderConflict.Create('order_not_open');
    if Length(Order.Payments) > 0 then
      raise EOrderConflict.Create('order_has_payments');
    DemandNoCardPending(Order.Id);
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

function TOrderService.CancelOrderItem(const ACaller: TCaller; const AEstablishmentId: string; const AId: string; const AItemId: string; const AReason: string): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
  I, Index: Integer;
  WasSent: Boolean;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'orders.write', ACaller.RequestId, ACaller.Origin);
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
    if Order.Items[Index].ParentItemId <> '' then
      raise EOrderConflict.Create('cancel_parent_item');
    if Order.Items[Index].Status = isCancelled then
      raise EOrderConflict.Create('item_already_cancelled');
    // IT-07: item já enviado à produção exige permissão própria e motivo.
    if Order.Items[Index].Status = isSent then
    begin
      if Length(Trim(AReason)) < 3 then
        raise EDomainValidation.Create('required_field:reason');
      FAuthorizer.Demand(Context.Identity, 'orders.cancel_item', Context.Scope, False, ACaller.RequestId, ACaller.Origin);
    end;
    if Length(AReason) > 140 then
      raise EDomainValidation.Create('invalid_field:reason');
    WasSent := Order.Items[Index].Status = isSent;
    FRepository.CancelItem(Order.Id, Order.Items[Index].Id, Context.Identity.UserId, Trim(AReason), UtcNowText);
    if WasSent and (FProductionQueue <> nil) then
      FProductionQueue.ItemCancelled(Context.Scope.EstablishmentId, Order.Id, Order.Items[Index].Id,
        Context.Identity.UserId, Trim(AReason), UtcNowText);
    Order.Items[Index].Status := isCancelled;
    for I := 0 to High(Order.Items) do
      if Order.Items[I].ParentItemId = Order.Items[Index].Id then
        Order.Items[I].Status := isCancelled;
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

function TOrderService.ChangeOrderItemQuantity(const ACaller: TCaller; const AEstablishmentId: string; const AId: string; const AItemId: string; const AQuantity: Integer; const AExpectedVersion: Integer): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
  Item, Child: TOrderItem;
  Index, ChildIndex, I, OldQuantity, ChildQuantity: Integer;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'orders.write', ACaller.RequestId, ACaller.Origin);
  try
    Order := LockOrder(Context, AId);
    CheckVersion(Order, AExpectedVersion);
    if Order.Status <> osOpen then
      raise EOrderConflict.Create('order_not_open');
    if (AQuantity < 1) or (AQuantity > 9999) then
      raise EDomainValidation.Create('invalid_field:quantity');
    Index := -1;
    for I := 0 to High(Order.Items) do
      if Order.Items[I].Id = LowerCase(AItemId) then
        Index := I;
    if Index < 0 then
      raise ERecordNotFound.Create('not_found');
    Item := Order.Items[Index];
    if (Item.ParentItemId <> '') or (Item.Kind <> 'product') then
      raise EOrderConflict.Create('item_not_editable');
    if Item.Status = isCancelled then
      raise EOrderConflict.Create('item_already_cancelled');
    if Item.Status <> isPending then
      raise EOrderConflict.Create('item_already_sent');
    OldQuantity := Item.Quantity;
    if OldQuantity <= 0 then
      raise EOrderConflict.Create('item_not_editable');
    // A escolha de complemento é gravada por unidade do produto principal. Preserva-se a
    // identidade do item e dos filhos; a quantidade apenas acompanha a nova quantidade principal.
    for ChildIndex := 0 to High(Order.Items) do
      if (Order.Items[ChildIndex].ParentItemId = Item.Id) and
        (Order.Items[ChildIndex].Status <> isCancelled) then
      begin
        Child := Order.Items[ChildIndex];
        ChildQuantity := (Child.Quantity div OldQuantity) * AQuantity;
        if (ChildQuantity < 1) or (ChildQuantity > 9999) then
          raise EDomainValidation.Create('invalid_field:quantity');
        Child.Quantity := ChildQuantity;
        Child.TotalCents := Child.UnitPriceCents * ChildQuantity;
        Order.Items[ChildIndex] := Child;
        FRepository.UpdateItemQuantity(Order.Id, Child.Id, Child.Quantity, Child.TotalCents);
      end;
    Item.Quantity := AQuantity;
    Item.TotalCents := Item.UnitPriceCents * AQuantity;
    Order.Items[Index] := Item;
    FRepository.UpdateItemQuantity(Order.Id, Item.Id, Item.Quantity, Item.TotalCents);
    Recalculate(Order);
    Result := Finish(Context, Order, 'orders.item.quantity');
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TOrderService.ChangeOrderStage(const ACaller: TCaller; const AEstablishmentId: string; const AId: string; const AStage: string; const ACourierGiven: Boolean; const ACourierId: string): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
  Next: TOrderStage;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'orders.write', ACaller.RequestId, ACaller.Origin);
  try
    Order := LockOrder(Context, AId);
    if Order.Status = osCancelled then
      raise EOrderConflict.Create('order_cancelled');
    if not TDeliveryRules.HasStages(Order.Channel) then
      raise EOrderConflict.Create('stage_not_applicable');
    // A etapa só avança; a final não depende do pagamento (o entregador pode voltar com o dinheiro).
    try
      Next := TDeliveryRules.ParseStage(AStage);
      TDeliveryRules.CheckAdvance(Order.Channel, TDeliveryRules.ParseStage(Order.Stage), Next);
    except
      on E: EDeliveryRule do
        if E.Message.StartsWith('invalid_field') then
          raise EDomainValidation.Create(E.Message)
        else
          raise EOrderConflict.Create(E.Message);
    end;
    if ACourierGiven then
    begin
      if (ACourierId <> '') and (Order.Channel <> 'delivery') then
        raise EDomainValidation.Create('invalid_field:courier_id');
      Order.CourierId := UserReference(ACourierId, 'courier_id');
    end;
    AddStage(Order, Next, Context.Identity.UserId);
    Result := Finish(Context, Order, 'orders.stage');
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TOrderService.CloseOrder(const ACaller: TCaller; const AEstablishmentId: string; const AId: string; const ARequest: TCloseRequest; const AExpectedVersion: Integer): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
  Item: TOrderItem;
  HasItems: Boolean;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'orders.close', ACaller.RequestId, ACaller.Origin);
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
    // Fase E: produção cancelada e ainda cobrada exige decisão comercial explícita.
    if FRepository.ProductionPendingCount(Order.Id) > 0 then
      raise EOrderConflict.Create('commercial_pending');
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

function TOrderService.GetOrder(const ACaller: TCaller; const AEstablishmentId: string; const AId: string): TOrder;
var
  Context: TAccessContext;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'orders.read', ACaller.RequestId, ACaller.Origin);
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

function TOrderService.GetOrderProductOptions(const ACaller: TCaller; const AEstablishmentId: string; const AProductId: string): TArray<TOptionGroup>;
var Context: TAccessContext;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'orders.read', ACaller.RequestId, ACaller.Origin);
  try
    if not IsCanonicalId(LowerCase(AProductId)) or
      (FCatalog.ProductState(Context.Scope.CompanyId, LowerCase(AProductId)) <> rfActive) then
      raise ERecordNotFound.Create('not_found');
    Result := FRepository.OptionGroups(Context.Scope.CompanyId, LowerCase(AProductId));
    FWork.Commit;
  except
    on E: Exception do begin Fail(E); raise; end;
  end;
end;

function TOrderService.GetOrderTimeline(const ACaller: TCaller; const AEstablishmentId: string; const AId: string; const AIncludeFinancial: Boolean): TArray<TTimelineEntry>;
var
  Context: TAccessContext;
  Order: TOrder;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'orders.read', ACaller.RequestId, ACaller.Origin);
  try
    if not IsCanonicalId(LowerCase(AId)) or
      not FRepository.Find(Context.Scope.EstablishmentId, LowerCase(AId), False, Order) then
      raise ERecordNotFound.Create('not_found');
    if AIncludeFinancial then
      Context := FAuthorizer.Demand(Context.Identity, 'orders.close', Context.Scope, False, ACaller.RequestId, ACaller.Origin);
    Result := FRepository.Timeline(Context.Scope.EstablishmentId, Order.Id, AIncludeFinancial);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TOrderService.GetSalonBoard(const ACaller: TCaller; const AEstablishmentId: string; const ARoomId: string): TSalonBoard;
var
  Context: TAccessContext;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'floor.read', ACaller.RequestId, ACaller.Origin);
  try
    if (ARoomId <> '') and not IsCanonicalId(LowerCase(ARoomId)) then
      raise EDomainValidation.Create('invalid_field:room_id');
    Result := FRepository.SalonBoard(Context.Scope.EstablishmentId, LowerCase(ARoomId));
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TOrderService.GetTabletAttendance(const ACaller: TCaller; const ASecret: string;
  const ATabCode: string): TTabletAttendance;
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
    // Com cartões cadastrados a conta é de quem informa o código; sem código nada é mostrado.
    Result.TabCodeRequired := FRepository.TabCardsInUse(Actor.EstablishmentId);
    if Trim(ATabCode) <> '' then
      Id := CardOrderOf(Actor, ATabCode, False)
    else if Result.TabCodeRequired then
      Id := ''
    else
    begin
      // A comanda é aberta pelo funcionário (CM-01/CM-02) ou pelo garçom ao iniciar a sessão.
      Id := Actor.AttendanceId;
      if Id = '' then
        Id := FRepository.CurrentTableOrder(Actor.EstablishmentId, Actor.TableId);
    end;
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

function TOrderService.GetTabletSubmission(const ACaller: TCaller; const ASecret: string; const AKey: string): TTabletSubmission;
var
  Actor: TTabletActor;
  Row: TTabletSubmissionRow;
  Order: TOrder;
begin
  Actor := StartTablet(ASecret);
  try
    if not TTerminalRules.ValidIdempotencyKey(AKey) or not FRepository.FindSubmission(Actor.TerminalId, AKey, Row) or
      not FRepository.Find(Actor.EstablishmentId, Row.OrderId, True, Order) then
      raise ERecordNotFound.Create('not_found');
    Result := SubmissionResult(Order, Row);
    Result.Replayed := True;
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TOrderService.ListOrders(const ACaller: TCaller; const AEstablishmentId: string; const AStatus: string; const AChannel: string; const ATableId: string; const ALimit: Integer): TArray<TOrder>;
begin
  Start(ACaller.Token, AEstablishmentId, 'orders.read', ACaller.RequestId, ACaller.Origin);
  try
    if (AStatus <> '') and (AStatus <> 'active') then
      TOrderRules.ParseStatus(AStatus);
    if (AChannel <> '') and not TDeliveryRules.ValidChannel(AChannel) then
      raise EDomainValidation.Create('invalid_field:channel');
    if (ATableId <> '') and not IsCanonicalId(LowerCase(ATableId)) then
      raise EDomainValidation.Create('invalid_field:table_id');
    if (ALimit < 1) or (ALimit > 500) then
      raise EDomainValidation.Create('invalid_field:limit');
    Result := FRepository.List(LowerCase(AEstablishmentId), AStatus, AChannel, LowerCase(ATableId), ALimit);
    FWork.Commit;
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

function TOrderService.OpenOrder(const ACaller: TCaller; const AEstablishmentId: string; const AChannel: string; const ATableId: string; const APeople: Integer; const ADetails: TOrderDetails): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'orders.write', ACaller.RequestId, ACaller.Origin);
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

function TOrderService.PayOrder(const ACaller: TCaller; const AEstablishmentId: string; const AId: string; const ARequest: TPaymentRequest): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
  Existing: TOrderPayment;
  Session, PaymentId: string;
  Reserved: Int64;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'payments.write', ACaller.RequestId, ACaller.Origin);
  try
    Order := LockOrder(Context, AId);
    if (Length(ARequest.IdempotencyKey) < 8) or (Length(ARequest.IdempotencyKey) > 64) or
      ARequest.IdempotencyKey.StartsWith('card:') then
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
    Session := FRepository.LockOpenCashSession(Order.EstablishmentId, Context.Identity.UserId);
    if Session = '' then
      raise EOrderConflict.Create('cash_not_open');
    if FRepository.ManualCardBlocked(Order.EstablishmentId, LowerCase(ARequest.PaymentMethodId)) then
      raise EOrderConflict.Create('card_manual_blocked');
    // Saldo com cobrança aguardando na maquininha não é recebido por fora.
    Reserved := FRepository.ReservedCardCents(Order.Id);
    if (Reserved > 0) and (ARequest.AmountCents > Order.BalanceCents - Reserved) then
      raise EOrderConflict.Create('card_payment_pending');
    Settle(Context, Order, ARequest, Session, PaymentId);
    Result := Finish(Context, Order, 'payments.register');
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

procedure TOrderService.Settle(const AContext: TAccessContext; var AOrder: TOrder; const ARequest: TPaymentRequest;
  const ACashSessionId: string; out APaymentId: string);
var
  Payment: TOrderPayment;
  Method: TPaymentMethodInfo;
  ChangeMethod: string;
  Customer: TCustomerAccountInfo;
  Entry: TLedgerEntry;
  ItemsCents: Int64;
begin
  Payment := Default(TOrderPayment);
  if Length(ARequest.Reference) > 60 then
    raise EDomainValidation.Create('invalid_field:reference');
  if Length(ARequest.Note) > 140 then
    raise EDomainValidation.Create('invalid_field:note');
  // Fase 2: forma cadastrada da empresa, ativa; a referência (NSU, nº do cheque) pode ser exigida.
  if not IsCanonicalId(LowerCase(ARequest.PaymentMethodId)) or
    not FRepository.FindPaymentMethod(AOrder.CompanyId, LowerCase(ARequest.PaymentMethodId), Method) then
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
      not FRepository.LockCustomer(AOrder.CompanyId, LowerCase(ARequest.CustomerId), Customer) then
      raise EDomainValidation.Create('invalid_reference:customer_id');
    if not Customer.Active then
      raise EDomainValidation.Create('customer_inactive');
  end
  else if ARequest.CustomerId <> '' then
    raise EDomainValidation.Create('invalid_field:customer_id');
  Payment.Id := LowerCase(TGUID.NewGuid.ToString.Substring(1, 36));
  APaymentId := Payment.Id;
  // Fase 7: pagamento por item. O valor continua sendo o informado (pode ter gorjeta ou ser parcial);
  // os itens ficam registrados e não podem ser quitados duas vezes.
  if Length(ARequest.Items) > 0 then
    Payment.Items := PriceItems(AOrder, ARequest.Items, ItemsCents);
  Payment.PaymentMethodId := Method.Id;
  Payment.MethodCode := Method.Code;
  Payment.MethodDescription := Method.Description;
  Payment.FiscalCode := Method.FiscalCode;
  Payment.AmountCents := ARequest.AmountCents;
  try
    Payment.ChangeCents := TOrderRules.Change(AOrder.BalanceCents, ARequest.AmountCents, Method.AllowsChange);
  except
    on E: EOrderRule do
      raise EDomainValidation.Create(E.Message);
  end;
  Payment.Reference := Trim(ARequest.Reference);
  Payment.Note := Trim(ARequest.Note);
  Payment.IdempotencyKey := ARequest.IdempotencyKey;
  Payment.CreatedBy := AContext.Identity.UserId;
  Payment.CustomerId := Customer.Id;
  ChangeMethod := '';
  if Payment.ChangeCents > 0 then
  begin
    ChangeMethod := FRepository.CashMethodId(AOrder.CompanyId);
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
  Payment.CashSessionId := ACashSessionId;
  FRepository.InsertPayment(AOrder.Id, Payment, ChangeMethod);
  if Method.OnAccount then
  begin
    Entry.Id := LowerCase(TGUID.NewGuid.ToString.Substring(1, 36));
    Entry.CompanyId := AOrder.CompanyId;
    Entry.CustomerId := Customer.Id;
    Entry.EstablishmentId := AOrder.EstablishmentId;
    Entry.Kind := lkDebit;
    Entry.AmountCents := Payment.AmountCents;
    Entry.OrderId := AOrder.Id;
    Entry.PaymentId := Payment.Id;
    Entry.CashSessionId := Payment.CashSessionId;
    Entry.Note := Payment.Note;
    Entry.CreatedBy := Payment.CreatedBy;
    FRepository.InsertLedgerEntry(Entry);
  end;
  AOrder.PaidCents := AOrder.PaidCents + Payment.AmountCents;
  AOrder.ChangeCents := AOrder.ChangeCents + Payment.ChangeCents;
  if AOrder.BalanceCents <= 0 then
  begin
    AOrder.Status := osPaid;
    AOrder.PaidAt := UtcNowText;
    // Fase 4: "finalizar ao pagar" leva a retirada ou entrega à etapa final.
    if AOrder.FinishOnPayment and TDeliveryRules.HasStages(AOrder.Channel) and
      (AOrder.Stage <> TDeliveryRules.StageText(TDeliveryRules.FinalStage(AOrder.Channel))) then
      AddStage(AOrder, TDeliveryRules.FinalStage(AOrder.Channel), AContext.Identity.UserId);
    // ST04: baixa de estoque uma única vez, na transição para pago e na mesma transação.
    // O cancelamento financeiro posterior NÃO devolve o produto consumido (invariante do
    // domínio: o insumo já saiu; devolução exige comando explícito de estoque).
    ConsumeStock(AContext, AOrder);
  end;
end;

function TOrderService.FindCardMethod(const ACompanyId, AId: string; out AMethod: TPaymentMethodInfo): Boolean;
begin
  Result := FRepository.FindPaymentMethod(ACompanyId, AId, AMethod);
end;

function TOrderService.OpenCashSession(const AContext: TAccessContext): string;
begin
  Result := FRepository.LockOpenCashSession(AContext.Scope.EstablishmentId, AContext.Identity.UserId);
end;

function TOrderService.CheckCardPayment(const AContext: TAccessContext; const AOrderId: string;
  const ARequest: TPaymentRequest; out ACashSessionId: string): TOrder;
var
  Method: TPaymentMethodInfo;
  ItemsCents: Int64;
begin
  Result := LockOrder(AContext, AOrderId);
  if Result.Status <> osClosing then
    raise EOrderConflict.Create('order_not_closing');
  ACashSessionId := OpenCashSession(AContext);
  if ACashSessionId = '' then
    raise EOrderConflict.Create('cash_not_open');
  if Length(ARequest.Note) > 140 then
    raise EDomainValidation.Create('invalid_field:note');
  if not IsCanonicalId(LowerCase(ARequest.PaymentMethodId)) or
    not FRepository.FindPaymentMethod(Result.CompanyId, LowerCase(ARequest.PaymentMethodId), Method) then
    raise EDomainValidation.Create('invalid_reference:payment_method_id');
  if not Method.Active or Method.OnAccount then
    raise EDomainValidation.Create('payment_method_inactive');
  if ARequest.AmountCents <= 0 then
    raise EDomainValidation.Create('invalid_field:amount_cents');
  // A maquininha não dá troco: o valor, somado ao que já está sendo cobrado, cabe no saldo.
  if ARequest.AmountCents > Result.BalanceCents - FRepository.ReservedCardCents(Result.Id) then
    raise EOrderConflict.Create('card_amount_exceeds_balance');
  if Length(ARequest.Items) > 0 then
    PriceItems(Result, ARequest.Items, ItemsCents);
end;

function TOrderService.RecordCardPayment(const AContext: TAccessContext; const AOrderId: string;
  const ARequest: TPaymentRequest; const ACashSessionId: string): string;
var
  Order: TOrder;
  Existing: TOrderPayment;
begin
  Order := LockOrder(AContext, AOrderId);
  for Existing in Order.Payments do
    if Existing.IdempotencyKey = ARequest.IdempotencyKey then
      Exit(Existing.Id);
  if Order.Status <> osClosing then
    raise EOrderConflict.Create('order_not_closing');
  if (ACashSessionId = '') or not FRepository.LockCashSession(ACashSessionId) then
    raise EOrderConflict.Create('cash_not_open');
  if ARequest.AmountCents > Order.BalanceCents then
    raise EOrderConflict.Create('card_amount_exceeds_balance');
  Settle(AContext, Order, ARequest, ACashSessionId, Result);
  Store(AContext, Order, 'payments.register');
end;

// Caixa que recebe a saída do estorno: o do recebimento, se ainda aberto; senão o informado.
function TOrderService.ReversalSession(const AOrder: TOrder; const APayment: TOrderPayment;
  const AFallback: string): string;
begin
  if (AOrder.Status = osPaid) and (AOrder.TableId <> '') and
    (FRepository.CurrentTableOrder(AOrder.EstablishmentId, AOrder.TableId) <> '') then
    raise EOrderConflict.Create('card_refund_table_busy');
  if (APayment.CashSessionId <> '') and FRepository.LockCashSession(APayment.CashSessionId) then
    Exit(APayment.CashSessionId);
  if (AFallback <> '') and FRepository.LockCashSession(AFallback) then
    Exit(AFallback);
  raise EOrderConflict.Create('cash_not_open');
end;

function TOrderService.CheckCardReversal(const AContext: TAccessContext; const AOrderId,
  APaymentId: string): string;
var
  Order: TOrder;
  Payment: TOrderPayment;
begin
  Order := LockOrder(AContext, AOrderId);
  for Payment in Order.Payments do
    if Payment.Id = APaymentId then
      Exit(ReversalSession(Order, Payment, OpenCashSession(AContext)));
  Result := '';
end;

procedure TOrderService.ReverseCardPayment(const AContext: TAccessContext; const AOrderId, APaymentId,
  ACashSessionId: string);
var
  Order: TOrder;
  Payment: TOrderPayment;
begin
  Order := LockOrder(AContext, AOrderId);
  // Já estornado não aparece mais entre os recebimentos: repetir não faz nada.
  for Payment in Order.Payments do
    if Payment.Id = APaymentId then
    begin
      FRepository.ReversePayment(Order.Id, Payment, ReversalSession(Order, Payment, ACashSessionId),
        AContext.Identity.UserId);
      Order.PaidCents := Order.PaidCents - Payment.AmountCents;
      Order.ChangeCents := Order.ChangeCents - Payment.ChangeCents;
      if Order.Status = osPaid then
      begin
        Order.Status := osClosing;
        Order.PaidAt := '';
      end;
      Store(AContext, Order, 'payments.refund');
      Exit;
    end;
end;

procedure TOrderService.Store(const AContext: TAccessContext; var AOrder: TOrder; const AAction: string);
begin
  Inc(AOrder.Version);
  FRepository.Update(AOrder);
  FRecords.Audit(AAction, AOrder.Id, AContext);
end;

procedure TOrderService.DemandNoCardPending(const AOrderId: string);
begin
  if FRepository.ReservedCardCents(AOrderId) > 0 then
    raise EOrderConflict.Create('card_payment_pending');
end;

function TOrderService.ReopenOrder(const ACaller: TCaller; const AEstablishmentId: string; const AId: string; const AExpectedVersion: Integer): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'orders.reopen', ACaller.RequestId, ACaller.Origin);
  try
    Order := LockOrder(Context, AId);
    CheckVersion(Order, AExpectedVersion);
    if Order.Status <> osClosing then
      raise EOrderConflict.Create('order_not_closing');
    if Length(Order.Payments) > 0 then
      raise EOrderConflict.Create('order_has_payments');
    DemandNoCardPending(Order.Id);
    Order.Status := osOpen;
    Order.ServiceFeeBps := FRepository.ServiceFeeBps(Order.EstablishmentId);
    if Order.Channel <> 'salon' then
      Order.ServiceFeeBps := 0; // taxa de serviço só no salão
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

function TOrderService.ResolveOrderProductionPending(const ACaller: TCaller; const AEstablishmentId: string; const AId: string; const AProductionItemId: string; const ADecision: string; const AReason: string; const AExpectedVersion: Integer): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
  OrderItemId: string;
  I, Index: Integer;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'orders.cancel_item', ACaller.RequestId, ACaller.Origin);
  try
    Order := LockOrder(Context, AId);
    CheckVersion(Order, AExpectedVersion);
    if Order.Status <> osOpen then
      raise EOrderConflict.Create('order_not_open');
    if (ADecision <> 'cancel') and (ADecision <> 'keep_charge') then
      raise EDomainValidation.Create('invalid_field:decision');
    if Length(Trim(AReason)) < 3 then
      raise EDomainValidation.Create('required_field:reason');
    if Length(AReason) > 140 then
      raise EDomainValidation.Create('invalid_field:reason');
    if not IsCanonicalId(LowerCase(AProductionItemId)) or
      not FRepository.FindProductionPending(Order.Id, LowerCase(AProductionItemId), OrderItemId) then
      raise EOrderConflict.Create('commercial_pending_not_found');
    Index := -1;
    for I := 0 to High(Order.Items) do
      if Order.Items[I].Id = OrderItemId then
      begin
        Index := I;
        Break;
      end;
    if Index < 0 then
      raise ERecordNotFound.Create('not_found');
    if ADecision = 'cancel' then
    begin
      if Order.Status <> osOpen then
        raise EOrderConflict.Create('order_not_open');
      // Item comercial já cancelado (ex.: garçom cancelou a linha antes da regularização): a
      // pendência só precisa ser encerrada; falhar aqui deixava a comanda presa (chamado #13).
      if Order.Items[Index].Status <> isCancelled then
      begin
        FRepository.CancelItem(Order.Id, Order.Items[Index].Id, Context.Identity.UserId, Trim(AReason), UtcNowText);
        Order.Items[Index].Status := isCancelled;
        for I := 0 to High(Order.Items) do
          if Order.Items[I].ParentItemId = Order.Items[Index].Id then
            Order.Items[I].Status := isCancelled;
      end;
    end;
    FRepository.ResolveProductionPending(Order.Id, OrderItemId, LowerCase(AProductionItemId), ADecision,
      Context.Identity.UserId, Trim(AReason), UtcNowText);
    Recalculate(Order);
    Result := Finish(Context, Order, 'orders.production.regularize');
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TOrderService.SendOrder(const ACaller: TCaller; const AEstablishmentId: string; const AId: string): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
  Item: TOrderItem;
  Pending: TArray<string>;
  SentAt: string;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'orders.write', ACaller.RequestId, ACaller.Origin);
  try
    Order := LockOrder(Context, AId);
    if Order.Status <> osOpen then
      raise EOrderConflict.Create('order_not_open');
    Pending := nil;
    for Item in Order.Items do
      if (Item.Kind = 'product') and (Item.Status = isPending) then
        Pending := Pending + [Item.Id];
    SentAt := UtcNowText;
    if FRepository.MarkSent(Order.Id, SentAt) = 0 then
      raise EOrderConflict.Create('nothing_to_send');
    // Fase D: produção criada antes da impressão; a fila de produção não depende da impressora.
    if (FProductionQueue <> nil) and (Length(Pending) > 0) then
      FProductionQueue.OrderSent(ProductionSources(Order, Pending, SentAt), Context.Identity.UserId, '');
    // Fase 6: comanda de produção por setor (só com setor ativo na filial).
    if (FPrintQueue <> nil) and (Length(Pending) > 0) then
      FPrintQueue.OrderSent(Order, Pending, Context.Identity.UserId);
    Result := Finish(Context, Order, 'orders.send');
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TOrderService.SplitOrder(const ACaller: TCaller; const AEstablishmentId: string; const AId: string; const AParts: Integer; const AItems: TArray<TPaymentItem>): TSplitResult;
var
  Context: TAccessContext;
  Order: TOrder;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'orders.read', ACaller.RequestId, ACaller.Origin);
  try
    Order := Load(Context, AId);
    if Order.Status = osCancelled then
      raise EOrderConflict.Create('order_cancelled');
    Result := Default(TSplitResult);
    Result.Parts := AParts;
    Result.TotalCents := Order.TotalCents;
    Result.BalanceCents := Order.BalanceCents;
    if AParts <> 0 then
      try
        Result.TotalParts := TOrderRules.Split(Order.TotalCents, AParts);
        Result.BalanceParts := TOrderRules.Split(Order.BalanceCents, AParts);
      except
        on E: EOrderRule do
          raise EDomainValidation.Create(E.Message);
      end;
    if Length(AItems) > 0 then
    begin
      Result.Items := PriceItems(Order, AItems, Result.ItemsCents);
      Result.SuggestedCents := TOrderRules.ItemsShare(Result.ItemsCents, Order.SubtotalCents, Order.TotalCents,
        Order.BalanceCents);
    end;
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TOrderService.SubmitTabletOrder(const ACaller: TCaller; const ASecret: string; const ARequest: TTabletSubmissionRequest): TTabletSubmission;
var
  Actor: TTabletActor;
  Order: TOrder;
  Row: TTabletSubmissionRow;
  Scope: TRecordScope;
  Menu: TArray<TMenuViewItem>;
  Items: TArray<TOrderItem>;
  Children: TArray<TArray<TOrderItem>>;
  Changes: TArray<TTabletPriceChange>;
  Change: TTabletPriceChange;
  Line: TTabletLine;
  Child: TOrderItem;
  MainIds: TArray<string>;
  Hash, AttendanceId, Now, TabCode: string;
  I: Integer;
  LineTotal, Total: Int64;
begin
  // Formato antes da transação (o controlador já recusou campos desconhecidos e valores do cliente).
  if not TTerminalRules.ValidIdempotencyKey(ARequest.IdempotencyKey) then
    raise EDomainValidation.Create('invalid_field:idempotency_key');
  // '' = o tablet não viu comanda aberta: com autoatendimento, o envio abre a mesa.
  AttendanceId := LowerCase(ARequest.AttendanceId);
  if (AttendanceId <> '') and not IsCanonicalId(AttendanceId) then
    raise EDomainValidation.Create('invalid_field:attendance_id');
  if (Length(ARequest.Lines) < 1) or (Length(ARequest.Lines) > TabletMaxLines) then
    raise EDomainValidation.Create('invalid_field:items');
  for I := 0 to High(ARequest.Lines) do
  begin
    Line := ARequest.Lines[I];
    if (Line.Quantity < 1) or (Line.Quantity > TabletMaxQuantity) then
      raise ETabletLineRejected.Create('invalid_field:quantity', I);
    if Length(Line.Note) > 140 then
      raise ETabletLineRejected.Create('invalid_field:note', I);
    if Line.ExpectedTotalCents < 0 then
      raise ETabletLineRejected.Create('invalid_field:expected_total_cents', I);
  end;
  // Cartão-comanda: a comanda vem do código digitado, não da sessão do tablet.
  TabCode := Trim(ARequest.TabCode);
  if (TabCode <> '') and ((AttendanceId <> '') or (TTabCardRules.Key(TabCode) = '') or
    (Length(TabCode) > TTabCardRules.MaxCodeLength * 2)) then
    raise EDomainValidation.Create('invalid_field:tab_code');
  if TabCode <> '' then
    Hash := TTerminalRules.SubmissionHash('card:' + TTabCardRules.Key(TabCode), ARequest.Lines)
  else
    Hash := TTerminalRules.SubmissionHash(AttendanceId, ARequest.Lines);
  Actor := StartTablet(ASecret);
  try
    // A comanda fica travada até o commit: lançamentos e fechamento do Desktop e outro envio do
    // tablet esperam. O segundo toque no botão (ou o reenvio após timeout) encontra a submissão.
    if (AttendanceId <> '') and not FRepository.Lock(Actor.EstablishmentId, AttendanceId) then
      raise EOrderConflict.Create('attendance_changed');
    if FRepository.FindSubmission(Actor.TerminalId, ARequest.IdempotencyKey, Row) then
    begin
      if (Row.ContentHash <> Hash) or ((AttendanceId <> '') and (Row.OrderId <> AttendanceId)) then
        raise EOrderConflict.Create('idempotency_key_reused');
      if not FRepository.Find(Actor.EstablishmentId, Row.OrderId, True, Order) then
        raise ERecordNotFound.Create('not_found');
      Result := SubmissionResult(Order, Row);
      Result.Replayed := True;
      FWork.Commit;
      Exit;
    end;
    // Fase 9.7: terminal sem mesa (nenhuma sessão iniciada pelo garçom) não abre comanda.
    if Actor.TableId = '' then
      raise EOrderConflict.Create('attendance_required');
    if TabCode <> '' then
    begin
      AttendanceId := CardOrderOf(Actor, TabCode, True);
      if not FRepository.Lock(Actor.EstablishmentId, AttendanceId) then
        raise EOrderConflict.Create('attendance_changed');
    end
    else
    begin
      // Filial com cartões: sem o código não há comanda (o tablet pergunta ao confirmar).
      if FRepository.TabCardsInUse(Actor.EstablishmentId) then
        raise EDomainValidation.Create('required_field:tab_code');
      if AttendanceId = '' then
        AttendanceId := OpenTabletOrder(Actor);
    end;
    // Só a comanda de salão da mesa do terminal (id de outra mesa, filial ou atendimento anterior
    // transferido não vale); com cartão a comanda segue o cartão e vem para a mesa do tablet.
    // Encerrada (em fechamento, paga, cancelada): nada é incluído.
    if not FRepository.Find(Actor.EstablishmentId, AttendanceId, True, Order) or (Order.Channel <> 'salon') or
      ((TabCode = '') and (Order.TableId <> Actor.TableId)) then
      raise EOrderConflict.Create('attendance_changed');
    if Order.Status <> osOpen then
      raise EOrderConflict.Create('attendance_closed');
    if Order.TableId <> Actor.TableId then
    begin
      Order.TableId := Actor.TableId;
      FTablet.Audit('tablet.orders.move', 'success', Actor, ACaller.RequestId, ACaller.Origin);
    end;
    Scope.CompanyId := Actor.CompanyId;
    Scope.EstablishmentId := Actor.EstablishmentId;
    Now := UtcNowText;
    Menu := FCatalog.MenuView(Scope.CompanyId, Scope.EstablishmentId, 'salon', Now);
    Row := Default(TTabletSubmissionRow);
    Row.Id := LowerCase(TGUID.NewGuid.ToString.Substring(1, 36));
    SetLength(Items, Length(ARequest.Lines));
    SetLength(Children, Length(ARequest.Lines));
    Changes := nil;
    Total := 0;
    // Primeiro calcula todas as linhas com as regras do Desktop; nada é gravado se uma falhar.
    for I := 0 to High(ARequest.Lines) do
    begin
      Line := ARequest.Lines[I];
      try
        Items[I] := NewProductItem(Order, Menu, Line.ProductId, Line.Quantity, Line.Note, Line.SizeId);
        Items[I].CreatedBy := Actor.TerminalId;
        Items[I].Origin := 'tablet';
        Items[I].SubmissionId := Row.Id;
        Children[I] := PriceOptions(Order, Items[I], Menu, Line.Options);
      except
        on E: EDomainValidation do
          raise ETabletLineRejected.Create(E.Message, I);
      end;
      LineTotal := Items[I].TotalCents;
      for Child in Children[I] do
        Inc(LineTotal, Child.TotalCents);
      Inc(Total, LineTotal);
      // O valor do cliente só é comparado: preço diferente do vigente pede nova confirmação.
      if LineTotal <> Line.ExpectedTotalCents then
      begin
        Change.Index := I;
        Change.ExpectedTotalCents := Line.ExpectedTotalCents;
        Change.TotalCents := LineTotal;
        Change.UnitPriceCents := Items[I].UnitPriceCents;
        Changes := Changes + [Change];
      end;
    end;
    if Length(Changes) > 0 then
    begin
      FWork.Rollback;
      Result := Default(TTabletSubmission);
      Result.AttendanceId := Order.Id;
      Result.IdempotencyKey := ARequest.IdempotencyKey;
      Result.PriceChanges := Changes;
      Exit;
    end;
    Row.CompanyId := Actor.CompanyId;
    Row.EstablishmentId := Actor.EstablishmentId;
    Row.TerminalId := Actor.TerminalId;
    Row.OrderId := Order.Id;
    Row.IdempotencyKey := ARequest.IdempotencyKey;
    Row.ContentHash := Hash;
    Row.ItemCount := Length(Items);
    Row.TotalCents := Total;
    Row.CreatedAt := Now;
    FRepository.InsertSubmission(Row);
    MainIds := nil;
    for I := 0 to High(Items) do
    begin
      InsertLine(Order, Items[I], Children[I]);
      MainIds := MainIds + [Items[I].Id];
    end;
    // Como o Send do Desktop, mas só com os itens deste envio (pendentes do garçom não saem).
    FRepository.MarkSubmissionSent(Order.Id, Row.Id, Now);
    for I := 0 to High(Order.Items) do
      if Order.Items[I].SubmissionId = Row.Id then
      begin
        Order.Items[I].Status := isSent;
        Order.Items[I].SentAt := Now;
      end;
    Recalculate(Order);
    Inc(Order.Version);
    FRepository.Update(Order);
    // Fase D: produção criada na mesma transação, independente da impressão.
    if FProductionQueue <> nil then
      FProductionQueue.OrderSent(ProductionSources(Order, MainIds, Now), '', Actor.TerminalId);
    // Comanda de produção por setor na mesma transação: reenvio não imprime de novo.
    if FPrintQueue <> nil then
      FPrintQueue.OrderSent(Order, MainIds, '', Actor.TerminalId);
    FTablet.Audit('tablet.orders.submit', 'success', Actor, ACaller.RequestId, ACaller.Origin);
    // Recarrega pelo id do envio (Order é parâmetro out de Find: não passar Order.Id).
    if not FRepository.Find(Actor.EstablishmentId, Row.OrderId, True, Order) then
      raise ERecordNotFound.Create('not_found');
    Result := SubmissionResult(Order, Row);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TOrderService.TransferOrder(const ACaller: TCaller; const AEstablishmentId: string; const AId: string; const ATableId: string; const AExpectedVersion: Integer): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'orders.write', ACaller.RequestId, ACaller.Origin);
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

function TOrderService.MergeOrders(const ACaller: TCaller; const AEstablishmentId, ATargetId, ASourceId, AReason: string;
  const ATargetVersion, ASourceVersion: Integer): TOrder;
var
  Context: TAccessContext;
  Target, Source: TOrder;
  Reason, At, TargetId, SourceId: string;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'orders.write', ACaller.RequestId, ACaller.Origin);
  try
    Reason := Trim(AReason);
    if (Length(Reason) < 3) or (Length(Reason) > 140) then
      raise EDomainValidation.Create('required_field:reason');
    TargetId := LowerCase(ATargetId);
    SourceId := LowerCase(ASourceId);
    if TargetId = SourceId then
      raise EDomainValidation.Create('invalid_field:source_order_id');
    // Trava em ordem fixa de id: duas uniões cruzadas não se bloqueiam uma à outra.
    if TargetId < SourceId then
    begin
      Target := LockOrder(Context, TargetId);
      Source := LockOrder(Context, SourceId);
    end
    else
    begin
      Source := LockOrder(Context, SourceId);
      Target := LockOrder(Context, TargetId);
    end;
    CheckVersion(Target, ATargetVersion);
    CheckVersion(Source, ASourceVersion);
    if (Target.Status <> osOpen) or (Source.Status <> osOpen) or (Target.Channel <> 'salon') or
      (Source.Channel <> 'salon') then
      raise EOrderConflict.Create('order_not_open');
    // A origem some como comanda: nada pago nem desconto pode ficar para trás.
    if Length(Source.Payments) > 0 then
      raise EOrderConflict.Create('order_has_payments');
    if Source.DiscountCents > 0 then
      raise EOrderConflict.Create('order_has_discount');
    DemandNoCardPending(Source.Id);
    At := UtcNowText;
    FRepository.MoveItems(Target.EstablishmentId, SourceId, TargetId, 'merge', Reason, Context.Identity.UserId, At, nil);
    FRepository.MergeSideRecords(SourceId, TargetId, At);
    if not FRepository.Find(Context.Scope.EstablishmentId, TargetId, True, Target) then
      raise ERecordNotFound.Create('not_found');
    if not FRepository.Find(Context.Scope.EstablishmentId, SourceId, True, Source) then
      raise ERecordNotFound.Create('not_found');
    Recalculate(Target);
    Recalculate(Source);
    // Encerrada sem cobrança: o código do cartão volta a ficar livre (o índice só vale para aberta/fechando).
    Source.Status := osCancelled;
    Source.CancelReason := Copy('Unida à comanda ' + IntToStr(Target.Number) + ': ' + Reason, 1, 140);
    Source.ClosedBy := Context.Identity.UserId;
    Source.ClosedAt := At;
    Store(Context, Source, 'orders.merge_source');
    Result := Finish(Context, Target, 'orders.merge');
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TOrderService.MoveOrderItems(const ACaller: TCaller; const AEstablishmentId, ASourceId, ATargetId,
  AReason: string; const AItemIds: TArray<string>; const ASourceVersion, ATargetVersion: Integer): TOrderMoveResult;
var
  Context: TAccessContext;
  Source, Target: TOrder;
  Reason, At, SourceId, TargetId, Wanted: string;
  Ids: TArray<string>;
  Item: TOrderItem;
  Found: Boolean;
  I, J: Integer;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'orders.write', ACaller.RequestId, ACaller.Origin);
  try
    Reason := Trim(AReason);
    if (Length(Reason) < 3) or (Length(Reason) > 140) then
      raise EDomainValidation.Create('required_field:reason');
    SourceId := LowerCase(ASourceId);
    TargetId := LowerCase(ATargetId);
    if SourceId = TargetId then
      raise EDomainValidation.Create('invalid_field:to_order_id');
    if (Length(AItemIds) < 1) or (Length(AItemIds) > 100) then
      raise EDomainValidation.Create('invalid_field:item_ids');
    SetLength(Ids, Length(AItemIds));
    for I := 0 to High(AItemIds) do
    begin
      Ids[I] := LowerCase(AItemIds[I]);
      if not IsCanonicalId(Ids[I]) then
        raise EDomainValidation.Create('invalid_field:item_ids');
      for J := 0 to I - 1 do
        if Ids[J] = Ids[I] then
          raise EDomainValidation.Create('invalid_field:item_ids');
    end;
    if SourceId < TargetId then
    begin
      Source := LockOrder(Context, SourceId);
      Target := LockOrder(Context, TargetId);
    end
    else
    begin
      Target := LockOrder(Context, TargetId);
      Source := LockOrder(Context, SourceId);
    end;
    CheckVersion(Source, ASourceVersion);
    CheckVersion(Target, ATargetVersion);
    if (Source.Status <> osOpen) or (Target.Status <> osOpen) or (Source.Channel <> 'salon') or
      (Target.Channel <> 'salon') then
      raise EOrderConflict.Create('order_not_open');
    // Só itens principais da origem, ainda não cancelados nem pagos (pagamento por item já os quitou).
    for Wanted in Ids do
    begin
      Found := False;
      for Item in Source.Items do
        if Item.Id = Wanted then
        begin
          if Item.ParentItemId <> '' then
            raise EDomainValidation.Create('invalid_reference:item_ids');
          if Item.Status = isCancelled then
            raise EOrderConflict.Create('item_cancelled');
          if Item.PaidQuantity > 0 then
            raise EOrderConflict.Create('item_paid');
          Found := True;
          Break;
        end;
      if not Found then
        raise EDomainValidation.Create('invalid_reference:item_ids');
    end;
    At := UtcNowText;
    FRepository.MoveItems(Source.EstablishmentId, SourceId, TargetId, 'move', Reason, Context.Identity.UserId, At, Ids);
    if not FRepository.Find(Context.Scope.EstablishmentId, SourceId, True, Source) then
      raise ERecordNotFound.Create('not_found');
    if not FRepository.Find(Context.Scope.EstablishmentId, TargetId, True, Target) then
      raise ERecordNotFound.Create('not_found');
    Recalculate(Source);
    Recalculate(Target);
    Store(Context, Source, 'orders.move_items');
    Store(Context, Target, 'orders.move_items');
    if not FRepository.Find(Context.Scope.EstablishmentId, SourceId, True, Result.Source) then
      raise ERecordNotFound.Create('not_found');
    if not FRepository.Find(Context.Scope.EstablishmentId, TargetId, True, Result.Target) then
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

function TOrderService.UpdateOrderDetails(const ACaller: TCaller; const AEstablishmentId: string; const AId: string; const ADetails: TOrderDetails; const AExpectedVersion: Integer): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
begin
  Context := Start(ACaller.Token, AEstablishmentId, 'orders.write', ACaller.RequestId, ACaller.Origin);
  try
    Order := LockOrder(Context, AId);
    CheckVersion(Order, AExpectedVersion);
    // A taxa de entrega muda o total: só com a comanda aberta (antes do fechamento).
    if Order.Status <> osOpen then
      raise EOrderConflict.Create('order_not_open');
    ApplyDetails(Order, ADetails);
    Recalculate(Order);
    Result := Finish(Context, Order, 'orders.details');
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

end.
