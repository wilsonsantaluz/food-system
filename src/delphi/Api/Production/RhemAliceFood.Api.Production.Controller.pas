unit RhemAliceFood.Api.Production.Controller;

// Fase D: KDS/produção. Rotas por filial, autenticadas e autorizadas no serviço:
//   GET  /v1/establishments/{e}/production/board?status=&sector_id=&limit=
//   GET  /v1/establishments/{e}/production/items/{id}/events
//   POST .../production/items/{id}/start|ready|deliver|cancel-request|cancel-authorize|cancel-deny
// O estado comercial, financeiro e fiscal não é alterado por estas rotas.
interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TProductionController = class(TApiController)
  private
    procedure Board(Req: THorseRequest; Res: THorseResponse);
    procedure History(Req: THorseRequest; Res: THorseResponse);
    procedure StartItem(Req: THorseRequest; Res: THorseResponse);
    procedure CompleteItem(Req: THorseRequest; Res: THorseResponse);
    procedure DeliverItem(Req: THorseRequest; Res: THorseResponse);
    procedure RequestCancel(Req: THorseRequest; Res: THorseResponse);
    procedure AuthorizeCancel(Req: THorseRequest; Res: THorseResponse);
    procedure DenyCancel(Req: THorseRequest; Res: THorseResponse);
  public
    procedure RegisterRoutes; override;
  end;

implementation

uses
  RhemAliceFood.Application.Production.GetProductionBoard,
  RhemAliceFood.Application.Production.GetProductionHistory,
  RhemAliceFood.Application.Production.StartProductionItem,
  RhemAliceFood.Application.Production.CompleteProductionItem,
  RhemAliceFood.Application.Production.DeliverProductionItem,
  RhemAliceFood.Application.Production.RequestProductionCancel,
  RhemAliceFood.Application.Production.AuthorizeProductionCancel,
  RhemAliceFood.Application.Production.DenyProductionCancel,
  System.SysUtils, System.JSON, RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Core.Formats,
  RhemAliceFood.Application.Production.Ports,
  RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext;

const
  Base = '/v1/establishments/:establishment_id/production';

function Nullable(const AText: string): TJSONValue;
begin
  if AText = '' then Result := TJSONNull.Create else Result := TJSONString.Create(AText);
end;

function OptionalText(const ABody: TJSONObject; const AName: string): string;
var
  Value: TJSONValue;
begin
  Value := ABody.GetValue(AName);
  if (Value = nil) or (Value is TJSONNull) then Exit('');
  if not (Value is TJSONString) then
    raise EResourceValidation.Create('invalid_field:' + AName);
  Result := Trim(Value.Value);
end;

function OptionalInt(const ABody: TJSONObject; const AName: string; const ADefault: Int64): Int64;
var
  Value: TJSONValue;
begin
  Value := ABody.GetValue(AName);
  if (Value = nil) or (Value is TJSONNull) then Exit(ADefault);
  if not (Value is TJSONNumber) or not TryStrToInt64(Value.ToString, Result) then
    raise EResourceValidation.Create('invalid_field:' + AName);
end;

function ItemJson(const AItem: TProductionItem): TJSONObject;
var
  Children: TJSONArray;
  Child: TProductionChild;
  Row: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AItem.Id);
  Result.AddPair('order_id', AItem.OrderId);
  Result.AddPair('order_item_id', AItem.OrderItemId);
  Result.AddPair('order_number', TJSONNumber.Create(AItem.OrderNumber));
  Result.AddPair('channel', AItem.Channel);
  Result.AddPair('table_identification', Nullable(AItem.TableIdentification));
  Result.AddPair('call_number', Nullable(AItem.CallNumber));
  Result.AddPair('order_status', AItem.OrderStatus);
  Result.AddPair('paid', TJSONBool.Create(AItem.OrderPaid));
  Result.AddPair('product_id', AItem.ProductId);
  Result.AddPair('description', AItem.ItemDescription);
  Result.AddPair('note', Nullable(AItem.Note));
  Result.AddPair('origin', AItem.Origin);
  Result.AddPair('quantity', TJSONNumber.Create(AItem.Quantity));
  Result.AddPair('delivered_quantity', TJSONNumber.Create(AItem.DeliveredQuantity));
  Result.AddPair('delivery_status', AItem.DeliveryText);
  Result.AddPair('status', AItem.Status);
  Result.AddPair('sector_id', Nullable(AItem.SectorId));
  Result.AddPair('sector_name', Nullable(AItem.SectorName));
  Result.AddPair('sector_missing', TJSONBool.Create(AItem.SectorMissing));
  Result.AddPair('direct_delivery', TJSONBool.Create(AItem.DirectDelivery));
  Result.AddPair('attention_minutes', TJSONNumber.Create(AItem.AttentionMinutes));
  Result.AddPair('critical_minutes', TJSONNumber.Create(AItem.CriticalMinutes));
  Result.AddPair('cancel_request_status', AItem.CancelRequestStatus);
  Result.AddPair('cancel_requested_by', Nullable(AItem.CancelRequestedBy));
  Result.AddPair('cancel_requested_at', Nullable(AItem.CancelRequestedAt));
  Result.AddPair('cancel_reason', Nullable(AItem.CancelReason));
  Result.AddPair('cancel_authorized_by', Nullable(AItem.CancelAuthorizedBy));
  Result.AddPair('cancel_authorized_at', Nullable(AItem.CancelAuthorizedAt));
  Result.AddPair('cancel_denied_by', Nullable(AItem.CancelDeniedBy));
  Result.AddPair('cancel_denied_at', Nullable(AItem.CancelDeniedAt));
  Result.AddPair('cancel_denied_reason', Nullable(AItem.CancelDeniedReason));
  Result.AddPair('commercial_resolution', AItem.CommercialResolution);
  Result.AddPair('commercial_resolved_by', Nullable(AItem.CommercialResolvedBy));
  Result.AddPair('commercial_resolved_at', Nullable(AItem.CommercialResolvedAt));
  Result.AddPair('commercial_resolution_reason', Nullable(AItem.CommercialResolutionReason));
  Result.AddPair('opened_at', AItem.OpenedAt);
  Result.AddPair('sent_at', Nullable(AItem.SentAt));
  Result.AddPair('started_at', Nullable(AItem.StartedAt));
  Result.AddPair('ready_at', Nullable(AItem.ReadyAt));
  Result.AddPair('delivered_at', Nullable(AItem.DeliveredAt));
  Result.AddPair('cancelled_at', Nullable(AItem.CancelledAt));
  Result.AddPair('updated_at', AItem.UpdatedAt);
  Result.AddPair('version', TJSONNumber.Create(AItem.Version));
  Children := TJSONArray.Create;
  Result.AddPair('children', Children);
  for Child in AItem.Children do
  begin
    Row := TJSONObject.Create;
    Row.AddPair('description', Child.Description);
    Row.AddPair('kind', Child.Kind);
    Row.AddPair('note', Nullable(Child.Note));
    Row.AddPair('quantity', TJSONNumber.Create(Child.Quantity));
    Children.AddElement(Row);
  end;
end;

function EventJson(const AEvent: TProductionEvent): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AEvent.Id);
  Result.AddPair('order_id', AEvent.OrderId);
  Result.AddPair('order_item_id', AEvent.OrderItemId);
  Result.AddPair('production_item_id', AEvent.ProductionItemId);
  Result.AddPair('sector_id', Nullable(AEvent.SectorId));
  Result.AddPair('event_type', AEvent.EventType);
  Result.AddPair('from_status', Nullable(AEvent.FromStatus));
  Result.AddPair('to_status', Nullable(AEvent.ToStatus));
  Result.AddPair('quantity', TJSONNumber.Create(AEvent.Quantity));
  Result.AddPair('waste_quantity', TJSONNumber.Create(AEvent.WasteQuantity));
  Result.AddPair('actor_id', Nullable(AEvent.ActorId));
  Result.AddPair('terminal', Nullable(AEvent.Terminal));
  Result.AddPair('reason', Nullable(AEvent.Reason));
  Result.AddPair('occurred_at', AEvent.OccurredAt);
end;

procedure WriteItem(const AResponse: THorseResponse; const AItem: TProductionItem);
begin
  WriteEtag(AResponse, AItem.Version);
  WriteJson(AResponse, 200, ItemJson(AItem));
end;

procedure TProductionController.RegisterRoutes;
begin
  THorse.Get(Base + '/board', Board);
  THorse.Get(Base + '/items/:item_id/events', History);
  THorse.Post(Base + '/items/:item_id/start', StartItem);
  THorse.Post(Base + '/items/:item_id/ready', CompleteItem);
  THorse.Post(Base + '/items/:item_id/deliver', DeliverItem);
  THorse.Post(Base + '/items/:item_id/cancel-request', RequestCancel);
  THorse.Post(Base + '/items/:item_id/cancel-authorize', AuthorizeCancel);
  THorse.Post(Base + '/items/:item_id/cancel-deny', DenyCancel);
end;

procedure TProductionController.Board(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Items: TArray<TProductionItem>;
  Item: TProductionItem;
  Data: TJSONArray;
  LimitText: string;
  Limit: Integer;
begin
  Context := TApiRequestContext.Current(Req);
  LimitText := QueryValue(Req, 'limit');
  if LimitText = '' then Limit := 500
  else if not TryStrToInt(LimitText, Limit) then
    raise EResourceValidation.Create('invalid_field:limit');
  Items := TApiScope.Resolve<TGetProductionBoard>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'],
    QueryValue(Req, 'sector_id'), QueryValue(Req, 'status'), Limit, Context.RequestId, Context.RemoteIp);
  Data := TJSONArray.Create;
  for Item in Items do Data.AddElement(ItemJson(Item));
  WriteJson(Res, 200, TJSONObject.Create.AddPair('data', Data));
end;

procedure TProductionController.History(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Events: TArray<TProductionEvent>;
  Event: TProductionEvent;
  Data: TJSONArray;
begin
  Context := TApiRequestContext.Current(Req);
  Events := TApiScope.Resolve<TGetProductionHistory>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'],
    Req.Params['item_id'], Context.RequestId, Context.RemoteIp);
  Data := TJSONArray.Create;
  for Event in Events do Data.AddElement(EventJson(Event));
  WriteJson(Res, 200, TJSONObject.Create.AddPair('data', Data));
end;

procedure TProductionController.StartItem(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
begin
  Context := TApiRequestContext.Current(Req);
  WriteItem(Res, TApiScope.Resolve<TStartProductionItem>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'],
    Req.Params['item_id'], ReadIfMatch(Req), Context.RequestId, Context.RemoteIp));
end;

procedure TProductionController.CompleteItem(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
begin
  Context := TApiRequestContext.Current(Req);
  WriteItem(Res, TApiScope.Resolve<TCompleteProductionItem>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'],
    Req.Params['item_id'], ReadIfMatch(Req), Context.RequestId, Context.RemoteIp));
end;

procedure TProductionController.DeliverItem(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
  Quantity: Int64;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['quantity']);
    Quantity := OptionalInt(Body, 'quantity', 0);
    if (Quantity < 1) or (Quantity > 9999) then
      raise EResourceValidation.Create('invalid_field:quantity');
    WriteItem(Res, TApiScope.Resolve<TDeliverProductionItem>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'],
      Req.Params['item_id'], Integer(Quantity), ReadIfMatch(Req), Context.RequestId, Context.RemoteIp));
  finally
    Body.Free;
  end;
end;

procedure TProductionController.RequestCancel(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
  Reason: string;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['reason']);
    Reason := OptionalText(Body, 'reason');
    WriteItem(Res, TApiScope.Resolve<TRequestProductionCancel>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'],
      Req.Params['item_id'], Reason, ReadIfMatch(Req), Context.RequestId, Context.RemoteIp));
  finally
    Body.Free;
  end;
end;

procedure TProductionController.AuthorizeCancel(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
begin
  Context := TApiRequestContext.Current(Req);
  WriteItem(Res, TApiScope.Resolve<TAuthorizeProductionCancel>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'],
    Req.Params['item_id'], ReadIfMatch(Req), Context.RequestId, Context.RemoteIp));
end;

procedure TProductionController.DenyCancel(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
  Reason: string;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['reason']);
    Reason := OptionalText(Body, 'reason');
    WriteItem(Res, TApiScope.Resolve<TDenyProductionCancel>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'],
      Req.Params['item_id'], Reason, ReadIfMatch(Req), Context.RequestId, Context.RemoteIp));
  finally
    Body.Free;
  end;
end;

end.
