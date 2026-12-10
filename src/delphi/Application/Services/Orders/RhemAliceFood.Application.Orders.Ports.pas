unit RhemAliceFood.Application.Orders.Ports;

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
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.SelfService.TerminalRules, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.People.Account, RhemAliceFood.Domain.Orders.DeliveryRules,
  RhemAliceFood.Application.Stock.Ports;

type
  TOrderItem = record
    Id, ProductId, Code, Description, UnitCode, Note, CreatedBy, SentAt, CancelledAt, CancelReason, CreatedAt: string;
    ParentItemId, Kind, OptionId, SizeId: string;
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
    // Pagamento aprovado em maquininha: dados confirmados pelo provedor, usados na NFC-e.
    CardIntegrated, CardSimulated: Boolean;
    CardAcquirerDocument, CardBrand, CardAuthorization: string;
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
    // Nome da comanda quando a mesa tem mais de uma ('' = comanda principal).
    TabName: string;
    // Cartão-comanda que identifica a comanda ('' = comanda sem cartão); a mesa é só onde ela está agora.
    TabCardId: string;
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
    CommercialPendingCount, TabCount: Integer;
    TablePendingCents: Int64;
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
    CustomerId, AddressId, DeliveryZoneId, ScheduledFor, CourierId, AttendantId, Note, CallNumber, TabName,
      TabCode: string;  // TabCode: código do cartão-comanda (só ao abrir; não é campo de atualização)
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
  // Código do cartão-comanda recusado (inexistente ou inativo); sugere os cadastrados parecidos.
  ETabCardRejected = class(EDomainValidation)
  private
    FSuggestions: TArray<string>;
  public
    constructor Create(const ACode: string; const ASuggestions: TArray<string>);
    property Suggestions: TArray<string> read FSuggestions;
  end;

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
    AttendanceId: string; // comanda escolhida no tablet (sessão ativa)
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
    // Código do cartão-comanda (ou nome da comanda) para o tablet confirmar ao cliente.
    TabName: string;
    OrderNumber: Integer;
    TotalCents: Int64;
    Replayed: Boolean;
    Items: TArray<TOrderItem>;            // itens principais e adicionais deste envio
    PriceChanges: TArray<TTabletPriceChange>;
  end;

  TTabletSubmissionRequest = record
    IdempotencyKey, AttendanceId: string;
    // Código do cartão-comanda digitado ao confirmar ('' = fluxo anterior, pela comanda da sessão).
    TabCode: string;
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
    // A filial usa cartão-comanda: o tablet precisa do código para mostrar a conta.
    TabCodeRequired: Boolean;
    Id, Status, OpenedAt: string;
    Number: Integer;
    // Fase 9.5: a comanda com itens e totais oficiais (consumo e conta no tablet).
    Order: TOrder;
    // Fase G: projeção de preparo por item (recebido, preparo, pronto, entregue).
    Production: TArray<TOrderProductionLine>;
    // Sem comanda: o tablet pode enviar mesmo assim (abre a mesa no primeiro envio).
    SelfOpen: Boolean;
  end;

  // Cartão-comanda conferido pelo código digitado: existe? ativo? e a comanda aberta que o usa.
  TTabCardRef = record
    Found, Active: Boolean;
    CardId, Code, OpenOrderId: string;
  end;

  // Resultado de mover itens: as duas comandas já recalculadas (origem e destino).
  TOrderMoveResult = record
    Source, Target: TOrder;
  end;

  IOrderRepository = interface
    ['{8C3A1F52-6B0E-4D27-9A41-2E7D5C9B0F13}']
    // Cartões-comanda (migração 051). AKey é a chave comparável (TTabCardRules.Key).
    function ResolveTabCard(const AEstablishmentId, AKey: string): TTabCardRef;
    // A filial tem cartão ativo cadastrado? Então o tablet precisa do código ao confirmar.
    function TabCardsInUse(const AEstablishmentId: string): Boolean;
    function ActiveTabCodes(const AEstablishmentId: string): TArray<string>;
    // A comanda segue o cartão: passa para a mesa onde o código foi digitado (aberta ou em fechamento).
    procedure MoveToTable(const AEstablishmentId, AOrderId, ATableId: string);
    // Move itens principais (e os adicionais deles) de uma comanda para outra mantendo os ids; a
    // produção acompanha. AItemIds vazio = todos os itens (união). Grava o histórico em order_item_moves.
    procedure MoveItems(const AEstablishmentId, AFromOrderId, AToOrderId, AKind, AReason, AUserId, AAt: string;
      const AItemIds: TArray<string>);
    // Na união: cancela os chamados abertos da comanda absorvida e leva os envios do tablet à comanda destino.
    procedure MergeSideRecords(const AFromOrderId, AToOrderId, AAt: string);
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
    // Trava o caixa informado; False se já estiver fechado.
    function LockCashSession(const AId: string): Boolean;
    // Forma integrada à maquininha com o lançamento manual desligado na filial.
    function ManualCardBlocked(const AEstablishmentId, APaymentMethodId: string): Boolean;
    // Estorno: o recebimento passa a "refunded" e a saída é lançada no caixa informado.
    procedure ReversePayment(const AOrderId: string; const APayment: TOrderPayment;
      const ACashSessionId, AUserId: string);
    // Valor da comanda em cobranças de maquininha ainda sem desfecho ou sem lançamento.
    function ReservedCardCents(const AOrderId: string): Int64;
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



function UtcNowText: string;
function LocalBusinessDate: string;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, RhemAliceFood.Domain.Core.Formats;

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

constructor ETabCardRejected.Create(const ACode: string; const ASuggestions: TArray<string>);
begin
  inherited Create(ACode);
  FSuggestions := ASuggestions;
end;

constructor ETabletLineRejected.Create(const ACode: string; const AIndex: Integer);
begin
  inherited Create(ACode);
  FIndex := AIndex;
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

end.
