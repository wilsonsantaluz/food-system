unit RhemAliceFood.Application.Orders.UseCase;

// Estado e passos comuns dos casos de uso (Orders).

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.SelfService.TerminalRules, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.Customers.Account, RhemAliceFood.Domain.Orders.DeliveryRules,
  RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Orders.Ports;

function ProductionSources(const AOrder: TOrder; const AItemIds: TArray<string>;
  const ASentAt: string): TArray<TProductionSource>;

type
  TOrderUseCase = class
  protected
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
    procedure Fail(const E: Exception);
    function LockOrder(const AContext: TAccessContext; const AId: string): TOrder;
    function Load(const AContext: TAccessContext; const AId: string): TOrder;
    procedure CheckVersion(const AOrder: TOrder; const AExpected: Integer);
    procedure Recalculate(var AOrder: TOrder);
    // Item do cardápio vigente com preço congelado (IT-01..03) e as escolhas de complementos/perguntas
    // (C4): devolve os adicionais/inclusos e ajusta o preço do item (média de sabores). Não grava.
    function NewProductItem(const AOrder: TOrder; const AMenu: TArray<TMenuViewItem>; const AProductId: string;
      const AQuantity: Integer; const ANote: string): TOrderItem;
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
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IOrderRepository;
      const ARecords: IScopeDirectory; const ACatalog: ICatalogViews; const AAuthorizer: IAuthorizer; const ASecurity: ISessionAuthenticator;
      const APrintQueue: IOrderPrintQueue = nil; const ATablet: ITabletAuthenticator = nil;
      const AProductionQueue: IOrderProductionQueue = nil;
      const AStockConsumer: IOrderStockConsumer = nil); virtual;
    destructor Destroy; override;
  end;

  TOrderUseCaseClass = class of TOrderUseCase;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, RhemAliceFood.Domain.Core.Formats;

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

constructor TOrderUseCase.Create(const AWork: IUnitOfWork; const ARepository: IOrderRepository;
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

destructor TOrderUseCase.Destroy;
begin
  inherited;
end;

procedure TOrderUseCase.Fail(const E: Exception);
begin
  if not FWork.IsActive then
    Exit;
  if (E is EAccessForbidden) or (E is ESessionDenied) then
    FWork.Commit
  else
    FWork.Rollback;
end;

function TOrderUseCase.Start(const AToken, AEstablishmentId, APermission, ARequestId,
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

function TOrderUseCase.Load(const AContext: TAccessContext; const AId: string): TOrder;
begin
  if not IsCanonicalId(LowerCase(AId)) or
    not FRepository.Find(AContext.Scope.EstablishmentId, LowerCase(AId), True, Result) then
    raise ERecordNotFound.Create('not_found');
end;

function TOrderUseCase.LockOrder(const AContext: TAccessContext; const AId: string): TOrder;
begin
  if not IsCanonicalId(LowerCase(AId)) or not FRepository.Lock(AContext.Scope.EstablishmentId, LowerCase(AId)) then
    raise ERecordNotFound.Create('not_found');
  Result := Load(AContext, AId);
end;

procedure TOrderUseCase.CheckVersion(const AOrder: TOrder; const AExpected: Integer);
begin
  if AOrder.Version <> AExpected then
    raise EVersionConflict.Create('version_conflict');
end;

procedure TOrderUseCase.Recalculate(var AOrder: TOrder);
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

function TOrderUseCase.UserReference(const AId, AField: string): string;
begin
  Result := LowerCase(AId);
  if Result = '' then
    Exit;
  if not IsCanonicalId(Result) or not FRepository.UserIsActive(Result) then
    raise EDomainValidation.Create('invalid_reference:' + AField);
end;

procedure TOrderUseCase.ApplyDetails(var AOrder: TOrder; const ADetails: TOrderDetails);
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

procedure TOrderUseCase.AddStage(var AOrder: TOrder; const AStage: TOrderStage; const AUserId: string);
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

function TOrderUseCase.Finish(const AContext: TAccessContext; var AOrder: TOrder; const AAction: string): TOrder;
begin
  Inc(AOrder.Version);
  FRepository.Update(AOrder);
  FRecords.Audit(AAction, AOrder.Id, AContext);
  if not FRepository.Find(AContext.Scope.EstablishmentId, AOrder.Id, True, Result) then
    raise ERecordNotFound.Create('not_found');
  FWork.Commit;
end;

function TOrderUseCase.NewProductItem(const AOrder: TOrder; const AMenu: TArray<TMenuViewItem>;
  const AProductId: string; const AQuantity: Integer; const ANote: string): TOrderItem;
var
  Entry: TMenuViewItem;
  Product: string;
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
      Result.TotalCents := Entry.AmountCents * AQuantity;
      Result.Note := Trim(ANote);
      Result.Status := isPending;
      Result.ServiceFeeExempt := FRepository.ServiceFeeExempt(AOrder.CompanyId, Product);
      Exit;
    end;
  raise EDomainValidation.Create('product_not_in_menu');
end;

function TOrderUseCase.PriceOptions(const AOrder: TOrder; var AItem: TOrderItem;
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

procedure TOrderUseCase.InsertLine(var AOrder: TOrder; const AItem: TOrderItem; const AChildren: TArray<TOrderItem>);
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

function TOrderUseCase.PriceItems(const AOrder: TOrder; const AItems: TArray<TPaymentItem>;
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

procedure TOrderUseCase.ConsumeStock(const AContext: TAccessContext; const AOrder: TOrder);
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
function TOrderUseCase.StartTablet(const ASecret: string): TTabletActor;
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

function TOrderUseCase.SubmissionResult(const AOrder: TOrder; const ARow: TTabletSubmissionRow): TTabletSubmission;
var
  Item: TOrderItem;
begin
  Result := Default(TTabletSubmission);
  Result.Id := ARow.Id;
  Result.AttendanceId := AOrder.Id;
  Result.IdempotencyKey := ARow.IdempotencyKey;
  Result.CreatedAt := ARow.CreatedAt;
  Result.OrderNumber := AOrder.Number;
  Result.TotalCents := ARow.TotalCents;
  for Item in AOrder.Items do
    if Item.SubmissionId = ARow.Id then
      Result.Items := Result.Items + [Item];
end;

// Autoatendimento: comanda da mesa aberta pelo próprio tablet no primeiro envio (mesmas regras do
// Open de salão; opened_by = terminal). Se o funcionário abriu a mesa nesse meio tempo, usa a dele.
function TOrderUseCase.OpenTabletOrder(const AActor: TTabletActor): string;
var
  Order: TOrder;
begin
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

end.
