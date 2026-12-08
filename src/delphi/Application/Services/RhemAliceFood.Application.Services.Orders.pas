unit RhemAliceFood.Application.Services.Orders;

// Caso de uso: comandas de salão e balcão (proposta D9). Mesmo padrão dos cadastros:
// transação curta → autenticação → escopo → autorização auditada → regra → repositório →
// auditoria → commit. A comanda é travada (SELECT ... WITH LOCK) em toda alteração, para que
// garçons simultâneos somem lançamentos sem conflito (OP-01). Mudanças de estado exigem
// If-Match (412 se a comanda mudou). A emissão fiscal acontece depois, fora desta transação.
//
// Fase 9.4: o tablet da mesa envia o carrinho por SubmitFromTablet, que usa as mesmas regras de
// AddItem/Send (cardápio do salão, preço vigente, complementos, fila de produção) numa única
// transação. Filial, empresa, mesa e comanda vêm da credencial do terminal (ITabletAuthenticator),
// nunca do cliente; a chave de idempotência é do terminal e o conteúdo é conferido pelo hash.

interface

uses
  RhemAliceFood.Application.Core.Access,
  System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Services.Records,
  RhemAliceFood.Domain.Catalog.Views, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Exceptions, RhemAliceFood.Domain.Rules.Terminals,
  RhemAliceFood.Domain.Rules.Options, RhemAliceFood.Domain.Rules.Orders, RhemAliceFood.Domain.Customers.Account, RhemAliceFood.Domain.Rules.Delivery,
  RhemAliceFood.Application.Services.Stock;

type
  TOrderItem = record
    Id, ProductId, Code, Description, UnitCode, Note, CreatedBy, SentAt, CancelledAt, CancelReason, CreatedAt: string;
    ParentItemId, Kind, OptionId: string;
    LineNumber, Quantity: Integer;
    // Fase 7: quantidade já quitada por pagamentos por item ("conferir e rachar").
    PaidQuantity: Integer;
    UnitPriceCents, TotalCents: Int64;
    Status: TItemStatus;
    ServiceFeeExempt: Boolean;
    // Fase 9.4: 'staff' (funcionário) ou 'tablet'; SubmissionId liga o item ao envio do tablet.
    Origin, SubmissionId: string;
  end;

  // Fase 7: item quitado por um pagamento (quantidade do item principal e parte do valor).
  TPaymentItem = record
    ItemId: string;
    Quantity: Integer;
    AmountCents: Int64;
  end;

  TOrderPayment = record
    Id, Reference, Note, IdempotencyKey, CreatedBy, CreatedAt, Status, CashSessionId: string;
    Items: TArray<TPaymentItem>;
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

  // Endereço de entrega copiado do cadastro do cliente no momento do pedido (Fase 4).
  TDeliveryAddress = record
    ZipCode, Street, Number, Complement, District, City, State, Reference: string;
  end;

  TOrderStageEntry = record
    Stage, CourierId, CreatedBy, CreatedAt: string;
  end;

  TOrder = record
    Id, CompanyId, EstablishmentId, BusinessDate, Channel, TableId, TableIdentification: string;
    CustomerDocument, OpenedBy, ClosedBy, OpenedAt, ClosedAt, PaidAt, DiscountReason, CancelReason: string;
    Number, People, ServiceFeeBps, Version: Integer;
    Status: TOrderStatus;
    SubtotalCents, ServiceFeeCents, DiscountCents, TotalCents, PaidCents, ChangeCents: Int64;
    // Fase 4: cliente (nome e telefone copiados), endereço copiado, região, taxa de entrega, tempo
    // estimado (-1 = sem estimativa), agendamento, entregador, atendente, observação e etapa
    // ('' em salão e balcão).
    CustomerId, CustomerName, CustomerPhone, AddressId, DeliveryZoneId, DeliveryZoneDescription: string;
    DeliveryAddress: TDeliveryAddress;
    DeliveryFeeCents: Int64;
    EstimatedMinutes: Integer;
    ScheduledFor, CourierId, AttendantId, Note, Stage: string;
    FinishOnPayment: Boolean;
    // Fase 7: senha do pedido (chamada no balcão e na retirada).
    CallNumber: string;
    // Fase E: itens cuja produção foi cancelada e ainda aguardam regularização comercial.
    CommercialPendingCount: Integer;
    Items: TArray<TOrderItem>;
    Payments: TArray<TOrderPayment>;
    Stages: TArray<TOrderStageEntry>;
    Fiscal: TOrderFiscal;
    function BalanceCents: Int64;
  end;

  // Fase E: uma linha por mesa ativa, com os sinais operacionais independentes (ocupação,
  // produção pronta, chamados e pendência comercial). A mesa pode ter vários sinais ao mesmo tempo.
  TSalonTable = record
    TableId, Identification, RoomId, RoomName, Occupancy, OrderId, OrderStatus, Channel,
    OpenedAt, OpenedByName: string;
    OrderNumber, People, ReadyCount, PreparingCount, WaitingCount, ServicePendingCount,
    CommercialPendingCount: Integer;
    BillRequested, LegacyWithoutProduction: Boolean;
  end;

  TSalonSummary = record
    Free, Occupied, Ready, Calls, BillRequests, CommercialPending: Integer;
  end;

  TSalonBoard = record
    Tables: TArray<TSalonTable>;
    Summary: TSalonSummary;
  end;

  // Fase E: timeline interna somente leitura, montada de marcos persistidos.
  TTimelineEntry = record
    Id, EntryType, OrderItemId, ItemDescription, SectorName, ActorId, ActorName, Terminal, Reason,
    OccurredAt, ToStatus: string;
    Quantity: Integer;
    AmountCents: Int64;
    Financial: Boolean;
  end;

  // Dados do pedido que o atendente informa na abertura ou altera depois (Fase 4). Given lista os
  // campos presentes no pedido HTTP: ausente mantém o valor atual; vazio limpa.
  TOrderDetails = record
    CustomerId, AddressId, DeliveryZoneId, ScheduledFor, CourierId, AttendantId, Note, CallNumber: string;
    FinishOnPayment: Boolean;
    Given: TArray<string>;
    function Has(const AName: string): Boolean;
  end;

  TCustomerContact = record
    Id, Name, Phone: string;
    Active: Boolean;
  end;

  TDeliveryZoneInfo = record
    Id, Description: string;
    FeeCents: Int64;
    EstimatedMinutes: Integer;
    Active: Boolean;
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
    // Fase 7: itens principais que este pagamento quita (opcional); Quantity por item.
    Items: TArray<TPaymentItem>;
  end;

  // Fase 7: divisão da conta. Parts* em N partes iguais (FC-05); Items* para os itens escolhidos.
  TSplitResult = record
    Parts: Integer;
    TotalCents, BalanceCents, ItemsCents, SuggestedCents: Int64;
    TotalParts, BalanceParts: TArray<Int64>;
    Items: TArray<TPaymentItem>;
  end;

  // Conflitos de estado da comanda (mesa ocupada, comanda fechada...): 409.
  EOrderConflict = class(Exception);

  // Fase 9.4: linha do envio do tablet recusada (produto indisponível, opções inválidas): 422 com
  // o índice da linha, para o tablet apontar o item do carrinho. Nada do envio é gravado.
  ETabletLineRejected = class(EDomainValidation)
  private
    FIndex: Integer;
  public
    constructor Create(const ACode: string; const AIndex: Integer);
    property Index: Integer read FIndex;
  end;

  // Terminal autenticado pela credencial do dispositivo (a mesa é a do cadastro do terminal).
  TTabletActor = record
    TerminalId, CompanyId, EstablishmentId, TableId: string;
  end;

  // Autenticação do tablet na mesma transação do pedido (implementada sobre table_terminals).
  ITabletAuthenticator = interface
    ['{5E0B7C21-93A4-4F6D-8B2E-1C7A9D3F4E60}']
    function Identify(const ASecret: string; out AActor: TTabletActor): Boolean;
    procedure Audit(const AAction, AOutcome: string; const AActor: TTabletActor; const ARequestId, AOrigin: string);
  end;

  TTabletSubmissionRow = record
    Id, CompanyId, EstablishmentId, TerminalId, OrderId, IdempotencyKey, ContentHash, CreatedAt: string;
    ItemCount: Integer;
    TotalCents: Int64;
  end;

  // Linha cujo total vigente difere do que o consumidor viu: nada é gravado; o tablet mostra os
  // valores novos e pede nova confirmação.
  TTabletPriceChange = record
    Index: Integer;
    ExpectedTotalCents, TotalCents, UnitPriceCents: Int64;
  end;

  TTabletSubmission = record
    Id, AttendanceId, IdempotencyKey, CreatedAt: string;
    OrderNumber: Integer;
    TotalCents: Int64;
    Replayed: Boolean;
    Items: TArray<TOrderItem>;            // itens principais e adicionais deste envio
    PriceChanges: TArray<TTabletPriceChange>;
  end;

  TTabletSubmissionRequest = record
    IdempotencyKey, AttendanceId: string;
    Lines: TArray<TTabletLine>;
  end;

  // Fase G: estado de produção seguro para o consumidor (sem ator, motivo ou histórico interno).
  TOrderProductionLine = record
    OrderItemId, Status: string;
    Quantity, DeliveredQuantity: Integer;
  end;

  // Atendimento da mesa: a comanda aberta (ou em fechamento) da mesa do terminal.
  TTabletAttendance = record
    Present: Boolean;
    Id, Status, OpenedAt: string;
    Number: Integer;
    // Fase 9.5: a comanda com itens e totais oficiais (consumo e conta no tablet).
    Order: TOrder;
    // Fase G: projeção de preparo por item (recebido, preparo, pronto, entregue).
    Production: TArray<TOrderProductionLine>;
    // Sem comanda: o tablet pode enviar mesmo assim (abre a mesa no primeiro envio).
    SelfOpen: Boolean;
  end;

  IOrderRepository = interface
    ['{8C3A1F52-6B0E-4D27-9A41-2E7D5C9B0F13}']
    function NextNumber(const AEstablishmentId, ABusinessDate: string): Integer;
    // Fase 7: próxima senha do dia (o contador do dia já existe: NextNumber vem antes).
    function NextCallNumber(const AEstablishmentId, ABusinessDate: string): Integer;
    function TableIsUsable(const AEstablishmentId, ATableId: string): Boolean;
    function ServiceFeeBps(const AEstablishmentId: string): Integer;
    function ServiceFeeExempt(const ACompanyId, AProductId: string): Boolean;
    procedure Insert(const AOrder: TOrder);
    // Trava a linha da comanda até o fim da transação; False se não existir no escopo.
    function Lock(const AEstablishmentId, AId: string): Boolean;
    function Find(const AEstablishmentId, AId: string; const ADetails: Boolean; out AOrder: TOrder): Boolean;
    function List(const AEstablishmentId, AStatus, AChannel, ATableId: string; const ALimit: Integer): TArray<TOrder>;
    procedure Update(const AOrder: TOrder);
    procedure InsertItem(const AOrderId, ACompanyId: string; const AItem: TOrderItem);
    procedure CancelItem(const AOrderId, AItemId, AUserId, AReason, AAt: string);
    procedure UpdateItemQuantity(const AOrderId, AItemId: string; const AQuantity: Integer;
      const ATotalCents: Int64);
    function OptionGroups(const ACompanyId, AProductId: string): TArray<TOptionGroup>;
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
    // Fase 4: cadastros consultados para copiar no pedido.
    function FindCustomerContact(const ACompanyId, AId: string; out AContact: TCustomerContact): Boolean;
    // Endereço ativo do cliente (da mesma empresa); False se não existir, estiver inativo ou for de outro.
    function FindCustomerAddress(const ACompanyId, ACustomerId, AId: string; out AAddress: TDeliveryAddress): Boolean;
    function FindDeliveryZone(const AEstablishmentId, AId: string; out AZone: TDeliveryZoneInfo): Boolean;
    function UserIsActive(const AUserId: string): Boolean;
    procedure InsertStage(const AOrderId: string; const AEntry: TOrderStageEntry);
    // Fase 9.4: comanda aberta ou em fechamento da mesa ('' se não houver).
    function CurrentTableOrder(const AEstablishmentId, ATableId: string): string;
    function FindSubmission(const ATerminalId, AKey: string; out ARow: TTabletSubmissionRow): Boolean;
    procedure InsertSubmission(const ARow: TTabletSubmissionRow);
    // Marca como enviados só os itens do envio (os pendentes do garçom continuam pendentes).
    function MarkSubmissionSent(const AOrderId, ASubmissionId, AAt: string): Integer;
    // Autoatendimento: o tablet pode abrir a comanda da mesa no primeiro envio?
    function TabletSelfOpen(const AEstablishmentId: string): Boolean;
    function ProductionProgress(const AEstablishmentId, AOrderId: string): TArray<TOrderProductionLine>;
    // Fase E: projeção agregada do salão, timeline da comanda e regularização comercial.
    function SalonBoard(const AEstablishmentId, ARoomId: string): TSalonBoard;
    function Timeline(const AEstablishmentId, AOrderId: string;
      const AIncludeFinancial: Boolean): TArray<TTimelineEntry>;
    function ProductionPendingCount(const AOrderId: string): Integer;
    function FindProductionPending(const AOrderId, AProductionItemId: string;
      out AOrderItemId: string): Boolean;
    procedure ResolveProductionPending(const AOrderId, AOrderItemId, AProductionItemId, ADecision,
      AUserId, AReason, AAt: string);
  end;

  // Fase 6: fila de impressão da produção. O envio chama OrderSent na mesma transação, com os
  // itens principais que acabaram de ir para a produção (Application.Services.Printing).
  // ATerminalId: comanda de produção gerada por envio do tablet (sem usuário).
  IOrderPrintQueue = interface
    ['{7D2E4B91-5A03-4C8F-A6E1-0B9C3D7F2E58}']
    procedure OrderSent(const AOrder: TOrder; const AItemIds: TArray<string>; const AUserId: string;
      const ATerminalId: string = '');
  end;

  // Fase D: fonte mínima para criar a produção na mesma transação do envio. Evita acoplar o
  // serviço de comandas ao agregado de produção.
  TProductionSource = record
    CompanyId, EstablishmentId, OrderId, OrderItemId, ProductId, Channel, TableIdentification,
    CallNumber, SentAt: string;
    Quantity: Integer;
  end;

  IOrderProductionQueue = interface
    ['{B7C2E4A8-3F61-4D09-9A5C-2E7B8D1F6C34}']
    procedure OrderSent(const AItems: TArray<TProductionSource>; const AUserId, ATerminalId: string);
    procedure ItemCancelled(const AEstablishmentId, AOrderId, AItemId, AUserId, AReason, AAt: string);
  end;

  TOrderService = class
  private
    FWork: IUnitOfWork;
    FRepository: IOrderRepository;
    FPrintQueue: IOrderPrintQueue;
    FProductionQueue: IOrderProductionQueue;
    FRecords: IRecordRepository;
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
      const ARecords: IRecordRepository; const ACatalog: ICatalogViews; const AAuthorizer: IAuthorizer; const ASecurity: ISessionAuthenticator;
      const APrintQueue: IOrderPrintQueue = nil; const ATablet: ITabletAuthenticator = nil;
      const AProductionQueue: IOrderProductionQueue = nil;
      const AStockConsumer: IOrderStockConsumer = nil);
    destructor Destroy; override;
    function Open(const AToken, AEstablishmentId, AChannel, ATableId: string; const APeople: Integer;
      const ADetails: TOrderDetails; const ARequestId, AOrigin: string): TOrder;
    function List(const AToken, AEstablishmentId, AStatus, AChannel, ATableId, ARequestId, AOrigin: string;
      const ALimit: Integer): TArray<TOrder>;
    // Fase 4: altera cliente, endereço, região, agendamento, entregador, atendente, observação e
    // "finalizar ao pagar" com a comanda aberta (If-Match).
    function UpdateDetails(const AToken, AEstablishmentId, AId: string; const ADetails: TOrderDetails;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TOrder;
    // Fase 4: avança a etapa da retirada ou entrega; ACourierGiven troca o entregador junto.
    function ChangeStage(const AToken, AEstablishmentId, AId, AStage: string; const ACourierGiven: Boolean;
      const ACourierId, ARequestId, AOrigin: string): TOrder;
    function Read(const AToken, AEstablishmentId, AId, ARequestId, AOrigin: string): TOrder;
    function Options(const AToken, AEstablishmentId, AProductId, ARequestId, AOrigin: string): TArray<TOptionGroup>;
    function AddItem(const AToken, AEstablishmentId, AId, AProductId: string; const AQuantity: Integer;
      const ANote, ARequestId, AOrigin: string; const AOptions: TArray<TOptionSelection> = nil): TOrder;
    function ChangeItemQuantity(const AToken, AEstablishmentId, AId, AItemId: string; const AQuantity,
      AExpectedVersion: Integer; const ARequestId, AOrigin: string): TOrder;
    // Fase E: salão, timeline e regularização comercial de produção cancelada.
    function SalonBoard(const AToken, AEstablishmentId, ARoomId, ARequestId, AOrigin: string): TSalonBoard;
    function Timeline(const AToken, AEstablishmentId, AId: string; const AIncludeFinancial: Boolean;
      const ARequestId, AOrigin: string): TArray<TTimelineEntry>;
    function ResolveProductionPending(const AToken, AEstablishmentId, AId, AProductionItemId, ADecision,
      AReason: string; const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TOrder;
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
    // Fase 7: divisão em N partes (AParts 0 = não divide) e/ou valor dos itens escolhidos. Só
    // consulta, nada é gravado.
    function Split(const AToken, AEstablishmentId, AId: string; const AParts: Integer;
      const AItems: TArray<TPaymentItem>; const ARequestId, AOrigin: string): TSplitResult;
    function Cancel(const AToken, AEstablishmentId, AId, AReason: string; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string): TOrder;
    // Fase 9.4 (credencial do tablet). Atendimento atual da mesa do terminal.
    function TabletAttendance(const ASecret, ARequestId, AOrigin: string): TTabletAttendance;
    // Envio do carrinho: transacional (tudo ou nada) e idempotente pela chave do terminal. Com
    // PriceChanges preenchido nada foi gravado (409 price_changed).
    function SubmitFromTablet(const ASecret: string; const ARequest: TTabletSubmissionRequest;
      const ARequestId, AOrigin: string): TTabletSubmission;
    // Resultado de um envio anterior pela chave (recuperação após falha de rede); 404 se não houve.
    function TabletSubmission(const ASecret, AKey, ARequestId, AOrigin: string): TTabletSubmission;
  end;

  IOrderServiceFactory = interface
    ['{0E6B9D24-3A7C-4F18-B5D2-91C4E8A7F360}']
    function CreateOrderService: TOrderService;
  end;

function UtcNowText: string;
function LocalBusinessDate: string;

implementation

uses
  RhemAliceFood.Application.Core.Errors,
  System.DateUtils, RhemAliceFood.Domain.Rules.Resources;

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

constructor ETabletLineRejected.Create(const ACode: string; const AIndex: Integer);
begin
  inherited Create(ACode);
  FIndex := AIndex;
end;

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

function TOrderDetails.Has(const AName: string): Boolean;
var
  Name: string;
begin
  for Name in Given do
    if Name = AName then
      Exit(True);
  Result := False;
end;

constructor TOrderService.Create(const AWork: IUnitOfWork; const ARepository: IOrderRepository;
  const ARecords: IRecordRepository; const ACatalog: ICatalogViews; const AAuthorizer: IAuthorizer; const ASecurity: ISessionAuthenticator;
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
  Inc(AOrder.Version);
  FRepository.Update(AOrder);
  FRecords.Audit(AAction, AOrder.Id, AContext);
  if not FRepository.Find(AContext.Scope.EstablishmentId, AOrder.Id, True, Result) then
    raise ERecordNotFound.Create('not_found');
  FWork.Commit;
end;

function TOrderService.Open(const AToken, AEstablishmentId, AChannel, ATableId: string; const APeople: Integer;
  const ADetails: TOrderDetails; const ARequestId, AOrigin: string): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
begin
  Context := Start(AToken, AEstablishmentId, 'orders.write', ARequestId, AOrigin);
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

function TOrderService.List(const AToken, AEstablishmentId, AStatus, AChannel, ATableId,
  ARequestId, AOrigin: string; const ALimit: Integer): TArray<TOrder>;
begin
  Start(AToken, AEstablishmentId, 'orders.read', ARequestId, AOrigin);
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

function TOrderService.Options(const AToken, AEstablishmentId, AProductId, ARequestId,
  AOrigin: string): TArray<TOptionGroup>;
var Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'orders.read', ARequestId, AOrigin);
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

function TOrderService.AddItem(const AToken, AEstablishmentId, AId, AProductId: string; const AQuantity: Integer;
  const ANote, ARequestId, AOrigin: string; const AOptions: TArray<TOptionSelection>): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
  Menu: TArray<TMenuViewItem>;
  Item: TOrderItem;
  Children: TArray<TOrderItem>;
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
    // O balcão usa o cardápio e os preços do salão; retirada e entrega, os do delivery (Fase 4).
    if TDeliveryRules.HasStages(Order.Channel) then
      Menu := FCatalog.MenuView(Context.Scope.CompanyId, Context.Scope.EstablishmentId, 'delivery', UtcNowText)
    else
      Menu := FCatalog.MenuView(Context.Scope.CompanyId, Context.Scope.EstablishmentId, 'salon', UtcNowText);
    Item := NewProductItem(Order, Menu, AProductId, AQuantity, ANote);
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

function TOrderService.ChangeItemQuantity(const AToken, AEstablishmentId, AId, AItemId: string;
  const AQuantity, AExpectedVersion: Integer; const ARequestId, AOrigin: string): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
  Item, Child: TOrderItem;
  Index, ChildIndex, I, OldQuantity, ChildQuantity: Integer;
begin
  Context := Start(AToken, AEstablishmentId, 'orders.write', ARequestId, AOrigin);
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

function TOrderService.SalonBoard(const AToken, AEstablishmentId, ARoomId, ARequestId,
  AOrigin: string): TSalonBoard;
var
  Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'floor.read', ARequestId, AOrigin);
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

function TOrderService.Timeline(const AToken, AEstablishmentId, AId: string;
  const AIncludeFinancial: Boolean; const ARequestId, AOrigin: string): TArray<TTimelineEntry>;
var
  Context: TAccessContext;
  Order: TOrder;
begin
  Context := Start(AToken, AEstablishmentId, 'orders.read', ARequestId, AOrigin);
  try
    if not IsCanonicalId(LowerCase(AId)) or
      not FRepository.Find(Context.Scope.EstablishmentId, LowerCase(AId), False, Order) then
      raise ERecordNotFound.Create('not_found');
    if AIncludeFinancial then
      Context := FAuthorizer.Demand(Context.Identity, 'orders.close', Context.Scope, False, ARequestId, AOrigin);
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

function TOrderService.ResolveProductionPending(const AToken, AEstablishmentId, AId, AProductionItemId,
  ADecision, AReason: string; const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
  OrderItemId: string;
  I, Index: Integer;
begin
  Context := Start(AToken, AEstablishmentId, 'orders.cancel_item', ARequestId, AOrigin);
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
      if Order.Items[Index].Status = isCancelled then
        raise EOrderConflict.Create('item_already_cancelled');
      FRepository.CancelItem(Order.Id, Order.Items[Index].Id, Context.Identity.UserId, Trim(AReason), UtcNowText);
      Order.Items[Index].Status := isCancelled;
      for I := 0 to High(Order.Items) do
        if Order.Items[I].ParentItemId = Order.Items[Index].Id then
          Order.Items[I].Status := isCancelled;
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

function TOrderService.NewProductItem(const AOrder: TOrder; const AMenu: TArray<TMenuViewItem>;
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

function TOrderService.CancelItem(const AToken, AEstablishmentId, AId, AItemId, AReason, ARequestId,
  AOrigin: string): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
  I, Index: Integer;
  WasSent: Boolean;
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
    if Order.Items[Index].ParentItemId <> '' then
      raise EOrderConflict.Create('cancel_parent_item');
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

function TOrderService.Send(const AToken, AEstablishmentId, AId, ARequestId, AOrigin: string): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
  Item: TOrderItem;
  Pending: TArray<string>;
  SentAt: string;
begin
  Context := Start(AToken, AEstablishmentId, 'orders.write', ARequestId, AOrigin);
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

function TOrderService.Split(const AToken, AEstablishmentId, AId: string; const AParts: Integer;
  const AItems: TArray<TPaymentItem>; const ARequestId, AOrigin: string): TSplitResult;
var
  Context: TAccessContext;
  Order: TOrder;
begin
  Context := Start(AToken, AEstablishmentId, 'orders.read', ARequestId, AOrigin);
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

function TOrderService.UpdateDetails(const AToken, AEstablishmentId, AId: string; const ADetails: TOrderDetails;
  const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
begin
  Context := Start(AToken, AEstablishmentId, 'orders.write', ARequestId, AOrigin);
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

function TOrderService.ChangeStage(const AToken, AEstablishmentId, AId, AStage: string;
  const ACourierGiven: Boolean; const ACourierId, ARequestId, AOrigin: string): TOrder;
var
  Context: TAccessContext;
  Order: TOrder;
  Next: TOrderStage;
begin
  Context := Start(AToken, AEstablishmentId, 'orders.write', ARequestId, AOrigin);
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
  Result.TotalCents := ARow.TotalCents;
  for Item in AOrder.Items do
    if Item.SubmissionId = ARow.Id then
      Result.Items := Result.Items + [Item];
end;

function TOrderService.TabletAttendance(const ASecret, ARequestId, AOrigin: string): TTabletAttendance;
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
    // A comanda é aberta pelo funcionário (CM-01/CM-02) ou pelo garçom ao iniciar a sessão.
    Id := FRepository.CurrentTableOrder(Actor.EstablishmentId, Actor.TableId);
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

// Autoatendimento: comanda da mesa aberta pelo próprio tablet no primeiro envio (mesmas regras do
// Open de salão; opened_by = terminal). Se o funcionário abriu a mesa nesse meio tempo, usa a dele.
function TOrderService.OpenTabletOrder(const AActor: TTabletActor): string;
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

function TOrderService.SubmitFromTablet(const ASecret: string; const ARequest: TTabletSubmissionRequest;
  const ARequestId, AOrigin: string): TTabletSubmission;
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
  Hash, AttendanceId, Now: string;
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
    if AttendanceId = '' then
      AttendanceId := OpenTabletOrder(Actor);
    // Só a comanda de salão da mesa do terminal (id de outra mesa, filial ou atendimento anterior
    // transferido não vale). Encerrada (em fechamento, paga, cancelada): nada é incluído.
    if not FRepository.Find(Actor.EstablishmentId, AttendanceId, True, Order) or (Order.Channel <> 'salon') or
      (Order.TableId <> Actor.TableId) then
      raise EOrderConflict.Create('attendance_changed');
    if Order.Status <> osOpen then
      raise EOrderConflict.Create('attendance_closed');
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
        Items[I] := NewProductItem(Order, Menu, Line.ProductId, Line.Quantity, Line.Note);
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
    FTablet.Audit('tablet.orders.submit', 'success', Actor, ARequestId, AOrigin);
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

function TOrderService.TabletSubmission(const ASecret, AKey, ARequestId, AOrigin: string): TTabletSubmission;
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

end.
