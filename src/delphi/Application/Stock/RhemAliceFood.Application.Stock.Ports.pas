unit RhemAliceFood.Application.Stock.Ports;

// Domínio de estoque (Frente B): razão imutável, saldo como projeção transacional, custo médio
// ponderado. Quantidades em milésimos da unidade base (Int64) e custos em centavos por unidade
// base (Int64). Nenhum ponto flutuante. Escopo empresa/filial vem da autenticação, nunca do corpo.
// A baixa de venda (ST04) e a produção (ST07) reutilizam estes mesmos comandos.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, System.DateUtils, System.Hash,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Stock.Rules, RhemAliceFood.Domain.Stock.NfeRules,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Domain.Core.Exceptions;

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

implementation



end.
