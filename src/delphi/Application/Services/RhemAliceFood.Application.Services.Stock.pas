unit RhemAliceFood.Application.Services.Stock;

// Domínio de estoque (Frente B): razão imutável, saldo como projeção transacional, custo médio
// ponderado. Quantidades em milésimos da unidade base (Int64) e custos em centavos por unidade
// base (Int64). Nenhum ponto flutuante. Escopo empresa/filial vem da autenticação, nunca do corpo.
// A baixa de venda (ST04) e a produção (ST07) reutilizam estes mesmos comandos.

interface

uses
  RhemAliceFood.Application.Core.Access,
  System.SysUtils, System.DateUtils, System.Hash,
  RhemAliceFood.Domain.Rules.Resources, RhemAliceFood.Domain.Rules.Stock,
  RhemAliceFood.Domain.Rules.Nfe,
  RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Services.Security,
  RhemAliceFood.Application.Services.Records,
  RhemAliceFood.Domain.Exceptions;

type
  TStockLineInput = record
    ProductId, UnitId: string;
    QuantityMilli, UnitCostCents: Int64;
  end;

  TStockBalance = record
    ProductId, ProductCode, ProductDescription, WarehouseId, WarehouseName: string;
    QuantityMilli, ReservedMilli, CostCents, MinimumMilli: Int64;
    HasPolicy: Boolean;
    Version: Integer;
    UpdatedAt: string;
  end;

  // Indicadores operacionais (ST09): contadores agregados, todos inteiros. TotalValueCents é
  // apurado em centavos a partir do saldo positivo; ReconciliationMismatches é a prova de que
  // cada saldo é a projeção do razão (0 em base consistente).
  TStockIndicators = record
    ProductsTracked, BelowMinimum, OutOfStock, ReconciliationMismatches: Integer;
    TotalValueCents: Int64;
  end;

  TStockMovement = record
    Id, CompanyId, EstablishmentId, WarehouseId, WarehouseName, ProductId, ProductCode,
    ProductDescription, Kind, Reason, OriginType, OriginId, OriginLineId, ActorId, ActorName,
    IdempotencyKey, ReversesMovementId, OccurredAt: string;
    QuantityMilli, UnitCostCents, BalanceAfterMilli: Int64;
  end;

  TStockReceiptLine = record
    ProductId, UnitId: string;
    QuantityMilli, FactorMilli, BaseQuantityMilli, UnitCostCents, BaseCostCents: Int64;
    MovementId: string;
  end;

  TStockReceipt = record
    Id, WarehouseId, SupplierName, Document, NfeKey, ConfirmedAt: string;
    TotalCents: Int64;
    Lines: TArray<TStockReceiptLine>;
  end;

  TStockTransferLine = record
    ProductId: string;
    QuantityMilli: Int64;
    MovementOutId, MovementInId: string;
  end;

  TStockTransfer = record
    Id, FromWarehouseId, ToWarehouseId, Reason, OccurredAt: string;
    Lines: TArray<TStockTransferLine>;
  end;

  // Inventário/contagem (ST05): linha informada pelo cliente e linha conferida contra o saldo.
  TStockCountInput = record
    ProductId: string;
    CountedMilli: Int64;
  end;

  TStockCountLine = record
    ProductId, ProductCode, ProductDescription, MovementId: string;
    BalanceMilli, CountedMilli, DifferenceMilli: Int64;
  end;

  TStockCount = record
    Id, WarehouseId, Notes, ConfirmedAt: string;
    Lines: TArray<TStockCountLine>;
  end;

  // Produção (ST07): insumos consumidos e o lote produzido.
  TStockProductionLine = record
    ComponentProductId, ComponentCode, ComponentDescription, MovementOutId: string;
    QuantityMilli, UnitCostCents: Int64;
  end;

  TStockProduction = record
    Id, WarehouseId, ProductId, ProductCode, ProductDescription, Notes, ProducedAt: string;
    QuantityMilli, UnitCostCents: Int64;
    Lines: TArray<TStockProductionLine>;
  end;

  // Linha da comanda que será baixada na venda. Quantidade na unidade comercial do item.
  TOrderStockLine = record
    ItemId, ProductId, UnitCode: string;
    Quantity: Integer;
  end;

  // Contrato entre Pedidos e Estoque: a baixa da venda roda na MESMA transação do pagamento.
  // Implementado por TOrderStockConsumer, que reutiliza o TStockService na conexão do pedido.
  IOrderStockConsumer = interface
    ['{5D1F8B27-3C64-4E9A-B2F7-8A6C0D4E9B51}']
    procedure ConsumeOrder(const AContext: TAccessContext; const AOrderId: string;
      const ALines: TArray<TOrderStockLine>);
  end;

  IStockRepository = interface
    ['{9E2C7A41-6B3D-4F58-8C1A-7D4E0B2F9A63}']
    function ResolveProduct(const ACompanyId, AProductId: string; out ACode, ADescription: string): Boolean;
    // Localiza o produto pelo código do fornecedor/NF-e (cProd), usando o EAN como alternativa
    // quando informado. Devolve também a unidade padrão do produto (fallback de unidade).
    function ResolveProductByCode(const ACompanyId, ACode, AEan: string;
      out AProductId, AUnitId, AProductCode, ADescription: string): Boolean;
    function ResolveUnitByCode(const ACompanyId, ACode: string; out AUnitId: string): Boolean;
    function UnitExists(const ACompanyId, AUnitId: string): Boolean;
    function WarehouseExists(const AEstablishmentId, AWarehouseId: string): Boolean;
    // Depósito padrão da filial; na ausência de marcação, o primeiro ativo por código.
    function DefaultWarehouseId(const AEstablishmentId: string): string;
    // Modo da política do produto (none/direct/recipe/batch) ou '' quando não há política.
    function PolicyMode(const AEstablishmentId, AProductId: string): string;
    // Unidade padrão de cadastro do produto (base para a conversão da venda).
    function ProductUnit(const ACompanyId, AProductId: string; out AUnitId: string): Boolean;
    function ConversionFactor(const AEstablishmentId, AProductId, AUnitId: string): Int64;
    function AllowNegative(const AEstablishmentId, AProductId: string): Boolean;
    // Ficha do produto e suas linhas (insumos em milésimos da unidade base).
    function LoadRecipeByProduct(const AEstablishmentId, AProductId: string;
      out ALines: TArray<TStockRecipeLine>; out AYieldMilli: Int64): Boolean;
    function LoadRecipeById(const AEstablishmentId, ARecipeId: string;
      out AProductId: string; out ALines: TArray<TStockRecipeLine>;
      out AYieldMilli: Int64): Boolean;
    procedure LockBalance(const ACompanyId, AEstablishmentId, AWarehouseId, AProductId: string;
      out ABalanceId: string; out AQuantity, AReserved, ACost: Int64; out AVersion: Integer);
    procedure UpdateBalance(const ABalanceId: string; const AExpectedVersion: Integer;
      const AQuantity, AReserved, ACost: Int64);
    procedure AddMovement(const AMovement: TStockMovement);
    function FindMovement(const AEstablishmentId, AId: string; out AMovement: TStockMovement): Boolean;
    function MovementIdByKey(const AEstablishmentId, AKey: string): string;
    function ReceiptIdByKey(const AEstablishmentId, AKey: string): string;
    function ReceiptIdByNfeKey(const AEstablishmentId, AKey: string): string;
    function LoadReceipt(const AEstablishmentId, AId: string; out AReceipt: TStockReceipt): Boolean;
    procedure InsertReceipt(const AReceipt: TStockReceipt; const ACompanyId, AEstablishmentId,
      AWarehouseId, AIdempotencyKey, AActorId, AAt: string);
    procedure InsertReceiptLine(const AEstablishmentId, ACompanyId, AReceiptId: string;
      const ALine: TStockReceiptLine);
    function TransferIdByKey(const AEstablishmentId, AKey: string): string;
    function LoadTransfer(const AEstablishmentId, AId: string; out ATransfer: TStockTransfer): Boolean;
    procedure InsertTransfer(const ATransfer: TStockTransfer; const ACompanyId, AEstablishmentId,
      AIdempotencyKey, AActorId: string);
    procedure InsertTransferLine(const ACompanyId, AEstablishmentId, ATransferId: string;
      const ALine: TStockTransferLine);
    function CountIdByKey(const AEstablishmentId, AKey: string): string;
    function LoadCount(const AEstablishmentId, AId: string; out ACount: TStockCount): Boolean;
    procedure InsertCount(const ACount: TStockCount; const ACompanyId, AEstablishmentId,
      AWarehouseId, AIdempotencyKey, AActorId: string);
    procedure InsertCountLine(const ACompanyId, AEstablishmentId, ACountId: string;
      const ALine: TStockCountLine);
    function ListCounts(const AEstablishmentId: string; const ALimit: Integer): TArray<TStockCount>;
    function ListProductions(const AEstablishmentId: string; const ALimit: Integer): TArray<TStockProduction>;
    function ProductionIdByKey(const AEstablishmentId, AKey: string): string;
    function LoadProduction(const AEstablishmentId, AId: string;
      out AProduction: TStockProduction): Boolean;
    procedure InsertProduction(const AProduction: TStockProduction; const ACompanyId,
      AEstablishmentId, AWarehouseId, AIdempotencyKey, AActorId: string);
    procedure InsertProductionLine(const ACompanyId, AEstablishmentId, AProductionId: string;
      const ALine: TStockProductionLine);
    function ListBalances(const AEstablishmentId, AWarehouseId, ASearch: string;
      const ABelowMinimum: Boolean; const ALimit: Integer): TArray<TStockBalance>;
    // Contadores agregados do estoque. AWarehouseId vazio considera todos os depósitos ativos.
    function Indicators(const AEstablishmentId, AWarehouseId: string): TStockIndicators;
    function ListMovements(const AEstablishmentId, AProductId, AWarehouseId, AKind: string;
      const ALimit: Integer): TArray<TStockMovement>;
    function ReversalExists(const AEstablishmentId, AMovementId: string): Boolean;
  end;

  TStockService = class
  private
    FWork: IUnitOfWork;
    FRepository: IStockRepository;
    FRecords: IRecordRepository;
    FAuthorizer: IAuthorizer;
    FSecurity: TSecurityService;
    function Start(const AToken, AEstablishmentId, APermission, ARequestId, AOrigin: string): TAccessContext;
    procedure Fail(const E: Exception);
    procedure RequireWarehouse(const AContext: TAccessContext; const AWarehouseId: string);
    function ApplyMovement(const AContext: TAccessContext; const AWarehouseId, AProductId, AKind: string;
      const ADeltaMilli, AUnitCostCents: Int64; const AReason, AOriginType, AOriginId, AOriginLineId,
      AIdempotencyKey, AReversesId, AAt: string): TStockMovement;
    function EnsureIdempotentMovement(const AContext: TAccessContext; const AKey: string): TStockMovement;
    // Núcleo único de gravação de entrada, compartilhado pela entrada manual e pela importação
    // de NF-e: valida, grava cabeçalho/linhas e aplica os movimentos de entrada. Não abre nem
    // confirma transação; o chamador autenticado controla o commit.
    function ReceiveWithin(const AContext: TAccessContext; const AWarehouseId, ASupplierName,
      ADocument, ANfeKey, AIdempotencyKey: string;
      const ALines: TArray<TStockLineInput>): TStockReceipt;
    // Converte a quantidade comercial do item da comanda para milésimos da unidade base do
    // produto, usando a conversão cadastrada (ou a própria unidade base da política).
    function OrderLineBaseMilli(const AContext: TAccessContext; const AProductId,
      AUnitCode: string; const AQuantity: Integer): Int64;
    // Explode a ficha (com detecção de ciclo) devolvendo os insumos folha na unidade base.
    function Explode(const AContext: TAccessContext; const AProductId: string;
      const AQuantityMilli: Int64): TArray<TStockExplosionLine>;
    // Baixa um insumo folha da venda, idempotente por item + insumo. Reaproveita ApplyMovement.
    procedure ConsumeLeaf(const AContext: TAccessContext; const AWarehouseId, AOrderId,
      AItemId, AProductId: string; const AQuantityMilli: Int64; const AAt: string);
    // Baixa de venda na transação corrente: uma única vez por comanda/itens, conforme a
    // política de cada produto (NONE/DIRECT/RECIPE/BATCH). Não abre transação nem autoriza.
    procedure ConsumeOrderWithin(const AContext: TAccessContext; const AOrderId: string;
      const ALines: TArray<TOrderStockLine>);
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IStockRepository;
      const ARecords: IRecordRepository; const AAuthorizer: IAuthorizer; ASecurity: TSecurityService);
    destructor Destroy; override;
    function Balances(const AToken, AEstablishmentId, AWarehouseId, ASearch: string;
      const ABelowMinimum: Boolean; const ALimit: Integer; const ARequestId, AOrigin: string): TArray<TStockBalance>;
    // ST09: indicadores para o painel. Somente leitura; depósito opcional restringe os
    // contadores derivados de saldo (a política/produtos rastreados é por filial).
    function Indicators(const AToken, AEstablishmentId, AWarehouseId: string;
      const ARequestId, AOrigin: string): TStockIndicators;
    function Movements(const AToken, AEstablishmentId, AProductId, AWarehouseId, AKind: string;
      const ALimit: Integer; const ARequestId, AOrigin: string): TArray<TStockMovement>;
    function Receive(const AToken, AEstablishmentId, AWarehouseId, ASupplierName, ADocument,
      AIdempotencyKey: string; const ALines: TArray<TStockLineInput>;
      const ARequestId, AOrigin: string): TStockReceipt;
    // Importa uma NF-e já autorizada: extrai fornecedor, documento/chave e itens do XML e aplica
    // exatamente o mesmo caminho de entrada da conferência manual. Rejeita XML malformado,
    // produto/unidade desconhecidos e chave de acesso já importada (duplicidade fiscal).
    function ImportNfe(const AToken, AEstablishmentId, AWarehouseId, AXml, AIdempotencyKey,
      ARequestId, AOrigin: string): TStockReceipt;
    // Seam de composição/teste: contexto já autorizado por 'stock.receive' (sem autenticar).
    function ImportNfeWithin(const AContext: TAccessContext; const AWarehouseId, AXml,
      AIdempotencyKey: string): TStockReceipt;
    function Issue(const AToken, AEstablishmentId, AWarehouseId, AProductId, AReason,
      AIdempotencyKey: string; const AQuantityMilli, AUnitCostCents: Int64;
      const ARequestId, AOrigin: string): TStockMovement;
    function Transfer(const AToken, AEstablishmentId, AFromWarehouseId, AToWarehouseId, AReason,
      AIdempotencyKey: string; const ALines: TArray<TStockLineInput>;
      const ARequestId, AOrigin: string): TStockTransfer;
    function Reverse(const AToken, AEstablishmentId, AMovementId, AReason,
      AIdempotencyKey: string; const ARequestId, AOrigin: string): TStockMovement;
    // Inventário (ST05): confere cada produto contra o saldo e gera um ajuste por diferença,
    // gravando o documento e as linhas na mesma transação. Idempotente pela chave.
    function CreateCount(const AToken, AEstablishmentId, AWarehouseId, ANotes,
      AIdempotencyKey: string; const ALines: TArray<TStockCountInput>;
      const ARequestId, AOrigin: string): TStockCount;
    function Counts(const AToken, AEstablishmentId: string; const ALimit: Integer;
      const ARequestId, AOrigin: string): TArray<TStockCount>;
    function Productions(const AToken, AEstablishmentId: string; const ALimit: Integer;
      const ARequestId, AOrigin: string): TArray<TStockProduction>;
    // Produção (ST07): explode a ficha, baixa os insumos e dá entrada no produto acabado com
    // o custo médio apurado dos insumos. Tudo na mesma transação; idempotente pela chave.
    function Produce(const AToken, AEstablishmentId, AWarehouseId, AProductId, ANotes,
      AIdempotencyKey: string; const AQuantityMilli: Int64;
      const ARequestId, AOrigin: string): TStockProduction;
    // Consulta somente leitura da explosão da ficha (quantidade padrão = rendimento).
    function RecipeExplosion(const AToken, AEstablishmentId, ARecipeId: string;
      const AQuantityMilli: Int64; const ARequestId, AOrigin: string): TArray<TStockExplosionLine>;
  end;

  // Adaptador injetado em TOrderService. Compartilha a MESMA unidade de trabalho/conexão do
  // pedido: a baixa roda dentro da transação do pagamento e o rollback do pagamento desfaz a
  // baixa. O serviço interno não autentica de novo (o contexto já veio autorizado pelo pedido).
  TOrderStockConsumer = class(TInterfacedObject, IOrderStockConsumer)
  private
    FService: TStockService;
  public
    constructor Create(const AService: TStockService);
    destructor Destroy; override;
    procedure ConsumeOrder(const AContext: TAccessContext; const AOrderId: string;
      const ALines: TArray<TOrderStockLine>);
  end;

  IStockServiceFactory = interface
    ['{1B7D3E64-9A28-4C05-B7F1-3E8D6A2C4F09}']
    function CreateStockService: TStockService;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors;

const
  MaxQuantityMilli = Int64(9000000000000000);

function UtcNowText: string;
begin
  Result := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"',
    TTimeZone.Local.ToUniversalTime(Now));
end;

function NewId: string;
begin
  Result := LowerCase(TGUID.NewGuid.ToString.Substring(1, 36));
end;

// Chave determinística por comanda/item/insumo. Cabe em 80 caracteres (prefixo + SHA-256)
// e garante que um reenvio do pagamento não baixe o mesmo item duas vezes.
function SaleKey(const AOrderId, AItemId, AProductId: string): string;
begin
  Result := 'sale-' + THashSHA2.GetHashString(AOrderId + '|' + AItemId + '|' + AProductId);
end;

constructor TStockService.Create(const AWork: IUnitOfWork; const ARepository: IStockRepository;
  const ARecords: IRecordRepository; const AAuthorizer: IAuthorizer; ASecurity: TSecurityService);
begin
  inherited Create;
  FWork := AWork;
  FRepository := ARepository;
  FRecords := ARecords;
  FAuthorizer := AAuthorizer;
  FSecurity := ASecurity;
end;

destructor TStockService.Destroy;
begin
  FSecurity.Free;
  inherited;
end;

procedure TStockService.Fail(const E: Exception);
begin
  if FWork.IsActive then FWork.Rollback;
end;

function TStockService.Start(const AToken, AEstablishmentId, APermission, ARequestId,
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

procedure TStockService.RequireWarehouse(const AContext: TAccessContext; const AWarehouseId: string);
begin
  if not IsCanonicalId(LowerCase(AWarehouseId)) or
    not FRepository.WarehouseExists(AContext.Scope.EstablishmentId, LowerCase(AWarehouseId)) then
    raise EDomainValidation.Create('invalid_field:warehouse_id');
end;

// Aplica um movimento e atualiza o saldo na mesma transação. Positivo = entrada; negativo = saída.
function TStockService.ApplyMovement(const AContext: TAccessContext; const AWarehouseId, AProductId,
  AKind: string; const ADeltaMilli, AUnitCostCents: Int64; const AReason, AOriginType, AOriginId,
  AOriginLineId, AIdempotencyKey, AReversesId, AAt: string): TStockMovement;
var
  BalanceId, Code, Description, WarehouseId, CompanyId: string;
  Quantity, Reserved, Cost, NewQuantity, NewCost: Int64;
  Version: Integer;
begin
  WarehouseId := LowerCase(AWarehouseId);
  CompanyId := AContext.Scope.CompanyId;
  if ADeltaMilli = 0 then raise EDomainValidation.Create('invalid_quantity');
  if not FRepository.ResolveProduct(CompanyId, AProductId, Code, Description) then
    raise EDomainValidation.Create('invalid_field:product_id');

  FRepository.LockBalance(CompanyId, AContext.Scope.EstablishmentId, WarehouseId, AProductId,
    BalanceId, Quantity, Reserved, Cost, Version);

  if (ADeltaMilli < 0) and not FRepository.AllowNegative(AContext.Scope.EstablishmentId, AProductId) and
    (Quantity + ADeltaMilli < 0) then
    raise EDomainValidation.Create('insufficient_stock');

  NewQuantity := Quantity + ADeltaMilli;
  if (ADeltaMilli > 0) and (NewQuantity > MaxQuantityMilli) then
    raise EDomainValidation.Create('invalid_quantity');

  // Custo médio ponderado apenas na entrada, e somente sobre saldo positivo. Saídas preservam o
  // custo vigente; saldo negativo ao receber assume o custo da reposição (provisório -> real).
  NewCost := Cost;
  if ADeltaMilli > 0 then
    NewCost := TStockRules.WeightedCostCents(Quantity, Cost, ADeltaMilli, AUnitCostCents);

  FRepository.UpdateBalance(BalanceId, Version, NewQuantity, Reserved, NewCost);

  Result := Default(TStockMovement);
  Result.Id := NewId;
  Result.CompanyId := CompanyId;
  Result.EstablishmentId := AContext.Scope.EstablishmentId;
  Result.WarehouseId := WarehouseId;
  Result.ProductId := AProductId;
  Result.ProductCode := Code;
  Result.ProductDescription := Description;
  Result.Kind := AKind;
  Result.QuantityMilli := ADeltaMilli;
  if ADeltaMilli < 0 then
    Result.UnitCostCents := Cost
  else
    Result.UnitCostCents := AUnitCostCents;
  Result.BalanceAfterMilli := NewQuantity;
  Result.OccurredAt := AAt;
  Result.ActorId := AContext.Identity.UserId;
  Result.Reason := AReason;
  Result.OriginType := AOriginType;
  Result.OriginId := AOriginId;
  Result.OriginLineId := AOriginLineId;
  Result.IdempotencyKey := AIdempotencyKey;
  Result.ReversesMovementId := AReversesId;
  FRepository.AddMovement(Result);
end;

function TStockService.EnsureIdempotentMovement(const AContext: TAccessContext;
  const AKey: string): TStockMovement;
var
  Id: string;
begin
  if AKey = '' then Exit(Default(TStockMovement));
  Id := FRepository.MovementIdByKey(AContext.Scope.EstablishmentId, AKey);
  if Id = '' then Exit(Default(TStockMovement));
  if not FRepository.FindMovement(AContext.Scope.EstablishmentId, Id, Result) then
    raise ERecordNotFound.Create('not_found');
end;

function TStockService.Balances(const AToken, AEstablishmentId, AWarehouseId, ASearch: string;
  const ABelowMinimum: Boolean; const ALimit: Integer; const ARequestId, AOrigin: string): TArray<TStockBalance>;
var
  Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'stock.read', ARequestId, AOrigin);
  try
    if (AWarehouseId <> '') and not IsCanonicalId(LowerCase(AWarehouseId)) then
      raise EDomainValidation.Create('invalid_field:warehouse_id');
    if (ALimit < 1) or (ALimit > 1000) then raise EDomainValidation.Create('invalid_field:limit');
    Result := FRepository.ListBalances(Context.Scope.EstablishmentId, LowerCase(AWarehouseId),
      Trim(ASearch), ABelowMinimum, ALimit);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

// Indicadores agregados (ST09). Depósito é opcional; quando informado, precisa ser canônico e
// restringe os contadores de saldo no repositório.
function TStockService.Indicators(const AToken, AEstablishmentId, AWarehouseId: string;
  const ARequestId, AOrigin: string): TStockIndicators;
var
  Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'stock.read', ARequestId, AOrigin);
  try
    if (AWarehouseId <> '') and not IsCanonicalId(LowerCase(AWarehouseId)) then
      raise EDomainValidation.Create('invalid_field:warehouse_id');
    Result := FRepository.Indicators(Context.Scope.EstablishmentId, LowerCase(AWarehouseId));
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TStockService.Movements(const AToken, AEstablishmentId, AProductId, AWarehouseId,
  AKind: string; const ALimit: Integer; const ARequestId, AOrigin: string): TArray<TStockMovement>;
var
  Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'stock.read', ARequestId, AOrigin);
  try
    if (AProductId <> '') and not IsCanonicalId(LowerCase(AProductId)) then
      raise EDomainValidation.Create('invalid_field:product_id');
    if (AWarehouseId <> '') and not IsCanonicalId(LowerCase(AWarehouseId)) then
      raise EDomainValidation.Create('invalid_field:warehouse_id');
    if (AKind <> '') and not CharInSet(AKind[1], ['a'..'z']) then
      raise EDomainValidation.Create('invalid_field:kind');
    if (ALimit < 1) or (ALimit > 1000) then raise EDomainValidation.Create('invalid_field:limit');
    Result := FRepository.ListMovements(Context.Scope.EstablishmentId, LowerCase(AProductId),
      LowerCase(AWarehouseId), LowerCase(AKind), ALimit);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TStockService.Receive(const AToken, AEstablishmentId, AWarehouseId, ASupplierName,
  ADocument, AIdempotencyKey: string; const ALines: TArray<TStockLineInput>;
  const ARequestId, AOrigin: string): TStockReceipt;
var
  Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'stock.receive', ARequestId, AOrigin);
  try
    Result := ReceiveWithin(Context, AWarehouseId, ASupplierName, ADocument, '', AIdempotencyKey,
      ALines);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TStockService.ReceiveWithin(const AContext: TAccessContext; const AWarehouseId,
  ASupplierName, ADocument, ANfeKey, AIdempotencyKey: string;
  const ALines: TArray<TStockLineInput>): TStockReceipt;
var
  ExistingId, At, CompanyId: string;
  I: Integer;
  Line: TStockLineInput;
  Applied: TStockMovement;
begin
  if AIdempotencyKey = '' then raise EDomainValidation.Create('required_field:idempotency_key');
  if Length(AIdempotencyKey) > 80 then raise EDomainValidation.Create('invalid_field:idempotency_key');
  ExistingId := FRepository.ReceiptIdByKey(AContext.Scope.EstablishmentId, AIdempotencyKey);
  if ExistingId <> '' then
  begin
    if not FRepository.LoadReceipt(AContext.Scope.EstablishmentId, ExistingId, Result) then
      raise ERecordNotFound.Create('not_found');
    Exit;
  end;
  RequireWarehouse(AContext, AWarehouseId);
  if Length(ALines) = 0 then raise EDomainValidation.Create('required_field:lines');
  At := UtcNowText;
  CompanyId := AContext.Scope.CompanyId;

  Result := Default(TStockReceipt);
  Result.Id := NewId;
  Result.WarehouseId := LowerCase(AWarehouseId);
  Result.SupplierName := Trim(ASupplierName);
  Result.Document := Trim(ADocument);
  Result.NfeKey := Trim(ANfeKey);
  Result.ConfirmedAt := At;
  Result.TotalCents := 0;

  // Primeira passagem: valida tudo e congela fator/quantidade/custo de cada linha antes de
  // gravar qualquer coisa (falha de validação não deixa documento parcial).
  SetLength(Result.Lines, Length(ALines));
  for I := 0 to High(ALines) do
  begin
    Line := ALines[I];
    if not IsCanonicalId(LowerCase(Line.ProductId)) or
      not FRepository.UnitExists(CompanyId, LowerCase(Line.UnitId)) then
      raise EDomainValidation.Create('invalid_field:product_id');
    if (Line.QuantityMilli <= 0) or (Line.QuantityMilli > MaxQuantityMilli) then
      raise EDomainValidation.Create('invalid_quantity');
    if (Line.UnitCostCents < 0) or (Line.UnitCostCents > Int64(99999999999)) then
      raise EDomainValidation.Create('invalid_field:unit_cost_cents');
    Result.Lines[I].ProductId := LowerCase(Line.ProductId);
    Result.Lines[I].UnitId := LowerCase(Line.UnitId);
    Result.Lines[I].QuantityMilli := Line.QuantityMilli;
    Result.Lines[I].FactorMilli := FRepository.ConversionFactor(
      AContext.Scope.EstablishmentId, Result.Lines[I].ProductId, Result.Lines[I].UnitId);
    Result.Lines[I].BaseQuantityMilli :=
      TStockRules.BaseQuantityMilli(Line.QuantityMilli, Result.Lines[I].FactorMilli);
    if Result.Lines[I].BaseQuantityMilli <= 0 then
      raise EDomainValidation.Create('invalid_quantity');
    Result.Lines[I].UnitCostCents := Line.UnitCostCents;
    // Custo por unidade base, arredondado ao centavo mais próximo (sem float).
    Result.Lines[I].BaseCostCents :=
      TStockRules.BaseCostCents(Line.UnitCostCents, Result.Lines[I].FactorMilli);
    Result.TotalCents := Result.TotalCents +
      TStockRules.LineTotalCents(Line.QuantityMilli, Line.UnitCostCents);
  end;

  FRepository.InsertReceipt(Result, CompanyId, AContext.Scope.EstablishmentId, Result.WarehouseId,
    AIdempotencyKey, AContext.Identity.UserId, At);

  for I := 0 to High(Result.Lines) do
  begin
    Applied := ApplyMovement(AContext, Result.WarehouseId, Result.Lines[I].ProductId, 'receipt',
      Result.Lines[I].BaseQuantityMilli, Result.Lines[I].BaseCostCents, '', 'receipt', Result.Id,
      Result.Lines[I].ProductId, '', '', At);
    Result.Lines[I].MovementId := Applied.Id;
    FRepository.InsertReceiptLine(AContext.Scope.EstablishmentId, CompanyId, Result.Id,
      Result.Lines[I]);
  end;
end;

function TStockService.ImportNfe(const AToken, AEstablishmentId, AWarehouseId, AXml,
  AIdempotencyKey, ARequestId, AOrigin: string): TStockReceipt;
var
  Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'stock.receive', ARequestId, AOrigin);
  try
    Result := ImportNfeWithin(Context, AWarehouseId, AXml, AIdempotencyKey);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TStockService.ImportNfeWithin(const AContext: TAccessContext; const AWarehouseId,
  AXml, AIdempotencyKey: string): TStockReceipt;
var
  Nfe: TNfeDocument;
  Items: TArray<TStockLineInput>;
  I: Integer;
  ExistingId, ProductId, UnitId, ProductCode, Description, MappedUnitId: string;
  Line: TStockLineInput;
begin
  if AIdempotencyKey = '' then raise EDomainValidation.Create('required_field:idempotency_key');
  if Length(AIdempotencyKey) > 80 then raise EDomainValidation.Create('invalid_field:idempotency_key');
  // Mesma chave de idempotência da conferência manual: repetir devolve o mesmo recebimento.
  ExistingId := FRepository.ReceiptIdByKey(AContext.Scope.EstablishmentId, AIdempotencyKey);
  if ExistingId <> '' then
  begin
    if not FRepository.LoadReceipt(AContext.Scope.EstablishmentId, ExistingId, Result) then
      raise ERecordNotFound.Create('not_found');
    Exit;
  end;
  RequireWarehouse(AContext, AWarehouseId);
  try
    Nfe := TNfeXml.Parse(AXml);
  except
    on E: ENfeParseError do raise EDomainValidation.Create('invalid_field:xml');
  end;
  // A chave de acesso é única por filial: impedir reimportação do mesmo documento fiscal.
  if FRepository.ReceiptIdByNfeKey(AContext.Scope.EstablishmentId, Nfe.AccessKey) <> '' then
    raise ERecordConflict.Create('duplicate_nfe_key');

  SetLength(Items, Length(Nfe.Items));
  for I := 0 to High(Nfe.Items) do
  begin
    if not FRepository.ResolveProductByCode(AContext.Scope.CompanyId, Nfe.Items[I].ProductCode,
      Nfe.Items[I].Ean, ProductId, UnitId, ProductCode, Description) then
      raise EDomainValidation.Create('invalid_field:product_code');
    // A unidade comercial da NF-e pode não estar cadastrada: nesse caso usa a unidade padrão
    // do produto e a conversão/política vigente decide o fator.
    if Nfe.Items[I].UnitCode <> '' then
    begin
      if not FRepository.ResolveUnitByCode(AContext.Scope.CompanyId, Nfe.Items[I].UnitCode,
        MappedUnitId) then
        raise EDomainValidation.Create('invalid_field:unit_code');
      UnitId := MappedUnitId;
    end;
    Line.ProductId := ProductId;
    Line.UnitId := UnitId;
    Line.QuantityMilli := Nfe.Items[I].QuantityMilli;
    Line.UnitCostCents := Nfe.Items[I].UnitCostCents;
    Items[I] := Line;
  end;

  Result := ReceiveWithin(AContext, AWarehouseId, Nfe.SupplierName, Nfe.Number, Nfe.AccessKey,
    AIdempotencyKey, Items);
end;

function TStockService.Issue(const AToken, AEstablishmentId, AWarehouseId, AProductId, AReason,
  AIdempotencyKey: string; const AQuantityMilli, AUnitCostCents: Int64;
  const ARequestId, AOrigin: string): TStockMovement;
var
  Context: TAccessContext;
  At: string;
begin
  Context := Start(AToken, AEstablishmentId, 'stock.adjust', ARequestId, AOrigin);
  try
    if Trim(AReason) = '' then raise EDomainValidation.Create('required_field:reason');
    if Length(AReason) > 255 then raise EDomainValidation.Create('invalid_field:reason');
    if (AQuantityMilli <= 0) or (AQuantityMilli > MaxQuantityMilli) then
      raise EDomainValidation.Create('invalid_quantity');
    if AIdempotencyKey <> '' then
    begin
      Result := EnsureIdempotentMovement(Context, AIdempotencyKey);
      if Result.Id <> '' then
      begin
        FWork.Commit;
        Exit;
      end;
    end;
    RequireWarehouse(Context, AWarehouseId);
    At := UtcNowText;
    Result := ApplyMovement(Context, LowerCase(AWarehouseId), LowerCase(AProductId), 'issue',
      -AQuantityMilli, AUnitCostCents, Trim(AReason), 'manual', '', '', AIdempotencyKey, '', At);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TStockService.Transfer(const AToken, AEstablishmentId, AFromWarehouseId, AToWarehouseId,
  AReason, AIdempotencyKey: string; const ALines: TArray<TStockLineInput>;
  const ARequestId, AOrigin: string): TStockTransfer;
var
  Context: TAccessContext;
  ExistingId, At, CompanyId: string;
  I: Integer;
  Applied: TStockMovement;
begin
  Context := Start(AToken, AEstablishmentId, 'stock.transfer', ARequestId, AOrigin);
  try
    if AIdempotencyKey = '' then raise EDomainValidation.Create('required_field:idempotency_key');
    if LowerCase(AFromWarehouseId) = LowerCase(AToWarehouseId) then
      raise EDomainValidation.Create('invalid_field:to_warehouse_id');
    ExistingId := FRepository.TransferIdByKey(Context.Scope.EstablishmentId, AIdempotencyKey);
    if ExistingId <> '' then
    begin
      if not FRepository.LoadTransfer(Context.Scope.EstablishmentId, ExistingId, Result) then
        raise ERecordNotFound.Create('not_found');
      FWork.Commit;
      Exit;
    end;
    RequireWarehouse(Context, AFromWarehouseId);
    RequireWarehouse(Context, AToWarehouseId);
    if Length(ALines) = 0 then raise EDomainValidation.Create('required_field:lines');
    At := UtcNowText;
    CompanyId := Context.Scope.CompanyId;

    Result := Default(TStockTransfer);
    Result.Id := NewId;
    Result.FromWarehouseId := LowerCase(AFromWarehouseId);
    Result.ToWarehouseId := LowerCase(AToWarehouseId);
    Result.Reason := Trim(AReason);
    Result.OccurredAt := At;
    FRepository.InsertTransfer(Result, CompanyId, Context.Scope.EstablishmentId, AIdempotencyKey,
      Context.Identity.UserId);

    SetLength(Result.Lines, Length(ALines));
    for I := 0 to High(ALines) do
    begin
      if (ALines[I].QuantityMilli <= 0) or (ALines[I].QuantityMilli > MaxQuantityMilli) then
        raise EDomainValidation.Create('invalid_quantity');
      // Saída primeiro (valida disponibilidade); entrada com o mesmo custo de origem.
      Applied := ApplyMovement(Context, Result.FromWarehouseId, LowerCase(ALines[I].ProductId),
        'transfer_out', -ALines[I].QuantityMilli, 0, Trim(AReason), 'transfer', Result.Id,
        ALines[I].ProductId, '', '', At);
      Result.Lines[I].ProductId := LowerCase(ALines[I].ProductId);
      Result.Lines[I].QuantityMilli := ALines[I].QuantityMilli;
      Result.Lines[I].MovementOutId := Applied.Id;
      Result.Lines[I].MovementInId := ApplyMovement(Context, Result.ToWarehouseId,
        Result.Lines[I].ProductId, 'transfer_in', ALines[I].QuantityMilli,
        Applied.UnitCostCents, Trim(AReason), 'transfer', Result.Id, ALines[I].ProductId, '', '',
        At).Id;
      FRepository.InsertTransferLine(CompanyId, Context.Scope.EstablishmentId, Result.Id,
        Result.Lines[I]);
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

function TStockService.Reverse(const AToken, AEstablishmentId, AMovementId, AReason,
  AIdempotencyKey: string; const ARequestId, AOrigin: string): TStockMovement;
var
  Context: TAccessContext;
  Original: TStockMovement;
begin
  Context := Start(AToken, AEstablishmentId, 'stock.reverse', ARequestId, AOrigin);
  try
    if Trim(AReason) = '' then raise EDomainValidation.Create('required_field:reason');
    if AIdempotencyKey <> '' then
    begin
      Result := EnsureIdempotentMovement(Context, AIdempotencyKey);
      if Result.Id <> '' then
      begin
        FWork.Commit;
        Exit;
      end;
    end;
    if not IsCanonicalId(LowerCase(AMovementId)) or
      not FRepository.FindMovement(Context.Scope.EstablishmentId, LowerCase(AMovementId), Original) then
      raise ERecordNotFound.Create('not_found');
    if Original.Kind = 'reversal' then raise EDomainValidation.Create('cannot_reverse_reversal');
    if FRepository.ReversalExists(Context.Scope.EstablishmentId, Original.Id) then
      raise ERecordConflict.Create('movement_already_reversed');
    Result := ApplyMovement(Context, Original.WarehouseId, Original.ProductId, 'reversal',
      -Original.QuantityMilli, Original.UnitCostCents, Trim(AReason), 'reversal', Original.Id, '',
      AIdempotencyKey, Original.Id, UtcNowText);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

// ---------------------------------------------------------------------------------------------
// ST04 — baixa de venda dentro da transação do pagamento.
// ---------------------------------------------------------------------------------------------

function TStockService.OrderLineBaseMilli(const AContext: TAccessContext; const AProductId,
  AUnitCode: string; const AQuantity: Integer): Int64;
var
  UnitId, SoldUnitId: string;
  Factor: Int64;
begin
  if AQuantity <= 0 then raise EDomainValidation.Create('invalid_quantity');
  if not FRepository.ProductUnit(AContext.Scope.CompanyId, AProductId, UnitId) then
    raise EDomainValidation.Create('invalid_field:product_id');
  // A unidade vendida pode diferir da unidade base do produto (ex.: dose x unidade). A conversão
  // cadastrada é obrigatória; sem ela o repositório devolve 'missing_conversion'.
  if AUnitCode <> '' then
  begin
    if not FRepository.ResolveUnitByCode(AContext.Scope.CompanyId, AUnitCode, SoldUnitId) then
      raise EDomainValidation.Create('invalid_field:unit_code');
    UnitId := SoldUnitId;
  end;
  Factor := FRepository.ConversionFactor(AContext.Scope.EstablishmentId, AProductId, UnitId);
  Result := TStockRules.BaseQuantityMilli(Int64(AQuantity) * 1000, Factor);
  if (Result <= 0) or (Result > MaxQuantityMilli) then
    raise EDomainValidation.Create('invalid_quantity');
end;

function TStockService.Explode(const AContext: TAccessContext; const AProductId: string;
  const AQuantityMilli: Int64): TArray<TStockExplosionLine>;
begin
  try
    Result := TStockRules.ExplodeRecipe(AProductId, AQuantityMilli,
      function(const AProduct: string; out ARecipeLines: TArray<TStockRecipeLine>;
        out AYieldMilli: Int64): Boolean
      begin
        Result := FRepository.LoadRecipeByProduct(AContext.Scope.EstablishmentId, AProduct,
          ARecipeLines, AYieldMilli);
      end);
  except
    on E: EStockRule do raise EDomainValidation.Create(E.Message);
  end;
end;

procedure TStockService.ConsumeLeaf(const AContext: TAccessContext; const AWarehouseId, AOrderId,
  AItemId, AProductId: string; const AQuantityMilli: Int64; const AAt: string);
var
  Key: string;
begin
  if AQuantityMilli <= 0 then Exit;
  Key := SaleKey(AOrderId, AItemId, AProductId);
  // Reenvio do pagamento: o movimento daquele item/insumo já existe, não baixa de novo.
  if FRepository.MovementIdByKey(AContext.Scope.EstablishmentId, Key) <> '' then Exit;
  // Saída de venda com origem rastreável (order/origin_line). O saldo controla o bloqueio por
  // falta de estoque; saldo negativo só ocorre se a política permitir explicitamente.
  ApplyMovement(AContext, AWarehouseId, AProductId, 'sale', -AQuantityMilli, 0,
    'Baixa por venda', 'order', AOrderId, AItemId, Key, '', AAt);
end;

procedure TStockService.ConsumeOrderWithin(const AContext: TAccessContext; const AOrderId: string;
  const ALines: TArray<TOrderStockLine>);
var
  WarehouseId, Mode, ProductId: string;
  Resolved: Boolean;
  Line: TOrderStockLine;
  BaseMilli: Int64;
  Leaves: TArray<TStockExplosionLine>;
  Leaf: TStockExplosionLine;
  RecipeLines: TArray<TStockRecipeLine>;
  YieldMilli: Int64;
  At: string;
begin
  if Length(ALines) = 0 then Exit;
  At := UtcNowText;
  WarehouseId := '';
  Resolved := False;
  for Line in ALines do
  begin
    ProductId := LowerCase(Line.ProductId);
    if (ProductId = '') or (Line.Quantity <= 0) then Continue;
    Mode := LowerCase(FRepository.PolicyMode(AContext.Scope.EstablishmentId, ProductId));
    // Produto sem política (ou NONE) não movimenta estoque: é o padrão dos produtos existentes.
    if (Mode = '') or (Mode = 'none') then Continue;
    if not Resolved then
    begin
      WarehouseId := FRepository.DefaultWarehouseId(AContext.Scope.EstablishmentId);
      Resolved := True;
    end;
    // Filial sem depósito padrão não opera estoque; a venda não é bloqueada por configuração
    // ausente (não há base documental para bloquear a venda).
    if WarehouseId = '' then Exit;
    BaseMilli := OrderLineBaseMilli(AContext, ProductId, Line.UnitCode, Line.Quantity);
    if Mode = 'recipe' then
    begin
      if not FRepository.LoadRecipeByProduct(AContext.Scope.EstablishmentId, ProductId,
        RecipeLines, YieldMilli) or (Length(RecipeLines) = 0) then
        raise EDomainValidation.Create('missing_recipe');
      Leaves := Explode(AContext, ProductId, BaseMilli);
      for Leaf in Leaves do
        ConsumeLeaf(AContext, WarehouseId, AOrderId, Line.ItemId, LowerCase(Leaf.ProductId),
          Leaf.QuantityMilli, At);
    end
    else if (Mode = 'direct') or (Mode = 'batch') then
      // BATCH é produzido em lote; a venda debita o produto acabado como uma saída direta e só
      // pode ocorrer depois que o lote existir (a falta de saldo controla isso).
      ConsumeLeaf(AContext, WarehouseId, AOrderId, Line.ItemId, ProductId, BaseMilli, At)
    else
      raise EDomainValidation.Create('invalid_stock_policy');
  end;
end;

constructor TOrderStockConsumer.Create(const AService: TStockService);
begin
  inherited Create;
  FService := AService;
end;

destructor TOrderStockConsumer.Destroy;
begin
  FService.Free;
  inherited;
end;

procedure TOrderStockConsumer.ConsumeOrder(const AContext: TAccessContext; const AOrderId: string;
  const ALines: TArray<TOrderStockLine>);
begin
  if FService = nil then Exit;
  FService.ConsumeOrderWithin(AContext, AOrderId, ALines);
end;

// ---------------------------------------------------------------------------------------------
// ST05 — inventário/contagem.
// ---------------------------------------------------------------------------------------------

function TStockService.CreateCount(const AToken, AEstablishmentId, AWarehouseId, ANotes,
  AIdempotencyKey: string; const ALines: TArray<TStockCountInput>;
  const ARequestId, AOrigin: string): TStockCount;
var
  Context: TAccessContext;
  Existing: TStockCount;
  ExistingId, At, Notes, WarehouseId, ProductId, Code, Description, BalanceId, Reason: string;
  I, J: Integer;
  Balance, Reserved, Cost, Difference: Int64;
  Version: Integer;
  Applied: TStockMovement;
begin
  Context := Start(AToken, AEstablishmentId, 'stock.adjust', ARequestId, AOrigin);
  try
    if AIdempotencyKey = '' then raise EDomainValidation.Create('required_field:idempotency_key');
    if Length(AIdempotencyKey) > 80 then
      raise EDomainValidation.Create('invalid_field:idempotency_key');
    WarehouseId := LowerCase(AWarehouseId);
    RequireWarehouse(Context, WarehouseId);
    Notes := Trim(ANotes);
    if Length(Notes) > 255 then raise EDomainValidation.Create('invalid_field:notes');
    if Length(ALines) = 0 then raise EDomainValidation.Create('required_field:lines');
    if Length(ALines) > 200 then raise EDomainValidation.Create('invalid_field:lines');

    ExistingId := FRepository.CountIdByKey(Context.Scope.EstablishmentId, AIdempotencyKey);
    if ExistingId <> '' then
    begin
      if not FRepository.LoadCount(Context.Scope.EstablishmentId, ExistingId, Existing) then
        raise ERecordNotFound.Create('not_found');
      FWork.Commit;
      Exit(Existing);
    end;

    // Valida tudo antes de gravar qualquer linha: produto existente, quantidade plausível e
    // sem produto repetido na mesma contagem.
    for I := 0 to High(ALines) do
    begin
      ProductId := LowerCase(ALines[I].ProductId);
      if not IsCanonicalId(ProductId) or
        not FRepository.ResolveProduct(Context.Scope.CompanyId, ProductId, Code, Description) then
        raise EDomainValidation.Create('invalid_field:product_id');
      if (ALines[I].CountedMilli < 0) or (ALines[I].CountedMilli > MaxQuantityMilli) then
        raise EDomainValidation.Create('invalid_quantity');
      for J := 0 to I - 1 do
        if LowerCase(ALines[J].ProductId) = ProductId then
          raise EDomainValidation.Create('invalid_field:lines');
    end;

    At := UtcNowText;
    Result := Default(TStockCount);
    Result.Id := NewId;
    Result.WarehouseId := WarehouseId;
    Result.Notes := Notes;
    Result.ConfirmedAt := At;
    FRepository.InsertCount(Result, Context.Scope.CompanyId, Context.Scope.EstablishmentId,
      WarehouseId, AIdempotencyKey, Context.Identity.UserId);

    SetLength(Result.Lines, Length(ALines));
    for I := 0 to High(ALines) do
    begin
      ProductId := LowerCase(ALines[I].ProductId);
      FRepository.ResolveProduct(Context.Scope.CompanyId, ProductId, Code, Description);
      FRepository.LockBalance(Context.Scope.CompanyId, Context.Scope.EstablishmentId,
        WarehouseId, ProductId, BalanceId, Balance, Reserved, Cost, Version);
      Difference := TStockRules.CountDifferenceMilli(ALines[I].CountedMilli, Balance);
      Result.Lines[I] := Default(TStockCountLine);
      Result.Lines[I].ProductId := ProductId;
      Result.Lines[I].ProductCode := Code;
      Result.Lines[I].ProductDescription := Description;
      Result.Lines[I].BalanceMilli := Balance;
      Result.Lines[I].CountedMilli := ALines[I].CountedMilli;
      Result.Lines[I].DifferenceMilli := Difference;
      if Difference <> 0 then
      begin
        Reason := 'Inventário';
        if Notes <> '' then Reason := 'Inventário: ' + Notes;
        // Ajuste pela diferença no MESMO comando de escrita; entrada usa o custo médio vigente.
        Applied := ApplyMovement(Context, WarehouseId, ProductId, 'count_adjust', Difference,
          Cost, Copy(Reason, 1, 255), 'count', Result.Id, ProductId, '', '', At);
        Result.Lines[I].MovementId := Applied.Id;
      end;
      FRepository.InsertCountLine(Context.Scope.CompanyId, Context.Scope.EstablishmentId,
        Result.Id, Result.Lines[I]);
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

function TStockService.Counts(const AToken, AEstablishmentId: string; const ALimit: Integer;
  const ARequestId, AOrigin: string): TArray<TStockCount>;
var
  Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'stock.read', ARequestId, AOrigin);
  try
    if (ALimit < 1) or (ALimit > 200) then raise EDomainValidation.Create('invalid_field:limit');
    Result := FRepository.ListCounts(Context.Scope.EstablishmentId, ALimit);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

// ---------------------------------------------------------------------------------------------
// ST07 — fichas e produção.
// ---------------------------------------------------------------------------------------------

function TStockService.Productions(const AToken, AEstablishmentId: string; const ALimit: Integer;
  const ARequestId, AOrigin: string): TArray<TStockProduction>;
var
  Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'stock.read', ARequestId, AOrigin);
  try
    if (ALimit < 1) or (ALimit > 200) then raise EDomainValidation.Create('invalid_field:limit');
    Result := FRepository.ListProductions(Context.Scope.EstablishmentId, ALimit);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TStockService.Produce(const AToken, AEstablishmentId, AWarehouseId, AProductId, ANotes,
  AIdempotencyKey: string; const AQuantityMilli: Int64;
  const ARequestId, AOrigin: string): TStockProduction;
var
  Context: TAccessContext;
  Existing: TStockProduction;
  ExistingId, At, Notes, WarehouseId, ProductId, Code, Description: string;
  Leaves: TArray<TStockExplosionLine>;
  Leaf: TStockExplosionLine;
  RecipeLines: TArray<TStockRecipeLine>;
  YieldMilli, CostMilliCents, TotalCostCents: Int64;
  Applied: TStockMovement;
  I: Integer;
begin
  Context := Start(AToken, AEstablishmentId, 'stock.write', ARequestId, AOrigin);
  try
    if AIdempotencyKey = '' then raise EDomainValidation.Create('required_field:idempotency_key');
    if Length(AIdempotencyKey) > 80 then
      raise EDomainValidation.Create('invalid_field:idempotency_key');
    WarehouseId := LowerCase(AWarehouseId);
    RequireWarehouse(Context, WarehouseId);
    Notes := Trim(ANotes);
    if Length(Notes) > 255 then raise EDomainValidation.Create('invalid_field:notes');
    if (AQuantityMilli <= 0) or (AQuantityMilli > MaxQuantityMilli) then
      raise EDomainValidation.Create('invalid_quantity');
    ProductId := LowerCase(AProductId);
    if not IsCanonicalId(ProductId) or
      not FRepository.ResolveProduct(Context.Scope.CompanyId, ProductId, Code, Description) then
      raise EDomainValidation.Create('invalid_field:product_id');

    ExistingId := FRepository.ProductionIdByKey(Context.Scope.EstablishmentId, AIdempotencyKey);
    if ExistingId <> '' then
    begin
      if not FRepository.LoadProduction(Context.Scope.EstablishmentId, ExistingId, Existing) then
        raise ERecordNotFound.Create('not_found');
      FWork.Commit;
      Exit(Existing);
    end;

    if not FRepository.LoadRecipeByProduct(Context.Scope.EstablishmentId, ProductId,
      RecipeLines, YieldMilli) or (Length(RecipeLines) = 0) then
      raise EDomainValidation.Create('missing_recipe');
    // Explode antes de qualquer escrita: ciclo ou quantidade inválida falham sem efeito.
    Leaves := Explode(Context, ProductId, AQuantityMilli);
    if Length(Leaves) = 0 then raise EDomainValidation.Create('missing_recipe');

    At := UtcNowText;
    Result := Default(TStockProduction);
    Result.Id := NewId;
    Result.WarehouseId := WarehouseId;
    Result.ProductId := ProductId;
    Result.ProductCode := Code;
    Result.ProductDescription := Description;
    Result.Notes := Notes;
    Result.ProducedAt := At;
    Result.QuantityMilli := AQuantityMilli;

    SetLength(Result.Lines, Length(Leaves));
    CostMilliCents := 0;
    for I := 0 to High(Leaves) do
    begin
      Leaf := Leaves[I];
      Applied := ApplyMovement(Context, WarehouseId, LowerCase(Leaf.ProductId), 'production_out',
        -Leaf.QuantityMilli, 0, 'Produção', 'production', Result.Id, LowerCase(Leaf.ProductId),
        '', '', At);
      Result.Lines[I] := Default(TStockProductionLine);
      Result.Lines[I].ComponentProductId := LowerCase(Leaf.ProductId);
      Result.Lines[I].ComponentCode := Applied.ProductCode;
      Result.Lines[I].ComponentDescription := Applied.ProductDescription;
      Result.Lines[I].QuantityMilli := Leaf.QuantityMilli;
      Result.Lines[I].UnitCostCents := Applied.UnitCostCents;
      Result.Lines[I].MovementOutId := Applied.Id;
      Inc(CostMilliCents, Leaf.QuantityMilli * Applied.UnitCostCents);
    end;

    // Custo do lote = insumos consumidos (milésimos de centavo -> centavos), rateado pela
    // quantidade produzida. Tudo inteiro; nenhuma conversão para ponto flutuante.
    TotalCostCents := TStockRules.ProductionTotalCostCents(CostMilliCents);
    Result.UnitCostCents := TStockRules.ProductionUnitCostCents(TotalCostCents, AQuantityMilli);
    ApplyMovement(Context, WarehouseId, ProductId, 'production_in', AQuantityMilli,
      Result.UnitCostCents, 'Produção', 'production', Result.Id, ProductId, '', '', At);

    FRepository.InsertProduction(Result, Context.Scope.CompanyId, Context.Scope.EstablishmentId,
      WarehouseId, AIdempotencyKey, Context.Identity.UserId);
    for I := 0 to High(Result.Lines) do
      FRepository.InsertProductionLine(Context.Scope.CompanyId, Context.Scope.EstablishmentId,
        Result.Id, Result.Lines[I]);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TStockService.RecipeExplosion(const AToken, AEstablishmentId, ARecipeId: string;
  const AQuantityMilli: Int64; const ARequestId, AOrigin: string): TArray<TStockExplosionLine>;
var
  Context: TAccessContext;
  ProductId, RecipeId: string;
  RecipeLines: TArray<TStockRecipeLine>;
  YieldMilli, Quantity: Int64;
begin
  Context := Start(AToken, AEstablishmentId, 'stock.read', ARequestId, AOrigin);
  try
    RecipeId := LowerCase(ARecipeId);
    if not FRepository.LoadRecipeById(Context.Scope.EstablishmentId, RecipeId, ProductId,
      RecipeLines, YieldMilli) then
      raise ERecordNotFound.Create('not_found');
    if Length(RecipeLines) = 0 then raise EDomainValidation.Create('missing_recipe');
    Quantity := AQuantityMilli;
    // Sem quantidade informada, explode um rendimento da ficha (quantidade padrão da consulta).
    if Quantity = 0 then Quantity := YieldMilli;
    if (Quantity <= 0) or (Quantity > MaxQuantityMilli) then
      raise EDomainValidation.Create('invalid_quantity');
    Result := Explode(Context, ProductId, Quantity);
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
