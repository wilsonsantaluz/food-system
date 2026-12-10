unit RhemAliceFood.Application.Production.Services;

// Serviços da produção por filial. Cadastros de setores e do destino das categorias
// (production_sectors.read/write). TProductionService é o KDS: quadro, histórico e as
// transições do item (iniciar, pronto, entregar, pedir/autorizar/negar cancelamento), cada uma
// com versão otimista e evento gravado na mesma transação.

interface

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Service,
  RhemAliceFood.Application.Core.RecordService, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Production.Entities, RhemAliceFood.Domain.Production.Rules,
  RhemAliceFood.Application.Production.Ports;

type
  TProductionSectorService = class(TRecordService<TProductionSectorData, TProductionSector>)
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TProductionSector>;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
  end;

  TSectorCategoryService = class(TRecordService<TSectorCategoryData, TSectorCategory>)
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TSectorCategory>;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
  end;

  TProductionService = class(TScopedService)
  strict private
    FRepository: IProductionRepository;
    function LoadLocked(const AContext: TAccessContext; const AId: string): TProductionItem;
    procedure CheckVersion(const AItem: TProductionItem; const AExpected: Integer);
    // Grava o item (versão otimista) e o evento da transição.
    procedure Touch(var AItem: TProductionItem; const AExpected: Integer; const AAction, AFrom, ATo,
      AAt: string; const AContext: TAccessContext; const AQuantity: Integer;
      const AReason: string = ''; const AWaste: Integer = 0);
    function Reload(const AContext: TAccessContext; const AId: string): TProductionItem;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IProductionRepository;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
    destructor Destroy; override;
    function AuthorizeCancel(const ACaller: TCaller; const AEstablishmentId, AId: string; const AExpectedVersion: Integer): TProductionItem;
    function Complete(const ACaller: TCaller; const AEstablishmentId, AId: string; const AExpectedVersion: Integer): TProductionItem;
    function Deliver(const ACaller: TCaller; const AEstablishmentId, AId: string; const AQuantity, AExpectedVersion: Integer): TProductionItem;
    function DenyCancel(const ACaller: TCaller; const AEstablishmentId, AId, AReason: string; const AExpectedVersion: Integer): TProductionItem;
    function Board(const ACaller: TCaller; const AEstablishmentId, ASectorId, AStatus: string; const ALimit: Integer): TArray<TProductionItem>;
    function GetKitchenFlow(const ACaller: TCaller; const AEstablishmentId: string): Boolean;
    function SaveKitchenFlow(const ACaller: TCaller; const AEstablishmentId: string; const AValue: Boolean): Boolean;
    function History(const ACaller: TCaller; const AEstablishmentId, AItemId: string): TArray<TProductionEvent>;
    function RequestCancel(const ACaller: TCaller; const AEstablishmentId, AId, AReason: string; const AExpectedVersion: Integer): TProductionItem;
    function StartItem(const ACaller: TCaller; const AEstablishmentId, AId: string; const AExpectedVersion: Integer): TProductionItem;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Core.Formats;

function SectorPolicy(const AAudit: string; const ASortFields: TArray<string>): TRecordPolicy;
begin
  Result := Default(TRecordPolicy);
  Result.ReadPermission := 'production_sectors.read';
  Result.WritePermission := 'production_sectors.write';
  Result.Audit := AAudit;
  Result.BranchRead := True;
  Result.ByEstablishment := True;
  Result.SortFields := ASortFields;
end;

constructor TProductionSectorService.Create(const AWork: IUnitOfWork;
  const ARepository: IScopedRepository<TProductionSector>; const ADirectory: IScopeDirectory;
  const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ARepository, SectorPolicy('production-sectors', ['name', 'printer_name', 'printer_host',
    'printer_port', 'paper_columns', 'attention_minutes', 'critical_minutes']), ADirectory, AAuthorizer, ASessions);
end;

constructor TSectorCategoryService.Create(const AWork: IUnitOfWork;
  const ARepository: IScopedRepository<TSectorCategory>; const ADirectory: IScopeDirectory;
  const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ARepository, SectorPolicy('sector-categories', ['category_id', 'production_sector_id']),
    ADirectory, AAuthorizer, ASessions);
end;

{ TProductionService }

constructor TProductionService.Create(const AWork: IUnitOfWork; const ARepository: IProductionRepository;
  const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ADirectory, AAuthorizer, ASessions);
  FRepository := ARepository;
end;

destructor TProductionService.Destroy;
begin
  FRepository := nil;
  inherited;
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
end;

function TProductionService.AuthorizeCancel(const ACaller: TCaller; const AEstablishmentId, AId: string; const AExpectedVersion: Integer): TProductionItem;
var
  Found: TProductionItem;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'production.cancel.authorize', False,
    procedure(Context: TAccessContext)
    var
      Item: TProductionItem;
      Old, At: string;
      Waste: Integer;
    begin
      Item := LoadLocked(Context, AId);
      if (Item.Status = TProductionRules.StatusText(psCancelled)) and
        (Item.CancelRequestStatus = 'authorized') then
        begin Found := Reload(Context, Item.Id); Exit; end;
      CheckVersion(Item, AExpectedVersion);
      if Item.CancelRequestStatus <> 'pending' then
        raise EProductionConflict.Create('cancel_not_requested');
      if FRepository.OrderPaid(Item.EstablishmentId, Item.OrderId) then
        raise EProductionConflict.Create('order_paid');
      if not TProductionRules.CanAuthorizeCancel(TProductionRules.ParseStatus(Item.Status)) then
        raise EProductionConflict.Create('invalid_transition');
      At := UtcNow;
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
      Found := Reload(Context, Item.Id);
    end);
  Result := Found;
end;

function TProductionService.Complete(const ACaller: TCaller; const AEstablishmentId, AId: string; const AExpectedVersion: Integer): TProductionItem;
var
  Found: TProductionItem;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'production.complete', False,
    procedure(Context: TAccessContext)
    var
      Item: TProductionItem;
      Old, At: string;
    begin
      Item := LoadLocked(Context, AId);
      if Item.Status = TProductionRules.StatusText(psReady) then
        begin Found := Reload(Context, Item.Id); Exit; end;
      CheckVersion(Item, AExpectedVersion);
      if not TProductionRules.CanComplete(TProductionRules.ParseStatus(Item.Status)) then
        raise EProductionConflict.Create('invalid_transition');
      At := UtcNow;
      Old := Item.Status;
      Item.Status := TProductionRules.StatusText(psReady);
      Item.ReadyAt := At;
      Touch(Item, AExpectedVersion, 'ready', Old, Item.Status, At, Context, Item.Quantity);
      Found := Reload(Context, Item.Id);
    end);
  Result := Found;
end;

function TProductionService.Deliver(const ACaller: TCaller; const AEstablishmentId, AId: string; const AQuantity, AExpectedVersion: Integer): TProductionItem;
var
  Found: TProductionItem;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'production.delivery.confirm', False,
    procedure(Context: TAccessContext)
    var
      Item: TProductionItem;
      Remaining: Integer;
      Old, At: string;
    begin
      Item := LoadLocked(Context, AId);
      CheckVersion(Item, AExpectedVersion);
      if not TProductionRules.CanDeliver(TProductionRules.ParseStatus(Item.Status)) then
        raise EProductionConflict.Create('invalid_transition');
      Remaining := Item.Quantity - Item.DeliveredQuantity;
      if AQuantity <= 0 then
        raise EDomainValidation.Create('invalid_field:quantity');
      if AQuantity > Remaining then
        raise EDomainValidation.Create('quantity_exceeds_remaining');
      At := UtcNow;
      Old := Item.Status;
      Item.DeliveredQuantity := Item.DeliveredQuantity + AQuantity;
      if Item.DeliveredQuantity >= Item.Quantity then
      begin
        Item.Status := TProductionRules.StatusText(psDelivered);
        Item.DeliveredAt := At;
      end;
      Touch(Item, AExpectedVersion, 'delivered', Old, Item.Status, At, Context, AQuantity);
      Found := Reload(Context, Item.Id);
    end);
  Result := Found;
end;

function TProductionService.DenyCancel(const ACaller: TCaller; const AEstablishmentId, AId, AReason: string; const AExpectedVersion: Integer): TProductionItem;
var
  Found: TProductionItem;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'production.cancel.authorize', False,
    procedure(Context: TAccessContext)
    var
      Item: TProductionItem;
      Old, At: string;
    begin
      Item := LoadLocked(Context, AId);
      CheckVersion(Item, AExpectedVersion);
      if Item.CancelRequestStatus <> 'pending' then
        raise EProductionConflict.Create('cancel_not_requested');
      At := UtcNow;
      Old := Item.Status;
      Item.CancelRequestStatus := 'denied';
      Item.CancelDeniedBy := Context.Identity.UserId;
      Item.CancelDeniedAt := At;
      Item.CancelDeniedReason := Trim(AReason);
      Touch(Item, AExpectedVersion, 'cancel_denied', Old, Item.Status, At, Context, Item.Quantity, Trim(AReason));
      Found := Reload(Context, Item.Id);
    end);
  Result := Found;
end;

function TProductionService.Board(const ACaller: TCaller; const AEstablishmentId, ASectorId, AStatus: string; const ALimit: Integer): TArray<TProductionItem>;
var
  Found: TArray<TProductionItem>;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'production.read', False,
    procedure(Context: TAccessContext)
    begin
      if (AStatus <> '') and (AStatus <> 'active') and (AStatus <> 'all') then
        TProductionRules.ParseStatus(AStatus);
      if (ALimit < 1) or (ALimit > 500) then
        raise EDomainValidation.Create('invalid_field:limit');
      if (ASectorId <> '') and (ASectorId <> 'unassigned') and not IsCanonicalId(LowerCase(ASectorId)) then
        raise EDomainValidation.Create('invalid_field:sector_id');
      Found := FRepository.ListBoard(Context.Scope.EstablishmentId, LowerCase(ASectorId), AStatus, ALimit);
    end);
  Result := Found;
end;

function TProductionService.GetKitchenFlow(const ACaller: TCaller; const AEstablishmentId: string): Boolean;
var
  Found: Boolean;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'production.read', False,
    procedure(Context: TAccessContext)
    begin
      Found := FRepository.KitchenEnabled(Context.Scope.EstablishmentId);
    end);
  Result := Found;
end;

function TProductionService.SaveKitchenFlow(const ACaller: TCaller; const AEstablishmentId: string;
  const AValue: Boolean): Boolean;
var
  Found: Boolean;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'production.configure', False,
    procedure(Context: TAccessContext)
    begin
      FRepository.SaveKitchenEnabled(Context.Scope.EstablishmentId, AValue);
      Audit('production.kitchen_flow', Context.Scope.EstablishmentId, Context);
      Found := AValue;
    end);
  Result := Found;
end;

function TProductionService.History(const ACaller: TCaller; const AEstablishmentId, AItemId: string): TArray<TProductionEvent>;
var
  Found: TArray<TProductionEvent>;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'production.read', False,
    procedure(Context: TAccessContext)
    begin
      if not IsCanonicalId(LowerCase(AItemId)) then
        raise EDomainValidation.Create('invalid_field:item_id');
      Found := FRepository.Events(Context.Scope.EstablishmentId, LowerCase(AItemId));
    end);
  Result := Found;
end;

function TProductionService.RequestCancel(const ACaller: TCaller; const AEstablishmentId, AId, AReason: string; const AExpectedVersion: Integer): TProductionItem;
var
  Found: TProductionItem;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'production.cancel.request', False,
    procedure(Context: TAccessContext)
    var
      Item: TProductionItem;
      Old, At: string;
    begin
      Item := LoadLocked(Context, AId);
      if Item.CancelRequestStatus = 'pending' then
        begin Found := Reload(Context, Item.Id); Exit; end;
      CheckVersion(Item, AExpectedVersion);
      if Length(Trim(AReason)) < 3 then
        raise EDomainValidation.Create('required_field:reason');
      if not TProductionRules.CanRequestCancel(TProductionRules.ParseStatus(Item.Status)) then
        raise EProductionConflict.Create('invalid_transition');
      if FRepository.OrderPaid(Item.EstablishmentId, Item.OrderId) then
        raise EProductionConflict.Create('order_paid');
      At := UtcNow;
      Old := Item.Status;
      Item.CancelRequestStatus := 'pending';
      Item.CancelRequestedBy := Context.Identity.UserId;
      Item.CancelRequestedAt := At;
      Item.CancelReason := Trim(AReason);
      Touch(Item, AExpectedVersion, 'cancel_requested', Old, Item.Status, At, Context, Item.Quantity, Item.CancelReason);
      Found := Reload(Context, Item.Id);
    end);
  Result := Found;
end;

function TProductionService.StartItem(const ACaller: TCaller; const AEstablishmentId, AId: string; const AExpectedVersion: Integer): TProductionItem;
var
  Found: TProductionItem;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'production.start', False,
    procedure(Context: TAccessContext)
    var
      Item: TProductionItem;
      Old, At: string;
    begin
      Item := LoadLocked(Context, AId);
      // Repetição idempotente: já está em preparação.
      if Item.Status = TProductionRules.StatusText(psPreparing) then
        begin Found := Reload(Context, Item.Id); Exit; end;
      CheckVersion(Item, AExpectedVersion);
      if Item.SectorMissing then
        raise EProductionConflict.Create('sector_missing');
      if not TProductionRules.CanStart(TProductionRules.ParseStatus(Item.Status)) then
        raise EProductionConflict.Create('invalid_transition');
      Old := Item.Status;
      At := UtcNow;
      Item.Status := TProductionRules.StatusText(psPreparing);
      Item.StartedAt := At;
      Touch(Item, AExpectedVersion, 'started', Old, Item.Status, At, Context, Item.Quantity);
      Found := Reload(Context, Item.Id);
    end);
  Result := Found;
end;

end.
