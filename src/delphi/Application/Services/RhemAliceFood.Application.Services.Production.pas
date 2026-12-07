unit RhemAliceFood.Application.Services.Production;

// Fase D: produção por item/estação, independente do estado comercial. Transações curtas,
// autorização no servidor, lock do item e evento na mesma transação. O pagamento não altera
// produção; o KDS não altera o estado financeiro/fiscal.
interface

uses
  RhemAliceFood.Application.Core.Access,
  System.SysUtils, System.DateUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Services.Security, RhemAliceFood.Application.Services.Records,
  RhemAliceFood.Application.Services.Orders, RhemAliceFood.Domain.Exceptions,
  RhemAliceFood.Domain.Rules.Resources, RhemAliceFood.Domain.Rules.Production;

type
  TProductionChild = record
    Description, Kind, Note: string;
    Quantity: Integer;
  end;

  TProductionEvent = record
    Id, CompanyId, EstablishmentId, OrderId, OrderItemId, ProductionItemId, SectorId,
    EventType, FromStatus, ToStatus, ActorId, Terminal, Reason, OccurredAt: string;
    Quantity, WasteQuantity: Integer;
  end;

  TProductionItem = record
    Id, CompanyId, EstablishmentId, OrderId, OrderItemId, ProductId, ItemDescription, Note, Origin: string;
    OrderStatus, Channel, TableIdentification, CallNumber, SectorId, SectorName: string;
    Status, CancelRequestStatus, CancelRequestedBy, CancelRequestedAt, CancelReason,
    CancelAuthorizedBy, CancelAuthorizedAt, CancelDeniedBy, CancelDeniedAt, CancelDeniedReason: string;
    CommercialResolution, CommercialResolvedBy, CommercialResolvedAt, CommercialResolutionReason: string;
    OpenedAt, SentAt, StartedAt, ReadyAt, DeliveredAt, CancelledAt, UpdatedAt: string;
    OrderNumber, Quantity, DeliveredQuantity, AttentionMinutes, CriticalMinutes, Version: Integer;
    SectorMissing, DirectDelivery, OrderPaid: Boolean;
    Children: TArray<TProductionChild>;
    function DeliveryText: string;
  end;

  EProductionConflict = class(Exception);

  IProductionRepository = interface
    ['{D8C4A1F2-7E35-4B60-9C21-5A7D3E8F1B46}']
    procedure InsertFromSources(const AItems: TArray<TProductionSource>; const AUserId, ATerminalId: string);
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

  TProductionService = class
  private
    FWork: IUnitOfWork;
    FRepository: IProductionRepository;
    FRecords: IRecordRepository;
    FAuthorizer: IAuthorizer;
    FSecurity: TSecurityService;
    function Start(const AToken, AEstablishmentId, APermission, ARequestId, AOrigin: string): TAccessContext;
    procedure Fail(const E: Exception);
    function LoadLocked(const AContext: TAccessContext; const AId: string): TProductionItem;
    procedure CheckVersion(const AItem: TProductionItem; const AExpected: Integer);
    procedure Touch(var AItem: TProductionItem; const AExpected: Integer; const AAction, AFrom, ATo,
      AAt: string; const AContext: TAccessContext; const AQuantity: Integer;
      const AReason: string = ''; const AWaste: Integer = 0);
    function Reload(const AContext: TAccessContext; const AId: string): TProductionItem;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IProductionRepository;
      const ARecords: IRecordRepository; const AAuthorizer: IAuthorizer; ASecurity: TSecurityService);
    destructor Destroy; override;
    function Board(const AToken, AEstablishmentId, ASectorId, AStatus: string; const ALimit: Integer;
      const ARequestId, AOrigin: string): TArray<TProductionItem>;
    function History(const AToken, AEstablishmentId, AItemId, ARequestId, AOrigin: string): TArray<TProductionEvent>;
    function StartItem(const AToken, AEstablishmentId, AId: string; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string): TProductionItem;
    function CompleteItem(const AToken, AEstablishmentId, AId: string; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string): TProductionItem;
    function DeliverItem(const AToken, AEstablishmentId, AId: string; const AQuantity,
      AExpectedVersion: Integer; const ARequestId, AOrigin: string): TProductionItem;
    function RequestCancel(const AToken, AEstablishmentId, AId, AReason: string;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TProductionItem;
    function AuthorizeCancel(const AToken, AEstablishmentId, AId: string; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string): TProductionItem;
    function DenyCancel(const AToken, AEstablishmentId, AId, AReason: string;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TProductionItem;
  end;

  IProductionServiceFactory = interface
    ['{A6F3D8C1-5B24-4E70-8D19-2C6A4F9B7E53}']
    function CreateProductionService: TProductionService;
  end;

  // Fila chamada por TOrderService na mesma conexão/transação do envio.
  TKitchenProductionQueue = class(TInterfacedObject, IOrderProductionQueue)
  private
    FRepository: IProductionRepository;
  public
    constructor Create(const ARepository: IProductionRepository);
    procedure OrderSent(const AItems: TArray<TProductionSource>; const AUserId, ATerminalId: string);
    procedure ItemCancelled(const AEstablishmentId, AOrderId, AItemId, AUserId, AReason, AAt: string);
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors;

function UtcNowText: string;
begin
  Result := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"', TTimeZone.Local.ToUniversalTime(Now));
end;

function TProductionItem.DeliveryText: string;
begin
  if DeliveredQuantity <= 0 then
    Result := 'pending'
  else if DeliveredQuantity < Quantity then
    Result := 'partial'
  else
    Result := 'delivered';
end;

constructor TProductionService.Create(const AWork: IUnitOfWork; const ARepository: IProductionRepository;
  const ARecords: IRecordRepository; const AAuthorizer: IAuthorizer; ASecurity: TSecurityService);
begin
  inherited Create;
  FWork := AWork;
  FRepository := ARepository;
  FRecords := ARecords;
  FAuthorizer := AAuthorizer;
  FSecurity := ASecurity;
end;

destructor TProductionService.Destroy;
begin
  FSecurity.Free;
  inherited;
end;

procedure TProductionService.Fail(const E: Exception);
begin
  if not FWork.IsActive then Exit;
  if (E is EAccessForbidden) or (E is ESessionDenied) or (E is ERecordNotFound) or
    (E is EDomainValidation) or (E is EProductionConflict) then
    FWork.Rollback
  else
    FWork.Rollback;
end;

function TProductionService.Start(const AToken, AEstablishmentId, APermission, ARequestId,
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

function TProductionService.LoadLocked(const AContext: TAccessContext; const AId: string): TProductionItem;
begin
  if not IsCanonicalId(LowerCase(AId)) or not FRepository.Lock(AContext.Scope.EstablishmentId, LowerCase(AId)) or
    not FRepository.Find(AContext.Scope.EstablishmentId, LowerCase(AId), Result) then
    raise ERecordNotFound.Create('not_found');
end;

procedure TProductionService.CheckVersion(const AItem: TProductionItem; const AExpected: Integer);
begin
  if AExpected <> AItem.Version then
    raise EVersionConflict.Create('version_conflict');
end;

procedure TProductionService.Touch(var AItem: TProductionItem; const AExpected: Integer; const AAction, AFrom,
  ATo, AAt: string; const AContext: TAccessContext; const AQuantity: Integer; const AReason: string;
  const AWaste: Integer);
var
  Event: TProductionEvent;
begin
  AItem.UpdatedAt := AAt;
  FRepository.Save(AItem, AExpected);
  Inc(AItem.Version);
  Event := Default(TProductionEvent);
  Event.CompanyId := AItem.CompanyId;
  Event.EstablishmentId := AItem.EstablishmentId;
  Event.OrderId := AItem.OrderId;
  Event.OrderItemId := AItem.OrderItemId;
  Event.ProductionItemId := AItem.Id;
  Event.SectorId := AItem.SectorId;
  Event.EventType := AAction;
  Event.FromStatus := AFrom;
  Event.ToStatus := ATo;
  Event.Quantity := AQuantity;
  Event.WasteQuantity := AWaste;
  Event.ActorId := AContext.Identity.UserId;
  // Não há identidade de dispositivo confiável nas rotas Web: registra a sessão responsável,
  // sem usar IP nem inventar um terminal físico. O hash já é o identificador interno da sessão.
  if AContext.Identity.TokenHash <> '' then
    Event.Terminal := 'session:' + Copy(AContext.Identity.TokenHash, 1, 12)
  else
    Event.Terminal := '';
  Event.Reason := AReason;
  Event.OccurredAt := AAt;
  FRepository.AddEvent(Event);
end;

function TProductionService.Reload(const AContext: TAccessContext; const AId: string): TProductionItem;
begin
  if not FRepository.Find(AContext.Scope.EstablishmentId, AId, Result) then
    raise ERecordNotFound.Create('not_found');
  FWork.Commit;
end;

function TProductionService.Board(const AToken, AEstablishmentId, ASectorId, AStatus: string;
  const ALimit: Integer; const ARequestId, AOrigin: string): TArray<TProductionItem>;
var
  Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'production.read', ARequestId, AOrigin);
  try
    if (AStatus <> '') and (AStatus <> 'active') and (AStatus <> 'all') then
      TProductionRules.ParseStatus(AStatus);
    if (ALimit < 1) or (ALimit > 500) then
      raise EDomainValidation.Create('invalid_field:limit');
    if (ASectorId <> '') and (ASectorId <> 'unassigned') and not IsCanonicalId(LowerCase(ASectorId)) then
      raise EDomainValidation.Create('invalid_field:sector_id');
    Result := FRepository.ListBoard(Context.Scope.EstablishmentId, LowerCase(ASectorId), AStatus, ALimit);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TProductionService.History(const AToken, AEstablishmentId, AItemId, ARequestId,
  AOrigin: string): TArray<TProductionEvent>;
var
  Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'production.read', ARequestId, AOrigin);
  try
    if not IsCanonicalId(LowerCase(AItemId)) then
      raise EDomainValidation.Create('invalid_field:item_id');
    Result := FRepository.Events(Context.Scope.EstablishmentId, LowerCase(AItemId));
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TProductionService.StartItem(const AToken, AEstablishmentId, AId: string;
  const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TProductionItem;
var
  Context: TAccessContext;
  Item: TProductionItem;
  Old, At: string;
begin
  Context := Start(AToken, AEstablishmentId, 'production.start', ARequestId, AOrigin);
  try
    Item := LoadLocked(Context, AId);
    // Repetição idempotente: já está em preparação.
    if Item.Status = TProductionRules.StatusText(psPreparing) then
      Exit(Reload(Context, Item.Id));
    CheckVersion(Item, AExpectedVersion);
    if Item.SectorMissing then
      raise EProductionConflict.Create('sector_missing');
    if not TProductionRules.CanStart(TProductionRules.ParseStatus(Item.Status)) then
      raise EProductionConflict.Create('invalid_transition');
    Old := Item.Status;
    At := UtcNowText;
    Item.Status := TProductionRules.StatusText(psPreparing);
    Item.StartedAt := At;
    Touch(Item, AExpectedVersion, 'started', Old, Item.Status, At, Context, Item.Quantity);
    Result := Reload(Context, Item.Id);
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TProductionService.CompleteItem(const AToken, AEstablishmentId, AId: string;
  const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TProductionItem;
var
  Context: TAccessContext;
  Item: TProductionItem;
  Old, At: string;
begin
  Context := Start(AToken, AEstablishmentId, 'production.complete', ARequestId, AOrigin);
  try
    Item := LoadLocked(Context, AId);
    if Item.Status = TProductionRules.StatusText(psReady) then
      Exit(Reload(Context, Item.Id));
    CheckVersion(Item, AExpectedVersion);
    if not TProductionRules.CanComplete(TProductionRules.ParseStatus(Item.Status)) then
      raise EProductionConflict.Create('invalid_transition');
    At := UtcNowText;
    Old := Item.Status;
    Item.Status := TProductionRules.StatusText(psReady);
    Item.ReadyAt := At;
    Touch(Item, AExpectedVersion, 'ready', Old, Item.Status, At, Context, Item.Quantity);
    Result := Reload(Context, Item.Id);
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TProductionService.DeliverItem(const AToken, AEstablishmentId, AId: string; const AQuantity,
  AExpectedVersion: Integer; const ARequestId, AOrigin: string): TProductionItem;
var
  Context: TAccessContext;
  Item: TProductionItem;
  Remaining: Integer;
  Old, At: string;
begin
  Context := Start(AToken, AEstablishmentId, 'production.delivery.confirm', ARequestId, AOrigin);
  try
    Item := LoadLocked(Context, AId);
    CheckVersion(Item, AExpectedVersion);
    if not TProductionRules.CanDeliver(TProductionRules.ParseStatus(Item.Status)) then
      raise EProductionConflict.Create('invalid_transition');
    Remaining := Item.Quantity - Item.DeliveredQuantity;
    if AQuantity <= 0 then
      raise EDomainValidation.Create('invalid_field:quantity');
    if AQuantity > Remaining then
      raise EDomainValidation.Create('quantity_exceeds_remaining');
    At := UtcNowText;
    Old := Item.Status;
    Item.DeliveredQuantity := Item.DeliveredQuantity + AQuantity;
    if Item.DeliveredQuantity >= Item.Quantity then
    begin
      Item.Status := TProductionRules.StatusText(psDelivered);
      Item.DeliveredAt := At;
    end;
    Touch(Item, AExpectedVersion, 'delivered', Old, Item.Status, At, Context, AQuantity);
    Result := Reload(Context, Item.Id);
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TProductionService.RequestCancel(const AToken, AEstablishmentId, AId, AReason: string;
  const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TProductionItem;
var
  Context: TAccessContext;
  Item: TProductionItem;
  Old, At: string;
begin
  Context := Start(AToken, AEstablishmentId, 'production.cancel.request', ARequestId, AOrigin);
  try
    Item := LoadLocked(Context, AId);
    if Item.CancelRequestStatus = 'pending' then
      Exit(Reload(Context, Item.Id));
    CheckVersion(Item, AExpectedVersion);
    if Length(Trim(AReason)) < 3 then
      raise EDomainValidation.Create('required_field:reason');
    if not TProductionRules.CanRequestCancel(TProductionRules.ParseStatus(Item.Status)) then
      raise EProductionConflict.Create('invalid_transition');
    if FRepository.OrderPaid(Item.EstablishmentId, Item.OrderId) then
      raise EProductionConflict.Create('order_paid');
    At := UtcNowText;
    Old := Item.Status;
    Item.CancelRequestStatus := 'pending';
    Item.CancelRequestedBy := Context.Identity.UserId;
    Item.CancelRequestedAt := At;
    Item.CancelReason := Trim(AReason);
    Touch(Item, AExpectedVersion, 'cancel_requested', Old, Item.Status, At, Context, Item.Quantity, Item.CancelReason);
    Result := Reload(Context, Item.Id);
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TProductionService.AuthorizeCancel(const AToken, AEstablishmentId, AId: string;
  const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TProductionItem;
var
  Context: TAccessContext;
  Item: TProductionItem;
  Old, At: string;
  Waste: Integer;
begin
  Context := Start(AToken, AEstablishmentId, 'production.cancel.authorize', ARequestId, AOrigin);
  try
    Item := LoadLocked(Context, AId);
    if (Item.Status = TProductionRules.StatusText(psCancelled)) and
      (Item.CancelRequestStatus = 'authorized') then
      Exit(Reload(Context, Item.Id));
    CheckVersion(Item, AExpectedVersion);
    if Item.CancelRequestStatus <> 'pending' then
      raise EProductionConflict.Create('cancel_not_requested');
    if FRepository.OrderPaid(Item.EstablishmentId, Item.OrderId) then
      raise EProductionConflict.Create('order_paid');
    if not TProductionRules.CanAuthorizeCancel(TProductionRules.ParseStatus(Item.Status)) then
      raise EProductionConflict.Create('invalid_transition');
    At := UtcNowText;
    Old := Item.Status;
    if (Old = TProductionRules.StatusText(psPreparing)) or (Old = TProductionRules.StatusText(psReady)) then
      Waste := Item.Quantity
    else
      Waste := 0;
    Item.Status := TProductionRules.StatusText(psCancelled);
    Item.CancelRequestStatus := 'authorized';
    Item.CancelAuthorizedBy := Context.Identity.UserId;
    Item.CancelAuthorizedAt := At;
    Item.CancelledAt := At;
    // O item comercial não é alterado aqui; a comanda fica com pendência até a regularização.
    Item.CommercialResolution := 'pending';
    Touch(Item, AExpectedVersion, 'cancel_authorized', Old, Item.Status, At, Context, Item.Quantity, Item.CancelReason, Waste);
    Result := Reload(Context, Item.Id);
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TProductionService.DenyCancel(const AToken, AEstablishmentId, AId, AReason: string;
  const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TProductionItem;
var
  Context: TAccessContext;
  Item: TProductionItem;
  Old, At: string;
begin
  Context := Start(AToken, AEstablishmentId, 'production.cancel.authorize', ARequestId, AOrigin);
  try
    Item := LoadLocked(Context, AId);
    CheckVersion(Item, AExpectedVersion);
    if Item.CancelRequestStatus <> 'pending' then
      raise EProductionConflict.Create('cancel_not_requested');
    At := UtcNowText;
    Old := Item.Status;
    Item.CancelRequestStatus := 'denied';
    Item.CancelDeniedBy := Context.Identity.UserId;
    Item.CancelDeniedAt := At;
    Item.CancelDeniedReason := Trim(AReason);
    Touch(Item, AExpectedVersion, 'cancel_denied', Old, Item.Status, At, Context, Item.Quantity, Trim(AReason));
    Result := Reload(Context, Item.Id);
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

constructor TKitchenProductionQueue.Create(const ARepository: IProductionRepository);
begin
  inherited Create;
  FRepository := ARepository;
end;

procedure TKitchenProductionQueue.OrderSent(const AItems: TArray<TProductionSource>; const AUserId, ATerminalId: string);
begin
  if Length(AItems) > 0 then
    FRepository.InsertFromSources(AItems, AUserId, ATerminalId);
end;

procedure TKitchenProductionQueue.ItemCancelled(const AEstablishmentId, AOrderId, AItemId, AUserId, AReason,
  AAt: string);
begin
  FRepository.MarkCommercialCancelled(AEstablishmentId, AOrderId, AItemId, AUserId, AReason, AAt);
end;

end.
