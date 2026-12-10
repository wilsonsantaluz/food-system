unit RhemAliceFood.Api.Orders.Controller;

// Comandas de salão, balcão, retirada e entrega (proposta D9 e Fase 4). Rotas por filial:
//   GET  /v1/establishments/{e}/orders[?status=open|closing|paid|cancelled][&channel=...]
//   POST /v1/establishments/{e}/orders                         {channel: salon|counter|pickup|delivery,
//                                                               table_id?, people?, customer_id?,
//                                                               address_id?, delivery_zone_id?,
//                                                               scheduled_for?, courier_id?,
//                                                               attendant_id?, note?, finish_on_payment?}
//   POST .../orders/{id}/details       (If-Match)              mesmos campos opcionais da abertura
//                                                               (ausente mantém; null limpa)
//   POST .../orders/{id}/stage                                 {stage, courier_id?}
//   GET  /v1/establishments/{e}/orders/{id}                    (ETag = versão)
//   POST .../orders/{id}/items                                 {product_id, quantity?, note?}
//   POST .../orders/{id}/items/{item_id}/cancel                {reason?} (obrigatório se enviado)
//   POST .../orders/{id}/send                                  envia pendentes à produção
//   POST .../orders/{id}/transfer      (If-Match)              {table_id}
//   POST .../orders/{id}/merge         (If-Match = destino)    {source_order_id, source_version, reason}
//   POST .../orders/{id}/move-items    (If-Match = origem)     {to_order_id, to_version, item_ids, reason}
//   POST .../orders/{id}/close         (If-Match)              {service_fee?, discount_cents?,
//                                                               discount_reason?, customer_document?}
//   POST .../orders/{id}/reopen        (If-Match)
//   POST .../orders/{id}/payments                              {payment_method_id, amount_cents,
//                                                               reference?, note?, customer_id?,
//                                                               idempotency_key}
//   POST .../orders/{id}/cancel        (If-Match)              {reason}
//   POST .../orders/{id}/split                                 {parts?, items?: [{item_id, quantity}]}
//                                                               só calcula (FC-05 e "conferir e rachar")
// Fase 7: o pagamento aceita items: [{item_id, quantity}] (itens principais que ele quita) e o
// pedido tem call_number (senha: automática no balcão e na retirada, editável nos detalhes).
// O pagamento exige o caixa aberto do operador (409 cash_not_open) e entra nesse caixa. A forma
// vem do cadastro payment-methods da empresa (ativa). Fiado (on_account) exige customer_id, lança
// o débito na conta-corrente do cliente dentro do limite (422 credit_limit_exceeded) e não entra no
// caixa.
// Quando o pagamento quita a comanda, a NFC-e é emitida em seguida (fora da transação) se a
// filial tiver a NFC-e ativada; falha fiscal não desfaz o pagamento.

interface

uses
  Horse, System.JSON, RhemAliceFood.Domain.Catalog.OptionRules, RhemAliceFood.Api.Core.Controller;

type
  TOrdersController = class(TApiController)
  private
    procedure ProductOptions(Req: THorseRequest; Res: THorseResponse);
    procedure ListOrders(Req: THorseRequest; Res: THorseResponse);
    procedure OpenOrder(Req: THorseRequest; Res: THorseResponse);
    procedure ReadOrder(Req: THorseRequest; Res: THorseResponse);
    procedure AddItem(Req: THorseRequest; Res: THorseResponse);
    procedure ChangeItemQuantity(Req: THorseRequest; Res: THorseResponse);
    procedure CancelItem(Req: THorseRequest; Res: THorseResponse);
    procedure SendOrder(Req: THorseRequest; Res: THorseResponse);
    procedure TransferOrder(Req: THorseRequest; Res: THorseResponse);
    procedure MergeOrders(Req: THorseRequest; Res: THorseResponse);
    procedure MoveOrderItems(Req: THorseRequest; Res: THorseResponse);
    procedure CloseOrder(Req: THorseRequest; Res: THorseResponse);
    procedure ReopenOrder(Req: THorseRequest; Res: THorseResponse);
    procedure PayOrder(Req: THorseRequest; Res: THorseResponse);
    procedure SplitOrder(Req: THorseRequest; Res: THorseResponse);
    procedure CancelOrder(Req: THorseRequest; Res: THorseResponse);
    procedure UpdateDetails(Req: THorseRequest; Res: THorseResponse);
    procedure ChangeStage(Req: THorseRequest; Res: THorseResponse);
    procedure SalonBoard(Req: THorseRequest; Res: THorseResponse);
    procedure Timeline(Req: THorseRequest; Res: THorseResponse);
    procedure ResolveProductionPending(Req: THorseRequest; Res: THorseResponse);
  public
    procedure RegisterRoutes; override;
  end;

  // Gancho chamado depois que um pagamento quita a comanda (a emissão fiscal se registra aqui).
  TOrderPaidHook = reference to procedure(const ARequest: THorseRequest; const AEstablishmentId, AOrderId: string);

var
  OrderPaidHook: TOrderPaidHook;

// Leitura do corpo reaproveitada pelo envio do tablet (Fase 9.4).
function OptionalText(const ABody: TJSONObject; const AName: string): string;
function OptionalInt(const ABody: TJSONObject; const AName: string; const ADefault: Int64): Int64;
function ReadOptions(const ABody: TJSONObject): TArray<TOptionSelection>;

implementation

uses
  RhemAliceFood.Application.Orders.Services, RhemAliceFood.Domain.Orders.Entities, RhemAliceFood.Api.Core.RecordRoutes,
  RhemAliceFood.Api.Core.Errors, System.Generics.Collections,
  System.SysUtils, RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.Core.Formats,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext;

const
  Base = '/v1/establishments/:establishment_id/orders';

function OptionalText(const ABody: TJSONObject; const AName: string): string;
var
  Value: TJSONValue;
begin
  Value := ABody.GetValue(AName);
  if (Value = nil) or (Value is TJSONNull) then
    Exit('');
  if not (Value is TJSONString) then
    raise EResourceValidation.Create('invalid_field:' + AName);
  Result := Trim(Value.Value);
end;

function OptionalInt(const ABody: TJSONObject; const AName: string; const ADefault: Int64): Int64;
var
  Value: TJSONValue;
begin
  Value := ABody.GetValue(AName);
  if (Value = nil) or (Value is TJSONNull) then
    Exit(ADefault);
  if not (Value is TJSONNumber) or not TryStrToInt64(Value.ToString, Result) then
    raise EResourceValidation.Create('invalid_field:' + AName);
end;

function OptionalBool(const ABody: TJSONObject; const AName: string; const ADefault: Boolean): Boolean;
var
  Value: TJSONValue;
begin
  Value := ABody.GetValue(AName);
  if (Value = nil) or (Value is TJSONNull) then
    Exit(ADefault);
  if not (Value is TJSONBool) then
    raise EResourceValidation.Create('invalid_field:' + AName);
  Result := TJSONBool(Value).AsBoolean;
end;

function Nullable(const AText: string): TJSONValue;
begin
  if AText = '' then Result := TJSONNull.Create else Result := TJSONString.Create(AText);
end;

const
  DetailFields: array[0..10] of string = ('customer_id', 'address_id', 'delivery_zone_id', 'scheduled_for',
    'courier_id', 'attendant_id', 'note', 'finish_on_payment', 'call_number', 'tab_name', 'tab_code');

function ReadDetails(const ABody: TJSONObject): TOrderDetails;
var
  Name: string;
begin
  Result := Default(TOrderDetails);
  for Name in DetailFields do
    if ABody.GetValue(Name) <> nil then
      Result.Given := Result.Given + [Name];
  Result.CustomerId := OptionalText(ABody, 'customer_id');
  Result.AddressId := OptionalText(ABody, 'address_id');
  Result.DeliveryZoneId := OptionalText(ABody, 'delivery_zone_id');
  Result.ScheduledFor := OptionalText(ABody, 'scheduled_for');
  Result.CourierId := OptionalText(ABody, 'courier_id');
  Result.AttendantId := OptionalText(ABody, 'attendant_id');
  Result.Note := OptionalText(ABody, 'note');
  Result.FinishOnPayment := OptionalBool(ABody, 'finish_on_payment', False);
  Result.CallNumber := OptionalText(ABody, 'call_number');
  Result.TabName := OptionalText(ABody, 'tab_name');
  Result.TabCode := OptionalText(ABody, 'tab_code');
end;

// Fase 7: [{item_id, quantity?}] (quantidade padrão 1).
function ReadPaymentItems(const ABody: TJSONObject): TArray<TPaymentItem>;
var
  Value: TJSONValue;
  Line: TJSONObject;
  Item: TPaymentItem;
  I: Integer;
  Quantity: Int64;
begin
  Result := nil;
  Value := ABody.GetValue('items');
  if (Value = nil) or (Value is TJSONNull) then Exit;
  if not (Value is TJSONArray) or (TJSONArray(Value).Count > 200) then
    raise EResourceValidation.Create('invalid_field:items');
  for I := 0 to TJSONArray(Value).Count - 1 do
  begin
    if not (TJSONArray(Value).Items[I] is TJSONObject) then
      raise EResourceValidation.Create('invalid_field:items');
    Line := TJSONObject(TJSONArray(Value).Items[I]);
    RequireOnlyFields(Line, ['item_id', 'quantity']);
    Item := Default(TPaymentItem);
    Item.ItemId := TextField(Line, 'item_id');
    Quantity := OptionalInt(Line, 'quantity', 1);
    if (Quantity < 1) or (Quantity > 9999) then
      raise EResourceValidation.Create('invalid_field:items');
    Item.Quantity := Integer(Quantity);
    Result := Result + [Item];
  end;
end;

function PaymentItemsJson(const AItems: TArray<TPaymentItem>): TJSONArray;
var
  Item: TPaymentItem;
  Line: TJSONObject;
begin
  Result := TJSONArray.Create;
  for Item in AItems do
  begin
    Line := TJSONObject.Create;
    Line.AddPair('item_id', Item.ItemId);
    Line.AddPair('quantity', TJSONNumber.Create(Item.Quantity));
    Line.AddPair('amount_cents', TJSONNumber.Create(Item.AmountCents));
    Result.AddElement(Line);
  end;
end;

function OrderJson(const AOrder: TOrder; const ADetails: Boolean): TJSONObject;
var
  Items, Payments, Stages: TJSONArray;
  Item: TOrderItem;
  Payment: TOrderPayment;
  Stage: TOrderStageEntry;
  Line, Fiscal, Address: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AOrder.Id);
  Result.AddPair('number', TJSONNumber.Create(AOrder.Number));
  Result.AddPair('business_date', AOrder.BusinessDate);
  Result.AddPair('channel', AOrder.Channel);
  Result.AddPair('table_id', Nullable(AOrder.TableId));
  Result.AddPair('table_identification', Nullable(AOrder.TableIdentification));
  Result.AddPair('status', TOrderRules.StatusText(AOrder.Status));
  if AOrder.People > 0 then
    Result.AddPair('people', TJSONNumber.Create(AOrder.People))
  else
    Result.AddPair('people', TJSONNull.Create);
  Result.AddPair('customer_document', Nullable(AOrder.CustomerDocument));
  Result.AddPair('opened_at', AOrder.OpenedAt);
  Result.AddPair('closed_at', Nullable(AOrder.ClosedAt));
  Result.AddPair('paid_at', Nullable(AOrder.PaidAt));
  Result.AddPair('subtotal_cents', TJSONNumber.Create(AOrder.SubtotalCents));
  Result.AddPair('service_fee_bps', TJSONNumber.Create(AOrder.ServiceFeeBps));
  Result.AddPair('service_fee_cents', TJSONNumber.Create(AOrder.ServiceFeeCents));
  Result.AddPair('discount_cents', TJSONNumber.Create(AOrder.DiscountCents));
  Result.AddPair('discount_reason', Nullable(AOrder.DiscountReason));
  Result.AddPair('total_cents', TJSONNumber.Create(AOrder.TotalCents));
  Result.AddPair('paid_cents', TJSONNumber.Create(AOrder.PaidCents));
  Result.AddPair('change_cents', TJSONNumber.Create(AOrder.ChangeCents));
  Result.AddPair('balance_cents', TJSONNumber.Create(AOrder.BalanceCents));
  Result.AddPair('cancel_reason', Nullable(AOrder.CancelReason));
  Result.AddPair('commercial_pending_count', TJSONNumber.Create(AOrder.CommercialPendingCount));
  Result.AddPair('version', TJSONNumber.Create(AOrder.Version));
  // Fase 4: retirada e entrega.
  Result.AddPair('customer_id', Nullable(AOrder.CustomerId));
  Result.AddPair('customer_name', Nullable(AOrder.CustomerName));
  Result.AddPair('customer_phone', Nullable(AOrder.CustomerPhone));
  if AOrder.AddressId <> '' then
  begin
    Address := TJSONObject.Create;
    Address.AddPair('address_id', AOrder.AddressId);
    Address.AddPair('zip_code', Nullable(AOrder.DeliveryAddress.ZipCode));
    Address.AddPair('street', AOrder.DeliveryAddress.Street);
    Address.AddPair('number', Nullable(AOrder.DeliveryAddress.Number));
    Address.AddPair('complement', Nullable(AOrder.DeliveryAddress.Complement));
    Address.AddPair('district', Nullable(AOrder.DeliveryAddress.District));
    Address.AddPair('city', AOrder.DeliveryAddress.City);
    Address.AddPair('state', AOrder.DeliveryAddress.State);
    Address.AddPair('reference', Nullable(AOrder.DeliveryAddress.Reference));
    Result.AddPair('delivery_address', Address);
  end
  else
    Result.AddPair('delivery_address', TJSONNull.Create);
  Result.AddPair('delivery_zone_id', Nullable(AOrder.DeliveryZoneId));
  Result.AddPair('delivery_zone_description', Nullable(AOrder.DeliveryZoneDescription));
  Result.AddPair('delivery_fee_cents', TJSONNumber.Create(AOrder.DeliveryFeeCents));
  if AOrder.EstimatedMinutes >= 0 then
    Result.AddPair('estimated_minutes', TJSONNumber.Create(AOrder.EstimatedMinutes))
  else
    Result.AddPair('estimated_minutes', TJSONNull.Create);
  Result.AddPair('scheduled_for', Nullable(AOrder.ScheduledFor));
  Result.AddPair('courier_id', Nullable(AOrder.CourierId));
  Result.AddPair('attendant_id', Nullable(AOrder.AttendantId));
  Result.AddPair('note', Nullable(AOrder.Note));
  Result.AddPair('stage', Nullable(AOrder.Stage));
  Result.AddPair('call_number', Nullable(AOrder.CallNumber));
  Result.AddPair('tab_name', Nullable(AOrder.TabName));
  Result.AddPair('tab_card_id', Nullable(AOrder.TabCardId));
  Result.AddPair('finish_on_payment', TJSONBool.Create(AOrder.FinishOnPayment));
  if not ADetails then
    Exit;
  Stages := TJSONArray.Create;
  Result.AddPair('stages', Stages);
  for Stage in AOrder.Stages do
  begin
    Line := TJSONObject.Create;
    Line.AddPair('stage', Stage.Stage);
    Line.AddPair('courier_id', Nullable(Stage.CourierId));
    Line.AddPair('created_by', Stage.CreatedBy);
    Line.AddPair('created_at', Stage.CreatedAt);
    Stages.AddElement(Line);
  end;
  Items := TJSONArray.Create;
  Result.AddPair('items', Items);
  for Item in AOrder.Items do
  begin
    Line := TJSONObject.Create;
    Line.AddPair('id', Item.Id);
    Line.AddPair('line', TJSONNumber.Create(Item.LineNumber));
    Line.AddPair('product_id', Nullable(Item.ProductId));
    Line.AddPair('parent_item_id', Nullable(Item.ParentItemId));
    Line.AddPair('kind', Item.Kind);
    Line.AddPair('option_id', Nullable(Item.OptionId));
    Line.AddPair('code', Item.Code);
    Line.AddPair('description', Item.Description);
    Line.AddPair('size_id', Nullable(Item.SizeId));
    Line.AddPair('unit_code', Item.UnitCode);
    Line.AddPair('quantity', TJSONNumber.Create(Item.Quantity));
    Line.AddPair('paid_quantity', TJSONNumber.Create(Item.PaidQuantity));
    Line.AddPair('unit_price_cents', TJSONNumber.Create(Item.UnitPriceCents));
    Line.AddPair('total_cents', TJSONNumber.Create(Item.TotalCents));
    Line.AddPair('note', Nullable(Item.Note));
    Line.AddPair('status', TOrderRules.ItemStatusText(Item.Status));
    Line.AddPair('service_fee_exempt', TJSONBool.Create(Item.ServiceFeeExempt));
    Line.AddPair('sent_at', Nullable(Item.SentAt));
    Line.AddPair('cancel_reason', Nullable(Item.CancelReason));
    Line.AddPair('created_at', Item.CreatedAt);
    // Fase 9.4: 'staff' ou 'tablet' (o Desktop destaca os itens pedidos pela mesa).
    Line.AddPair('origin', Item.Origin);
    Items.AddElement(Line);
  end;
  Payments := TJSONArray.Create;
  Result.AddPair('payments', Payments);
  for Payment in AOrder.Payments do
  begin
    Line := TJSONObject.Create;
    Line.AddPair('id', Payment.Id);
    Line.AddPair('payment_method_id', Payment.PaymentMethodId);
    Line.AddPair('method_code', Payment.MethodCode);
    Line.AddPair('method_description', Payment.MethodDescription);
    Line.AddPair('fiscal_code', Payment.FiscalCode);
    Line.AddPair('amount_cents', TJSONNumber.Create(Payment.AmountCents));
    Line.AddPair('change_cents', TJSONNumber.Create(Payment.ChangeCents));
    Line.AddPair('reference', Nullable(Payment.Reference));
    Line.AddPair('note', Nullable(Payment.Note));
    Line.AddPair('cash_session_id', Nullable(Payment.CashSessionId));
    Line.AddPair('customer_id', Nullable(Payment.CustomerId));
    Line.AddPair('items', PaymentItemsJson(Payment.Items));
    Line.AddPair('status', Payment.Status);
    Line.AddPair('created_at', Payment.CreatedAt);
    Payments.AddElement(Line);
  end;
  if AOrder.Fiscal.Present then
  begin
    Fiscal := TJSONObject.Create;
    Fiscal.AddPair('document_id', AOrder.Fiscal.DocumentId);
    Fiscal.AddPair('status', AOrder.Fiscal.Status);
    Fiscal.AddPair('series', TJSONNumber.Create(AOrder.Fiscal.Series));
    Fiscal.AddPair('number', TJSONNumber.Create(AOrder.Fiscal.Number));
    Fiscal.AddPair('access_key', Nullable(AOrder.Fiscal.AccessKey));
    Result.AddPair('fiscal', Fiscal);
  end
  else
    Result.AddPair('fiscal', TJSONNull.Create);
end;

procedure WriteOrder(const AResponse: THorseResponse; const AOrder: TOrder; const AStatus: Integer = 200);
begin
  WriteEtag(AResponse, AOrder.Version);
  WriteJson(AResponse, AStatus, OrderJson(AOrder, True));
end;

procedure TOrdersController.RegisterRoutes;
begin
  TRecordRoutes<TDeliveryZoneData, TDeliveryZone>.Register('/v1/establishments/:establishment_id/delivery-zones',
    TDeliveryZoneService, [], []);
  THorse.Get('/v1/establishments/:establishment_id/order-options/:product_id', ProductOptions);
  THorse.Get('/v1/establishments/:establishment_id/salon/board', SalonBoard);
  THorse.Get(Base, ListOrders);
  THorse.Post(Base, OpenOrder);
  THorse.Get(Base + '/:order_id', ReadOrder);
  THorse.Post(Base + '/:order_id/items', AddItem);
  THorse.Post(Base + '/:order_id/items/:item_id/quantity', ChangeItemQuantity);
  THorse.Post(Base + '/:order_id/items/:item_id/cancel', CancelItem);
  THorse.Post(Base + '/:order_id/send', SendOrder);
  THorse.Post(Base + '/:order_id/transfer', TransferOrder);
  THorse.Post(Base + '/:order_id/merge', MergeOrders);
  THorse.Post(Base + '/:order_id/move-items', MoveOrderItems);
  THorse.Post(Base + '/:order_id/close', CloseOrder);
  THorse.Post(Base + '/:order_id/reopen', ReopenOrder);
  THorse.Post(Base + '/:order_id/payments', PayOrder);
  THorse.Post(Base + '/:order_id/cancel', CancelOrder);
  THorse.Post(Base + '/:order_id/details', UpdateDetails);
  THorse.Post(Base + '/:order_id/split', SplitOrder);
  THorse.Post(Base + '/:order_id/stage', ChangeStage);
  THorse.Get(Base + '/:order_id/timeline', Timeline);
  THorse.Post(Base + '/:order_id/production-pending/:item_id/resolve', ResolveProductionPending);
end;

procedure TOrdersController.ListOrders(Req: THorseRequest; Res: THorseResponse);
var
  Orders: TArray<TOrder>;
  Order: TOrder;
  Data: TJSONArray;
  LimitText: string;
  Limit: Integer;
begin
  LimitText := QueryValue(Req, 'limit');
  if LimitText = '' then
    Limit := 500
  else if not TryStrToInt(LimitText, Limit) then
    raise EResourceValidation.Create('invalid_field:limit');
  if (Limit < 1) or (Limit > 500) then
    raise EResourceValidation.Create('invalid_field:limit');
  Orders := TApiScope.Resolve<TOrderService>(Req).ListOrders(RequestCaller(Req), Req.Params['establishment_id'], QueryValue(Req, 'status'), QueryValue(Req, 'channel'), QueryValue(Req, 'table_id'), Limit);
  Data := TJSONArray.Create;
  for Order in Orders do
    Data.AddElement(OrderJson(Order, False));
  WriteJson(Res, 200, ListEnvelope(Data, 1, Length(Orders), Length(Orders)));
end;

procedure TOrdersController.OpenOrder(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Order: TOrder;
begin
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['channel', 'table_id', 'people', 'customer_id', 'address_id', 'delivery_zone_id',
      'scheduled_for', 'courier_id', 'attendant_id', 'note', 'finish_on_payment', 'call_number', 'tab_name', 'tab_code']);
    Order := TApiScope.Resolve<TOrderService>(Req).OpenOrder(RequestCaller(Req), Req.Params['establishment_id'], TextField(Body, 'channel'), OptionalText(Body, 'table_id'), OptionalInt(Body, 'people', 0), ReadDetails(Body));
  finally
    Body.Free;
  end;
  WriteOrder(Res, Order, 201);
end;

procedure TOrdersController.ReadOrder(Req: THorseRequest; Res: THorseResponse);
begin
  WriteOrder(Res, TApiScope.Resolve<TOrderService>(Req).GetOrder(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['order_id']));
end;

function ReadOptions(const ABody: TJSONObject): TArray<TOptionSelection>;
var Value, Entry: TJSONValue; Row: TJSONObject; Selection: TOptionSelection; Quantity: Int64;
begin
  Result := nil;
  Value := ABody.GetValue('options');
  if Value = nil then Exit;
  if not (Value is TJSONArray) then raise EResourceValidation.Create('invalid_field:options');
  if TJSONArray(Value).Count > 100 then raise EResourceValidation.Create('invalid_field:options');
  for Entry in TJSONArray(Value) do
  begin
    if not (Entry is TJSONObject) then raise EResourceValidation.Create('invalid_field:options');
    Row := TJSONObject(Entry);
    RequireOnlyFields(Row, ['option_id', 'quantity']);
    Selection := Default(TOptionSelection);
    Selection.OptionId := LowerCase(TextField(Row, 'option_id'));
    if not IsCanonicalId(Selection.OptionId) then
      raise EResourceValidation.Create('invalid_reference:option_id');
    Quantity := OptionalInt(Row, 'quantity', 1);
    if (Quantity < 1) or (Quantity > 9999) then
      raise EResourceValidation.Create('invalid_field:options.quantity');
    Selection.Quantity := Quantity;
    Result := Result + [Selection];
  end;
end;

procedure TOrdersController.ProductOptions(Req: THorseRequest; Res: THorseResponse);
var
  Group: TOptionGroup;
  Option: TOptionDefinition;
  Groups, Choices: TJSONArray;
  Row, Choice, Body: TJSONObject;
begin
  Body := TJSONObject.Create;
  try
    Groups := TJSONArray.Create;
    Body.AddPair('data', Groups);
    for Group in TApiScope.Resolve<TOrderService>(Req).GetOrderProductOptions(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['product_id']) do
    begin
      Row := TJSONObject.Create;
      Groups.AddElement(Row);
      Row.AddPair('id', Group.Id);
      Row.AddPair('question', Group.Question);
      Row.AddPair('pricing', Group.Pricing);
      Row.AddPair('min_answers', TJSONNumber.Create(Group.MinAnswers));
      Row.AddPair('max_answers', TJSONNumber.Create(Group.MaxAnswers));
      Row.AddPair('min_quantity', TJSONNumber.Create(Group.MinQuantity));
      Row.AddPair('max_quantity', TJSONNumber.Create(Group.MaxQuantity));
      Choices := TJSONArray.Create;
      Row.AddPair('options', Choices);
      for Option in Group.Options do
      begin
        Choice := TJSONObject.Create;
        Choices.AddElement(Choice);
        Choice.AddPair('id', Option.Id);
        Choice.AddPair('product_id', Nullable(Option.ProductId));
        Choice.AddPair('description', Option.Description);
        Choice.AddPair('additional_cents', TJSONNumber.Create(Option.AdditionalCents));
        Choice.AddPair('included', TJSONBool.Create(Option.Included));
      end;
    end;
    WriteJson(Res, 200, TJSONValue(Body.Clone));
  finally Body.Free; end;
end;

procedure TOrdersController.AddItem(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Order: TOrder;
  Quantity: Int64;
begin
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['product_id', 'quantity', 'note', 'options', 'size_id']);
    Quantity := OptionalInt(Body, 'quantity', 1);
    if (Quantity < 1) or (Quantity > 9999) then
      raise EResourceValidation.Create('invalid_field:quantity');
    Order := TApiScope.Resolve<TOrderService>(Req).AddOrderItem(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['order_id'], TextField(Body, 'product_id'), Integer(Quantity), OptionalText(Body, 'note'), ReadOptions(Body), OptionalText(Body, 'size_id'));
  finally
    Body.Free;
  end;
  WriteOrder(Res, Order, 201);
end;

procedure TOrdersController.ChangeItemQuantity(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Order: TOrder;
  Quantity: Int64;
begin
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['quantity']);
    Quantity := OptionalInt(Body, 'quantity', 0);
    if (Quantity < 1) or (Quantity > 9999) then
      raise EResourceValidation.Create('invalid_field:quantity');
    Order := TApiScope.Resolve<TOrderService>(Req).ChangeOrderItemQuantity(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['order_id'], Req.Params['item_id'], Integer(Quantity), ReadIfMatch(Req));
  finally
    Body.Free;
  end;
  WriteOrder(Res, Order);
end;

procedure TOrdersController.CancelItem(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Order: TOrder;
begin
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['reason']);
    Order := TApiScope.Resolve<TOrderService>(Req).CancelOrderItem(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['order_id'], Req.Params['item_id'], OptionalText(Body, 'reason'));
  finally
    Body.Free;
  end;
  WriteOrder(Res, Order);
end;

procedure TOrdersController.SendOrder(Req: THorseRequest; Res: THorseResponse);
begin
  WriteOrder(Res, TApiScope.Resolve<TOrderService>(Req).SendOrder(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['order_id']));
end;

procedure TOrdersController.TransferOrder(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Order: TOrder;
  Expected: Integer;
begin
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['table_id']);
    Order := TApiScope.Resolve<TOrderService>(Req).TransferOrder(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['order_id'], TextField(Body, 'table_id'), Expected);
  finally
    Body.Free;
  end;
  WriteOrder(Res, Order);
end;

// Une a comanda de origem na comanda {id} (destino): os itens passam, a origem é encerrada sem cobrança.
procedure TOrdersController.MergeOrders(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Order: TOrder;
  Expected: Integer;
begin
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['source_order_id', 'source_version', 'reason']);
    Order := TApiScope.Resolve<TOrderService>(Req).MergeOrders(RequestCaller(Req), Req.Params['establishment_id'],
      Req.Params['order_id'], TextField(Body, 'source_order_id'), TextField(Body, 'reason'), Expected,
      Integer(OptionalInt(Body, 'source_version', -1)));
  finally
    Body.Free;
  end;
  WriteOrder(Res, Order);
end;

// Move itens principais da comanda {id} (origem) para outra; devolve as duas comandas atualizadas.
procedure TOrdersController.MoveOrderItems(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Moved: TOrderMoveResult;
  Ids: TJSONArray;
  Value: TJSONValue;
  List: TArray<string>;
  Reply: TJSONObject;
  I: Integer;
  Expected: Integer;
begin
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['to_order_id', 'to_version', 'item_ids', 'reason']);
    Value := Body.GetValue('item_ids');
    if not (Value is TJSONArray) or (TJSONArray(Value).Count < 1) or (TJSONArray(Value).Count > 100) then
      raise EResourceValidation.Create('invalid_field:item_ids');
    Ids := TJSONArray(Value);
    SetLength(List, Ids.Count);
    for I := 0 to Ids.Count - 1 do
    begin
      if not (Ids.Items[I] is TJSONString) then
        raise EResourceValidation.Create('invalid_field:item_ids');
      List[I] := Ids.Items[I].Value;
    end;
    Moved := TApiScope.Resolve<TOrderService>(Req).MoveOrderItems(RequestCaller(Req), Req.Params['establishment_id'],
      Req.Params['order_id'], TextField(Body, 'to_order_id'), TextField(Body, 'reason'), List, Expected,
      Integer(OptionalInt(Body, 'to_version', -1)));
  finally
    Body.Free;
  end;
  Reply := TJSONObject.Create;
  Reply.AddPair('source', OrderJson(Moved.Source, True));
  Reply.AddPair('target', OrderJson(Moved.Target, True));
  WriteJson(Res, 200, Reply);
end;

procedure TOrdersController.CloseOrder(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Request: TCloseRequest;
  Order: TOrder;
  Expected: Integer;
begin
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['service_fee', 'discount_cents', 'discount_reason', 'customer_document']);
    Request.ServiceFee := OptionalBool(Body, 'service_fee', True);
    Request.DiscountCents := OptionalInt(Body, 'discount_cents', 0);
    Request.DiscountReason := OptionalText(Body, 'discount_reason');
    Request.CustomerDocument := OptionalText(Body, 'customer_document');
    Order := TApiScope.Resolve<TOrderService>(Req).CloseOrder(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['order_id'], Request, Expected);
  finally
    Body.Free;
  end;
  WriteOrder(Res, Order);
end;

procedure TOrdersController.ReopenOrder(Req: THorseRequest; Res: THorseResponse);
begin
  WriteOrder(Res, TApiScope.Resolve<TOrderService>(Req).ReopenOrder(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['order_id'], ReadIfMatch(Req)));
end;

procedure TOrdersController.PayOrder(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Request: TPaymentRequest;
  Order: TOrder;
  Establishment: string;
begin
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['payment_method_id', 'amount_cents', 'reference', 'note', 'customer_id',
      'idempotency_key', 'items']);
    Request.Items := ReadPaymentItems(Body);
    Request.PaymentMethodId := TextField(Body, 'payment_method_id');
    Request.AmountCents := OptionalInt(Body, 'amount_cents', 0);
    Request.Reference := OptionalText(Body, 'reference');
    Request.Note := OptionalText(Body, 'note');
    Request.CustomerId := OptionalText(Body, 'customer_id');
    Request.IdempotencyKey := TextField(Body, 'idempotency_key');
    Establishment := Req.Params['establishment_id'];
    Order := TApiScope.Resolve<TOrderService>(Req).PayOrder(RequestCaller(Req), Establishment, Req.Params['order_id'], Request);
  finally
    Body.Free;
  end;
  if (Order.Status = osPaid) and not Order.Fiscal.Present and Assigned(OrderPaidHook) then
  begin
    // Emissão imediata (decisão FI-01..03): erro fiscal não desfaz o pagamento; a nota fica
    // pendente ou em contingência e é retransmitida depois.
    try
      OrderPaidHook(Req, Establishment, Order.Id);
    except
    end;
    Order := TApiScope.Resolve<TOrderService>(Req).GetOrder(RequestCaller(Req), Establishment, Order.Id);
  end;
  WriteOrder(Res, Order);
end;

procedure TOrdersController.SplitOrder(Req: THorseRequest; Res: THorseResponse);
var
  Body, Data: TJSONObject;
  Split: TSplitResult;
  Parts: Int64;
  Value: Int64;
  Values: TJSONArray;
begin
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['parts', 'items']);
    Parts := OptionalInt(Body, 'parts', 0);
    if (Parts < 0) or (Parts > 99) then
      raise EResourceValidation.Create('invalid_field:parts');
    Split := TApiScope.Resolve<TOrderService>(Req).SplitOrder(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['order_id'], Integer(Parts), ReadPaymentItems(Body));
  finally
    Body.Free;
  end;
  Data := TJSONObject.Create;
  Data.AddPair('total_cents', TJSONNumber.Create(Split.TotalCents));
  Data.AddPair('balance_cents', TJSONNumber.Create(Split.BalanceCents));
  Data.AddPair('parts', TJSONNumber.Create(Split.Parts));
  Values := TJSONArray.Create;
  for Value in Split.TotalParts do Values.Add(Value);
  Data.AddPair('total_parts', Values);
  Values := TJSONArray.Create;
  for Value in Split.BalanceParts do Values.Add(Value);
  Data.AddPair('balance_parts', Values);
  Data.AddPair('items', PaymentItemsJson(Split.Items));
  Data.AddPair('items_cents', TJSONNumber.Create(Split.ItemsCents));
  Data.AddPair('suggested_cents', TJSONNumber.Create(Split.SuggestedCents));
  WriteJson(Res, 200, Data);
end;

procedure TOrdersController.CancelOrder(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Order: TOrder;
  Expected: Integer;
begin
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['reason']);
    Order := TApiScope.Resolve<TOrderService>(Req).CancelOrder(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['order_id'], OptionalText(Body, 'reason'), Expected);
  finally
    Body.Free;
  end;
  WriteOrder(Res, Order);
end;

procedure TOrdersController.UpdateDetails(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Order: TOrder;
  Expected: Integer;
begin
  Expected := ReadIfMatch(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, DetailFields);
    Order := TApiScope.Resolve<TOrderService>(Req).UpdateOrderDetails(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['order_id'], ReadDetails(Body), Expected);
  finally
    Body.Free;
  end;
  WriteOrder(Res, Order);
end;

procedure TOrdersController.ChangeStage(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Order: TOrder;
begin
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['stage', 'courier_id']);
    Order := TApiScope.Resolve<TOrderService>(Req).ChangeOrderStage(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['order_id'], TextField(Body, 'stage'), Body.GetValue('courier_id') <> nil, OptionalText(Body, 'courier_id'));
  finally
    Body.Free;
  end;
  WriteOrder(Res, Order);
end;

function SalonTableJson(const ATable: TSalonTable): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('table_id', ATable.TableId);
  Result.AddPair('identification', ATable.Identification);
  Result.AddPair('room_id', ATable.RoomId);
  Result.AddPair('room_name', ATable.RoomName);
  Result.AddPair('occupancy', ATable.Occupancy);
  Result.AddPair('order_id', Nullable(ATable.OrderId));
  if ATable.OrderNumber > 0 then Result.AddPair('order_number', TJSONNumber.Create(ATable.OrderNumber))
  else Result.AddPair('order_number', TJSONNull.Create);
  Result.AddPair('order_status', Nullable(ATable.OrderStatus));
  Result.AddPair('channel', Nullable(ATable.Channel));
  Result.AddPair('opened_at', Nullable(ATable.OpenedAt));
  Result.AddPair('opened_by_name', Nullable(ATable.OpenedByName));
  if ATable.People > 0 then Result.AddPair('people', TJSONNumber.Create(ATable.People))
  else Result.AddPair('people', TJSONNull.Create);
  Result.AddPair('ready_count', TJSONNumber.Create(ATable.ReadyCount));
  Result.AddPair('tab_count', TJSONNumber.Create(ATable.TabCount));
  Result.AddPair('table_pending_cents', TJSONNumber.Create(ATable.TablePendingCents));
  Result.AddPair('preparing_count', TJSONNumber.Create(ATable.PreparingCount));
  Result.AddPair('waiting_count', TJSONNumber.Create(ATable.WaitingCount));
  Result.AddPair('service_pending_count', TJSONNumber.Create(ATable.ServicePendingCount));
  Result.AddPair('bill_requested', TJSONBool.Create(ATable.BillRequested));
  Result.AddPair('commercial_pending_count', TJSONNumber.Create(ATable.CommercialPendingCount));
  Result.AddPair('legacy_without_production', TJSONBool.Create(ATable.LegacyWithoutProduction));
end;

function TimelineJson(const AEntry: TTimelineEntry): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AEntry.Id);
  Result.AddPair('type', AEntry.EntryType);
  Result.AddPair('order_item_id', Nullable(AEntry.OrderItemId));
  Result.AddPair('item_description', Nullable(AEntry.ItemDescription));
  Result.AddPair('sector_name', Nullable(AEntry.SectorName));
  Result.AddPair('actor_id', Nullable(AEntry.ActorId));
  Result.AddPair('actor_name', Nullable(AEntry.ActorName));
  Result.AddPair('terminal', Nullable(AEntry.Terminal));
  Result.AddPair('reason', Nullable(AEntry.Reason));
  Result.AddPair('occurred_at', AEntry.OccurredAt);
  Result.AddPair('to_status', Nullable(AEntry.ToStatus));
  Result.AddPair('quantity', TJSONNumber.Create(AEntry.Quantity));
  if AEntry.Financial then
    Result.AddPair('amount_cents', TJSONNumber.Create(AEntry.AmountCents))
  else
    Result.AddPair('amount_cents', TJSONNull.Create);
end;

procedure TOrdersController.SalonBoard(Req: THorseRequest; Res: THorseResponse);
var
  Board: TSalonBoard;
  Table: TSalonTable;
  Data, Summary: TJSONObject;
  Rows: TJSONArray;
begin
  Board := TApiScope.Resolve<TOrderService>(Req).GetSalonBoard(RequestCaller(Req), Req.Params['establishment_id'], QueryValue(Req, 'room_id'));
  Rows := TJSONArray.Create;
  for Table in Board.Tables do Rows.AddElement(SalonTableJson(Table));
  Summary := TJSONObject.Create;
  Summary.AddPair('free', TJSONNumber.Create(Board.Summary.Free));
  Summary.AddPair('occupied', TJSONNumber.Create(Board.Summary.Occupied));
  Summary.AddPair('ready', TJSONNumber.Create(Board.Summary.Ready));
  Summary.AddPair('calls', TJSONNumber.Create(Board.Summary.Calls));
  Summary.AddPair('bill_requests', TJSONNumber.Create(Board.Summary.BillRequests));
  Summary.AddPair('commercial_pending', TJSONNumber.Create(Board.Summary.CommercialPending));
  Data := TJSONObject.Create;
  Data.AddPair('data', Rows);
  Data.AddPair('summary', Summary);
  WriteJson(Res, 200, Data);
end;

procedure TOrdersController.Timeline(Req: THorseRequest; Res: THorseResponse);
var
  IncludeFinancial: Boolean;
  Entries: TArray<TTimelineEntry>;
  Entry: TTimelineEntry;
  Data: TJSONArray;
begin
  IncludeFinancial := SameText(QueryValue(Req, 'include_financial'), '1') or
    SameText(QueryValue(Req, 'include_financial'), 'true');
  Entries := TApiScope.Resolve<TOrderService>(Req).GetOrderTimeline(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['order_id'], IncludeFinancial);
  Data := TJSONArray.Create;
  for Entry in Entries do Data.AddElement(TimelineJson(Entry));
  WriteJson(Res, 200, TJSONObject.Create.AddPair('data', Data));
end;

procedure TOrdersController.ResolveProductionPending(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Order: TOrder;
begin
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['decision', 'reason']);
    Order := TApiScope.Resolve<TOrderService>(Req).ResolveOrderProductionPending(RequestCaller(Req), Req.Params['establishment_id'], Req.Params['order_id'], Req.Params['item_id'], TextField(Body, 'decision'), OptionalText(Body, 'reason'), ReadIfMatch(Req));
  finally
    Body.Free;
  end;
  WriteOrder(Res, Order);
end;

function Handle(const E: Exception; const AReply: TErrorReply): Boolean;
begin
  Result := True;
  if E is EOrderConflict then AReply.Fail(409, E.Message)
  else
    Result := False;
end;

initialization
  RegisterErrorHandler(Handle);

end.
