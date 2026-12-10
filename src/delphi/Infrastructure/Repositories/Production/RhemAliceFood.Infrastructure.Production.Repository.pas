unit RhemAliceFood.Infrastructure.Production.Repository;

// Fase D: persistência da produção por item. SQL parametrizado, mesma conexão/transação do
// envio da comanda. O estado comercial (order_items.status) não é alterado por ações do KDS.

interface

uses
  System.SysUtils, System.DateUtils, System.Variants, FireDAC.Comp.Client, FireDAC.Stan.Param, RhemAliceFood.Application.Production.Ports,
  RhemAliceFood.Application.Orders.Ports;

type
  TProductionRepository = class(TInterfacedObject, IProductionRepository)
  private
    FConnection: TFDConnection;
    function NewQuery(const ASql: string): TFDQuery;
    procedure ReadItem(const AQuery: TFDQuery; out AItem: TProductionItem);
    procedure LoadChildren(var AItem: TProductionItem);
  public
    constructor Create(const AConnection: TFDConnection);
    procedure InsertFromSources(const AItems: TArray<TProductionSource>; const AUserId, ATerminalId: string);
    function KitchenEnabled(const AEstablishmentId: string): Boolean;
    procedure SaveKitchenEnabled(const AEstablishmentId: string; const AValue: Boolean);
    function ListBoard(const AEstablishmentId, ASectorId, AStatus: string;
      const ALimit: Integer): TArray<TProductionItem>;
    function Find(const AEstablishmentId, AId: string; out AItem: TProductionItem): Boolean;
    function Lock(const AEstablishmentId, AId: string): Boolean;
    procedure Save(const AItem: TProductionItem; const AExpectedVersion: Integer);
    procedure AddEvent(const AEvent: TProductionEvent);
    function Events(const AEstablishmentId, AItemId: string): TArray<TProductionEvent>;
    function OrderPaid(const AEstablishmentId, AOrderId: string): Boolean;
    procedure MarkCommercialCancelled(const AEstablishmentId, AOrderId, AOrderItemId, AUserId,
      AReason, AAt: string);
  end;

implementation

const
  ItemColumns = 'pi.id, pi.company_id, pi.establishment_id, pi.order_id, pi.order_item_id, ' +
    'oi.product_id, oi.description, oi.note, oi.origin, o.status AS order_status, o.channel, ' +
    't.identification AS table_identification, o.call_number, o.tab_name, o.order_number, o.opened_at, ' +
    'oi.sent_at, pi.status, pi.quantity, pi.delivered_quantity, pi.sector_missing, ' +
    'pi.direct_delivery, pi.production_sector_id, s.name AS sector_name, ' +
    's.attention_minutes, s.critical_minutes, pi.cancel_request_status, pi.cancel_requested_by, ' +
    'pi.cancel_requested_at, pi.cancel_reason, pi.cancel_authorized_by, pi.cancel_authorized_at, ' +
    'pi.cancel_denied_by, pi.cancel_denied_at, pi.cancel_denied_reason, pi.started_at, pi.ready_at, ' +
    'pi.delivered_at, pi.cancelled_at, pi.commercial_resolution, pi.commercial_resolved_by, ' +
    'pi.commercial_resolved_at, pi.commercial_resolution_reason, pi.updated_at, pi.version, o.paid_at';
  ItemFrom = ' FROM production_items pi JOIN order_items oi ON oi.id = pi.order_item_id ' +
    'JOIN orders o ON o.id = pi.order_id LEFT JOIN dining_tables t ON t.id = o.table_id ' +
    'LEFT JOIN production_sectors s ON s.id = pi.production_sector_id';

function NewId: string;
begin
  Result := LowerCase(TGUID.NewGuid.ToString.Substring(1, 36));
end;

function Nullable(const AText: string): Variant;
begin
  if AText = '' then Result := Null else Result := AText;
end;

constructor TProductionRepository.Create(const AConnection: TFDConnection);
begin
  inherited Create;
  FConnection := AConnection;
end;

function TProductionRepository.NewQuery(const ASql: string): TFDQuery;
begin
  Result := TFDQuery.Create(nil);
  Result.Connection := FConnection;
  Result.SQL.Text := ASql;
end;

procedure TProductionRepository.ReadItem(const AQuery: TFDQuery; out AItem: TProductionItem);
begin
  AItem := Default(TProductionItem);
  AItem.Id := AQuery.FieldByName('id').AsString;
  AItem.CompanyId := AQuery.FieldByName('company_id').AsString;
  AItem.EstablishmentId := AQuery.FieldByName('establishment_id').AsString;
  AItem.OrderId := AQuery.FieldByName('order_id').AsString;
  AItem.OrderItemId := AQuery.FieldByName('order_item_id').AsString;
  AItem.ProductId := AQuery.FieldByName('product_id').AsString;
  AItem.ItemDescription := AQuery.FieldByName('description').AsString;
  AItem.Note := AQuery.FieldByName('note').AsString;
  AItem.Origin := AQuery.FieldByName('origin').AsString;
  AItem.OrderStatus := AQuery.FieldByName('order_status').AsString;
  AItem.Channel := AQuery.FieldByName('channel').AsString;
  AItem.TableIdentification := AQuery.FieldByName('table_identification').AsString;
  AItem.CallNumber := AQuery.FieldByName('call_number').AsString;
  AItem.TabName := AQuery.FieldByName('tab_name').AsString;
  AItem.OrderNumber := AQuery.FieldByName('order_number').AsInteger;
  AItem.OpenedAt := AQuery.FieldByName('opened_at').AsString;
  AItem.SentAt := AQuery.FieldByName('sent_at').AsString;
  AItem.Status := AQuery.FieldByName('status').AsString;
  AItem.Quantity := AQuery.FieldByName('quantity').AsInteger;
  AItem.DeliveredQuantity := AQuery.FieldByName('delivered_quantity').AsInteger;
  AItem.SectorMissing := AQuery.FieldByName('sector_missing').AsInteger = 1;
  AItem.DirectDelivery := AQuery.FieldByName('direct_delivery').AsInteger = 1;
  AItem.SectorId := AQuery.FieldByName('production_sector_id').AsString;
  AItem.SectorName := AQuery.FieldByName('sector_name').AsString;
  if AQuery.FieldByName('attention_minutes').IsNull then
    AItem.AttentionMinutes := 15
  else
    AItem.AttentionMinutes := AQuery.FieldByName('attention_minutes').AsInteger;
  if AQuery.FieldByName('critical_minutes').IsNull then
    AItem.CriticalMinutes := 25
  else
    AItem.CriticalMinutes := AQuery.FieldByName('critical_minutes').AsInteger;
  AItem.CancelRequestStatus := AQuery.FieldByName('cancel_request_status').AsString;
  AItem.CancelRequestedBy := AQuery.FieldByName('cancel_requested_by').AsString;
  AItem.CancelRequestedAt := AQuery.FieldByName('cancel_requested_at').AsString;
  AItem.CancelReason := AQuery.FieldByName('cancel_reason').AsString;
  AItem.CancelAuthorizedBy := AQuery.FieldByName('cancel_authorized_by').AsString;
  AItem.CancelAuthorizedAt := AQuery.FieldByName('cancel_authorized_at').AsString;
  AItem.CancelDeniedBy := AQuery.FieldByName('cancel_denied_by').AsString;
  AItem.CancelDeniedAt := AQuery.FieldByName('cancel_denied_at').AsString;
  AItem.CancelDeniedReason := AQuery.FieldByName('cancel_denied_reason').AsString;
  AItem.StartedAt := AQuery.FieldByName('started_at').AsString;
  AItem.ReadyAt := AQuery.FieldByName('ready_at').AsString;
  AItem.DeliveredAt := AQuery.FieldByName('delivered_at').AsString;
  AItem.CancelledAt := AQuery.FieldByName('cancelled_at').AsString;
  AItem.CommercialResolution := AQuery.FieldByName('commercial_resolution').AsString;
  AItem.CommercialResolvedBy := AQuery.FieldByName('commercial_resolved_by').AsString;
  AItem.CommercialResolvedAt := AQuery.FieldByName('commercial_resolved_at').AsString;
  AItem.CommercialResolutionReason := AQuery.FieldByName('commercial_resolution_reason').AsString;
  AItem.UpdatedAt := AQuery.FieldByName('updated_at').AsString;
  AItem.Version := AQuery.FieldByName('version').AsInteger;
  AItem.OrderPaid := not AQuery.FieldByName('paid_at').IsNull;
  LoadChildren(AItem);
end;

procedure TProductionRepository.LoadChildren(var AItem: TProductionItem);
var
  Q: TFDQuery;
  Child: TProductionChild;
begin
  AItem.Children := nil;
  Q := NewQuery('SELECT description, kind, note, quantity FROM order_items ' +
    'WHERE parent_item_id = :parent AND status <> ''cancelled'' ORDER BY line_number');
  try
    Q.ParamByName('parent').AsString := AItem.OrderItemId;
    Q.Open;
    while not Q.Eof do
    begin
      Child := Default(TProductionChild);
      Child.Description := Q.FieldByName('description').AsString;
      Child.Kind := Q.FieldByName('kind').AsString;
      Child.Note := Q.FieldByName('note').AsString;
      Child.Quantity := Q.FieldByName('quantity').AsInteger;
      AItem.Children := AItem.Children + [Child];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TProductionRepository.KitchenEnabled(const AEstablishmentId: string): Boolean;
begin
  Result := FConnection.ExecSQLScalar('SELECT kitchen_flow FROM establishments WHERE id = :e',
    [AEstablishmentId]) = 1;
end;

procedure TProductionRepository.SaveKitchenEnabled(const AEstablishmentId: string; const AValue: Boolean);
begin
  FConnection.ExecSQL('UPDATE establishments SET kitchen_flow = :v WHERE id = :e', [Ord(AValue), AEstablishmentId]);
end;

procedure TProductionRepository.InsertFromSources(const AItems: TArray<TProductionSource>;
  const AUserId, ATerminalId: string);
var
  Source: TProductionSource;
  Sector, Id, Status, At: string;
  Requires: Integer;
  Direct: Boolean;
  Event: TProductionEvent;
  Q: TFDQuery;
begin
  for Source in AItems do
  begin
    // Filial sem processo de cozinha: o item enviado nao gera fila de producao.
    if not KitchenEnabled(Source.EstablishmentId) then
      Continue;
    Q := NewQuery('SELECT p.requires_preparation, (SELECT FIRST 1 sc.production_sector_id ' +
      'FROM sector_categories sc JOIN production_sectors s ON s.id = sc.production_sector_id ' +
      'WHERE sc.establishment_id = :e AND sc.category_id = p.category_id AND s.active = 1) AS sector_id ' +
      'FROM products p WHERE p.id = :id AND p.company_id = :c');
    try
      Q.ParamByName('e').AsString := Source.EstablishmentId;
      Q.ParamByName('id').AsString := Source.ProductId;
      Q.ParamByName('c').AsString := Source.CompanyId;
      Q.Open;
      if Q.Eof then
        raise Exception.Create('production_product_not_found');
      Sector := Q.FieldByName('sector_id').AsString;
      Requires := Q.FieldByName('requires_preparation').AsInteger;
    finally
      Q.Free;
    end;

    Direct := (Sector = '') and (Requires = 0);
    if Direct then Status := 'ready' else Status := 'waiting';
    At := Source.SentAt;
    if At = '' then At := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"',
      TTimeZone.Local.ToUniversalTime(Now));

    Q := NewQuery('SELECT id FROM production_items WHERE order_item_id = :item');
    try
      Q.ParamByName('item').AsString := Source.OrderItemId;
      Q.Open;
      if not Q.Eof then Continue;
    finally
      Q.Free;
    end;

    Id := NewId;
    Q := NewQuery('INSERT INTO production_items (id, company_id, establishment_id, order_id, ' +
      'order_item_id, production_sector_id, status, quantity, delivered_quantity, sector_missing, ' +
      'direct_delivery, cancel_request_status, ready_at, version) VALUES (:id, :company, :est, :order, ' +
      ':item, :sector, :status, :quantity, 0, :missing, :direct, ''none'', :ready, 1)');
    try
      Q.ParamByName('id').AsString := Id;
      Q.ParamByName('company').AsString := Source.CompanyId;
      Q.ParamByName('est').AsString := Source.EstablishmentId;
      Q.ParamByName('order').AsString := Source.OrderId;
      Q.ParamByName('item').AsString := Source.OrderItemId;
      if Sector = '' then Q.ParamByName('sector').Clear else Q.ParamByName('sector').AsString := Sector;
      Q.ParamByName('status').AsString := Status;
      Q.ParamByName('quantity').AsInteger := Source.Quantity;
      Q.ParamByName('missing').AsInteger := Ord((Sector = '') and (Requires = 1));
      Q.ParamByName('direct').AsInteger := Ord(Direct);
      if Direct then Q.ParamByName('ready').AsString := At else Q.ParamByName('ready').Clear;
      Q.ExecSQL;
    finally
      Q.Free;
    end;
    Event := Default(TProductionEvent);
    Event.CompanyId := Source.CompanyId;
    Event.EstablishmentId := Source.EstablishmentId;
    Event.OrderId := Source.OrderId;
    Event.OrderItemId := Source.OrderItemId;
    Event.ProductionItemId := Id;
    Event.SectorId := Sector;
    Event.EventType := 'created';
    Event.ToStatus := Status;
    Event.Quantity := Source.Quantity;
    Event.ActorId := AUserId;
    Event.Terminal := ATerminalId;
    Event.OccurredAt := At;
    AddEvent(Event);
  end;
end;

function TProductionRepository.ListBoard(const AEstablishmentId, ASectorId, AStatus: string;
  const ALimit: Integer): TArray<TProductionItem>;
var
  Q: TFDQuery;
  Item: TProductionItem;
  Sql: string;
begin
  Sql := 'SELECT ' + ItemColumns + ItemFrom + ' WHERE pi.establishment_id = :e';
  if (AStatus = '') or (AStatus = 'active') then
    Sql := Sql + ' AND pi.status IN (''waiting'',''preparing'',''ready'')'
  else if AStatus <> 'all' then
    Sql := Sql + ' AND pi.status = :status';
  if ASectorId = 'unassigned' then
    Sql := Sql + ' AND pi.sector_missing = 1'
  else if ASectorId <> '' then
    Sql := Sql + ' AND pi.production_sector_id = :sector';
  Sql := Sql + ' ORDER BY CASE pi.status WHEN ''waiting'' THEN 0 WHEN ''preparing'' THEN 1 ELSE 2 END, ' +
    'COALESCE(oi.sent_at, o.opened_at), pi.id FETCH FIRST ' + IntToStr(ALimit) + ' ROWS ONLY';
  Q := NewQuery(Sql);
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    if (AStatus <> '') and (AStatus <> 'active') and (AStatus <> 'all') then
      Q.ParamByName('status').AsString := AStatus;
    if (ASectorId <> '') and (ASectorId <> 'unassigned') then
      Q.ParamByName('sector').AsString := ASectorId;
    Q.Open;
    Result := nil;
    while not Q.Eof do
    begin
      ReadItem(Q, Item);
      Result := Result + [Item];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TProductionRepository.Find(const AEstablishmentId, AId: string; out AItem: TProductionItem): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewQuery('SELECT ' + ItemColumns + ItemFrom + ' WHERE pi.establishment_id = :e AND pi.id = :id');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('id').AsString := AId;
    Q.Open;
    Result := not Q.Eof;
    if Result then ReadItem(Q, AItem);
  finally
    Q.Free;
  end;
end;

function TProductionRepository.Lock(const AEstablishmentId, AId: string): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewQuery('SELECT id FROM production_items WHERE establishment_id = :e AND id = :id WITH LOCK');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('id').AsString := AId;
    Q.Open;
    Result := not Q.Eof;
  finally
    Q.Free;
  end;
end;

procedure TProductionRepository.Save(const AItem: TProductionItem; const AExpectedVersion: Integer);
var
  Q: TFDQuery;
begin
  Q := NewQuery('UPDATE production_items SET status = :status, delivered_quantity = :delivered, ' +
    'cancel_request_status = :cancel_status, cancel_requested_by = :requested_by, ' +
    'cancel_requested_at = :requested_at, cancel_reason = :cancel_reason, ' +
    'cancel_authorized_by = :authorized_by, cancel_authorized_at = :authorized_at, ' +
    'cancel_denied_by = :denied_by, cancel_denied_at = :denied_at, cancel_denied_reason = :denied_reason, ' +
    'started_at = :started, ready_at = :ready, delivered_at = :delivered_at, cancelled_at = :cancelled_at, ' +
    'commercial_resolution = :commercial_resolution, commercial_resolved_by = :commercial_resolved_by, ' +
    'commercial_resolved_at = :commercial_resolved_at, commercial_resolution_reason = :commercial_reason, ' +
    'version = version + 1, updated_at = utc_now() WHERE id = :id AND establishment_id = :e ' +
    'AND version = :expected');
  try
    Q.ParamByName('status').AsString := AItem.Status;
    Q.ParamByName('delivered').AsInteger := AItem.DeliveredQuantity;
    Q.ParamByName('cancel_status').AsString := AItem.CancelRequestStatus;
    Q.ParamByName('requested_by').Value := Nullable(AItem.CancelRequestedBy);
    Q.ParamByName('requested_at').Value := Nullable(AItem.CancelRequestedAt);
    Q.ParamByName('cancel_reason').Value := Nullable(AItem.CancelReason);
    Q.ParamByName('authorized_by').Value := Nullable(AItem.CancelAuthorizedBy);
    Q.ParamByName('authorized_at').Value := Nullable(AItem.CancelAuthorizedAt);
    Q.ParamByName('denied_by').Value := Nullable(AItem.CancelDeniedBy);
    Q.ParamByName('denied_at').Value := Nullable(AItem.CancelDeniedAt);
    Q.ParamByName('denied_reason').Value := Nullable(AItem.CancelDeniedReason);
    Q.ParamByName('started').Value := Nullable(AItem.StartedAt);
    Q.ParamByName('ready').Value := Nullable(AItem.ReadyAt);
    Q.ParamByName('delivered_at').Value := Nullable(AItem.DeliveredAt);
    Q.ParamByName('cancelled_at').Value := Nullable(AItem.CancelledAt);
    Q.ParamByName('commercial_resolution').AsString := AItem.CommercialResolution;
    Q.ParamByName('commercial_resolved_by').Value := Nullable(AItem.CommercialResolvedBy);
    Q.ParamByName('commercial_resolved_at').Value := Nullable(AItem.CommercialResolvedAt);
    Q.ParamByName('commercial_reason').Value := Nullable(AItem.CommercialResolutionReason);
    Q.ParamByName('id').AsString := AItem.Id;
    Q.ParamByName('e').AsString := AItem.EstablishmentId;
    Q.ParamByName('expected').AsInteger := AExpectedVersion;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

procedure TProductionRepository.AddEvent(const AEvent: TProductionEvent);
var
  Q: TFDQuery;
begin
  Q := NewQuery('INSERT INTO production_events (id, company_id, establishment_id, order_id, ' +
    'order_item_id, production_item_id, production_sector_id, event_type, from_status, to_status, ' +
    'quantity, waste_quantity, actor_id, terminal, reason, occurred_at) VALUES (:id, :company, :est, :order, ' +
    ':item, :production, :sector, :event, :from, :to, :quantity, :waste, :actor, :terminal, :reason, :at)');
  try
    Q.ParamByName('id').AsString := NewId;
    Q.ParamByName('company').AsString := AEvent.CompanyId;
    Q.ParamByName('est').AsString := AEvent.EstablishmentId;
    Q.ParamByName('order').AsString := AEvent.OrderId;
    Q.ParamByName('item').AsString := AEvent.OrderItemId;
    Q.ParamByName('production').AsString := AEvent.ProductionItemId;
    Q.ParamByName('sector').Value := Nullable(AEvent.SectorId);
    Q.ParamByName('event').AsString := AEvent.EventType;
    Q.ParamByName('from').Value := Nullable(AEvent.FromStatus);
    Q.ParamByName('to').Value := Nullable(AEvent.ToStatus);
    Q.ParamByName('quantity').AsInteger := AEvent.Quantity;
    Q.ParamByName('waste').AsInteger := AEvent.WasteQuantity;
    Q.ParamByName('actor').Value := Nullable(AEvent.ActorId);
    Q.ParamByName('terminal').Value := Nullable(AEvent.Terminal);
    Q.ParamByName('reason').Value := Nullable(AEvent.Reason);
    Q.ParamByName('at').AsString := AEvent.OccurredAt;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

function TProductionRepository.Events(const AEstablishmentId, AItemId: string): TArray<TProductionEvent>;
var
  Q: TFDQuery;
  Event: TProductionEvent;
begin
  Q := NewQuery('SELECT id, company_id, establishment_id, order_id, order_item_id, production_item_id, ' +
    'production_sector_id, event_type, from_status, to_status, quantity, waste_quantity, actor_id, ' +
    'terminal, reason, occurred_at FROM production_events WHERE establishment_id = :e AND production_item_id = :item ' +
    'ORDER BY seq');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('item').AsString := AItemId;
    Q.Open;
    Result := nil;
    while not Q.Eof do
    begin
      Event := Default(TProductionEvent);
      Event.Id := Q.FieldByName('id').AsString;
      Event.CompanyId := Q.FieldByName('company_id').AsString;
      Event.EstablishmentId := Q.FieldByName('establishment_id').AsString;
      Event.OrderId := Q.FieldByName('order_id').AsString;
      Event.OrderItemId := Q.FieldByName('order_item_id').AsString;
      Event.ProductionItemId := Q.FieldByName('production_item_id').AsString;
      Event.SectorId := Q.FieldByName('production_sector_id').AsString;
      Event.EventType := Q.FieldByName('event_type').AsString;
      Event.FromStatus := Q.FieldByName('from_status').AsString;
      Event.ToStatus := Q.FieldByName('to_status').AsString;
      Event.Quantity := Q.FieldByName('quantity').AsInteger;
      Event.WasteQuantity := Q.FieldByName('waste_quantity').AsInteger;
      Event.ActorId := Q.FieldByName('actor_id').AsString;
      Event.Terminal := Q.FieldByName('terminal').AsString;
      Event.Reason := Q.FieldByName('reason').AsString;
      Event.OccurredAt := Q.FieldByName('occurred_at').AsString;
      Result := Result + [Event];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TProductionRepository.OrderPaid(const AEstablishmentId, AOrderId: string): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewQuery('SELECT status FROM orders WHERE establishment_id = :e AND id = :id');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('id').AsString := AOrderId;
    Q.Open;
    Result := (not Q.Eof) and (Q.FieldByName('status').AsString = 'paid');
  finally
    Q.Free;
  end;
end;

procedure TProductionRepository.MarkCommercialCancelled(const AEstablishmentId, AOrderId, AOrderItemId,
  AUserId, AReason, AAt: string);
var
  Q: TFDQuery;
  OldStatus, NewStatus, CompanyId, ProductionId, SectorId: string;
  Quantity: Integer;
begin
  Q := NewQuery('SELECT id, company_id, production_sector_id, status, quantity FROM production_items ' +
    'WHERE establishment_id = :e AND order_item_id = :item');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('item').AsString := AOrderItemId;
    Q.Open;
    if Q.Eof then Exit;
    ProductionId := Q.FieldByName('id').AsString;
    CompanyId := Q.FieldByName('company_id').AsString;
    SectorId := Q.FieldByName('production_sector_id').AsString;
    OldStatus := Q.FieldByName('status').AsString;
    Quantity := Q.FieldByName('quantity').AsInteger;
  finally
    Q.Free;
  end;
  // Item já entregue mantém o registro de preparo/entrega; o cancelamento comercial não o
  // reescreve como cancelado. O evento registra o estado real preservado.
  NewStatus := 'cancelled';
  if OldStatus = 'delivered' then
    NewStatus := 'delivered'
  else
  begin
    Q := NewQuery('UPDATE production_items SET status = ''cancelled'', cancelled_at = :at, ' +
      'updated_at = utc_now(), version = version + 1 WHERE establishment_id = :e AND order_item_id = :item');
    try
      Q.ParamByName('at').AsString := AAt;
      Q.ParamByName('e').AsString := AEstablishmentId;
      Q.ParamByName('item').AsString := AOrderItemId;
      Q.ExecSQL;
    finally
      Q.Free;
    end;
  end;
  Q := NewQuery('INSERT INTO production_events (id, company_id, establishment_id, order_id, ' +
    'order_item_id, production_item_id, production_sector_id, event_type, from_status, to_status, ' +
    'quantity, waste_quantity, actor_id, terminal, reason, occurred_at) VALUES (:id, :company, :est, :order, ' +
    ':item, :production, :sector, ''commercial_cancelled'', :from, :to, :quantity, 0, :actor, NULL, :reason, :at)');
  try
    Q.ParamByName('id').AsString := NewId;
    Q.ParamByName('company').AsString := CompanyId;
    Q.ParamByName('est').AsString := AEstablishmentId;
    Q.ParamByName('order').AsString := AOrderId;
    Q.ParamByName('item').AsString := AOrderItemId;
    Q.ParamByName('production').AsString := ProductionId;
    Q.ParamByName('sector').Value := Nullable(SectorId);
    Q.ParamByName('from').AsString := OldStatus;
    Q.ParamByName('to').AsString := NewStatus;
    Q.ParamByName('quantity').AsInteger := Quantity;
    Q.ParamByName('actor').Value := Nullable(AUserId);
    Q.ParamByName('reason').Value := Nullable(AReason);
    Q.ParamByName('at').AsString := AAt;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;
end.
