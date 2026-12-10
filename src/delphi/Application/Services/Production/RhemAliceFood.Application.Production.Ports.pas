unit RhemAliceFood.Application.Production.Ports;

// Fase D: produção por item/estação, independente do estado comercial. Transações curtas,
// autorização no servidor, lock do item e evento na mesma transação. O pagamento não altera
// produção; o KDS não altera o estado financeiro/fiscal.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, System.DateUtils,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Production.Rules;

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
    OrderStatus, Channel, TableIdentification, CallNumber, TabName, SectorId, SectorName: string;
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
    // Processo de cozinha da filial (desligado: os itens enviados nao entram na fila de producao).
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

uses
  RhemAliceFood.Application.Core.Errors;

function TProductionItem.DeliveryText: string;
begin
  if DeliveredQuantity <= 0 then
    Result := 'pending'
  else if DeliveredQuantity < Quantity then
    Result := 'partial'
  else
    Result := 'delivered';
end;

end.
