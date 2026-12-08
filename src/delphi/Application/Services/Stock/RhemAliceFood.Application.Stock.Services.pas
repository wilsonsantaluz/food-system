unit RhemAliceFood.Application.Stock.Services;

// Serviços do estoque (por filial). Cadastros (depósitos, políticas, conversões, fichas e linhas)
// com stock.read/stock.write. TStockService é o razão: razão imutável, saldo como projeção
// transacional e custo médio ponderado, em milésimos da unidade base e centavos, sem ponto
// flutuante. Entrada manual e importação de NF-e (stock.receive), saída e inventário
// (stock.adjust), transferência (stock.transfer), estorno (stock.reverse), produção pela ficha
// (stock.write) e consultas (stock.read). A baixa de venda roda na transação do pedido
// (ConsumeOrderWithin), sem autenticar de novo.

interface

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Service,
  RhemAliceFood.Application.Core.RecordService, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Stock.Entities, RhemAliceFood.Domain.Stock.Rules, RhemAliceFood.Application.Stock.Ports;

const
  MaxQuantityMilli = Int64(9000000000000000);

type
  TStockWarehouseService = class(TRecordService<TStockWarehouseData, TStockWarehouse>)
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TStockWarehouse>;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
  end;

  TStockPolicyService = class(TRecordService<TStockPolicyData, TStockPolicy>)
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TStockPolicy>;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
  end;

  TStockConversionService = class(TRecordService<TStockConversionData, TStockConversion>)
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TStockConversion>;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
  end;

  TStockRecipeService = class(TRecordService<TStockRecipeData, TStockRecipe>)
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TStockRecipe>;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
  end;

  TStockRecipeLineService = class(TRecordService<TStockRecipeLineData, TStockRecipeComponent>)
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TStockRecipeComponent>;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
  end;

  TStockService = class(TScopedService)
  strict private
    FRepository: IStockRepository;
    procedure RequireWarehouse(const AContext: TAccessContext; const AWarehouseId: string);
    function ApplyMovement(const AContext: TAccessContext; const AWarehouseId, AProductId, AKind: string;
      const ADeltaMilli, AUnitCostCents: Int64; const AReason, AOriginType, AOriginId, AOriginLineId,
      AIdempotencyKey, AReversesId, AAt: string): TStockMovement;
    function EnsureIdempotentMovement(const AContext: TAccessContext; const AKey: string): TStockMovement;
    // Núcleo único de gravação de entrada (manual e NF-e): valida, grava cabeçalho/linhas e
    // aplica os movimentos. Roda na transação de quem chama.
    function ReceiveWithin(const AContext: TAccessContext; const AWarehouseId, ASupplierName,
      ADocument, ANfeKey, AIdempotencyKey: string; const ALines: TArray<TStockLineInput>): TStockReceipt;
    // Quantidade comercial do item da comanda em milésimos da unidade base do produto.
    function OrderLineBaseMilli(const AContext: TAccessContext; const AProductId, AUnitCode: string;
      const AQuantity: Integer): Int64;
    // Explode a ficha (com detecção de ciclo) devolvendo os insumos folha na unidade base.
    function Explode(const AContext: TAccessContext; const AProductId: string;
      const AQuantityMilli: Int64): TArray<TStockExplosionLine>;
    // Baixa um insumo folha da venda, idempotente por item + insumo.
    procedure ConsumeLeaf(const AContext: TAccessContext; const AWarehouseId, AOrderId, AItemId,
      AProductId: string; const AQuantityMilli: Int64; const AAt: string);
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IStockRepository;
      const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
    destructor Destroy; override;
    function Balances(const ACaller: TCaller; const AEstablishmentId, AWarehouseId, ASearch: string;
      const ABelowMinimum: Boolean; const ALimit: Integer): TArray<TStockBalance>;
    function Indicators(const ACaller: TCaller; const AEstablishmentId, AWarehouseId: string): TStockIndicators;
    function Movements(const ACaller: TCaller; const AEstablishmentId, AProductId, AWarehouseId, AKind: string;
      const ALimit: Integer): TArray<TStockMovement>;
    function Receive(const ACaller: TCaller; const AEstablishmentId, AWarehouseId, ASupplierName, ADocument,
      AIdempotencyKey: string; const ALines: TArray<TStockLineInput>): TStockReceipt;
    function ImportNfe(const ACaller: TCaller; const AEstablishmentId, AWarehouseId, AXml,
      AIdempotencyKey: string): TStockReceipt;
    function Issue(const ACaller: TCaller; const AEstablishmentId, AWarehouseId, AProductId, AReason,
      AIdempotencyKey: string; const AQuantityMilli, AUnitCostCents: Int64): TStockMovement;
    function Transfer(const ACaller: TCaller; const AEstablishmentId, AFromWarehouseId, AToWarehouseId, AReason,
      AIdempotencyKey: string; const ALines: TArray<TStockLineInput>): TStockTransfer;
    function Reverse(const ACaller: TCaller; const AEstablishmentId, AMovementId, AReason,
      AIdempotencyKey: string): TStockMovement;
    function CreateCount(const ACaller: TCaller; const AEstablishmentId, AWarehouseId, ANotes,
      AIdempotencyKey: string; const ALines: TArray<TStockCountInput>): TStockCount;
    function ListCounts(const ACaller: TCaller; const AEstablishmentId: string;
      const ALimit: Integer): TArray<TStockCount>;
    function Produce(const ACaller: TCaller; const AEstablishmentId, AWarehouseId, AProductId, ANotes,
      AIdempotencyKey: string; const AQuantityMilli: Int64): TStockProduction;
    function ListProductions(const ACaller: TCaller; const AEstablishmentId: string;
      const ALimit: Integer): TArray<TStockProduction>;
    function RecipeExplosion(const ACaller: TCaller; const AEstablishmentId, ARecipeId: string;
      const AQuantityMilli: Int64): TArray<TStockExplosionLine>;
    // Seams no contexto já autorizado (pedido / testes): não abrem nem confirmam transação.
    function ImportNfeWithin(const AContext: TAccessContext; const AWarehouseId, AXml,
      AIdempotencyKey: string): TStockReceipt;
    procedure ConsumeOrderWithin(const AContext: TAccessContext; const AOrderId: string;
      const ALines: TArray<TOrderStockLine>);
  end;

  // Adaptador injetado no pedido: a baixa roda na MESMA unidade de trabalho do pagamento, e o
  // rollback do pagamento desfaz a baixa.
  TOrderStockConsumer = class(TInterfacedObject, IOrderStockConsumer)
  private
    FService: TStockService;
  public
    constructor Create(const AService: TStockService);
    destructor Destroy; override;
    procedure ConsumeOrder(const AContext: TAccessContext; const AOrderId: string;
      const ALines: TArray<TOrderStockLine>);
  end;

implementation

uses
  System.Hash, RhemAliceFood.Application.Core.Errors, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Stock.NfeRules;

// Chave determinística por comanda/item/insumo. Cabe em 80 caracteres (prefixo + SHA-256)
// e garante que um reenvio do pagamento não baixe o mesmo item duas vezes.
function SaleKey(const AOrderId, AItemId, AProductId: string): string;
begin
  Result := 'sale-' + THashSHA2.GetHashString(AOrderId + '|' + AItemId + '|' + AProductId);
end;

function StockPolicy(const AAudit: string; const ASortFields: TArray<string>): TRecordPolicy;
begin
  Result := Default(TRecordPolicy);
  Result.ReadPermission := 'stock.read';
  Result.WritePermission := 'stock.write';
  Result.Audit := AAudit;
  Result.BranchRead := True;
  Result.ByEstablishment := True;
  Result.SortFields := ASortFields;
end;

constructor TStockWarehouseService.Create(const AWork: IUnitOfWork;
  const ARepository: IScopedRepository<TStockWarehouse>; const ADirectory: IScopeDirectory;
  const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ARepository, StockPolicy('stock-warehouses', ['code', 'name', 'is_default']), ADirectory,
    AAuthorizer, ASessions);
end;

constructor TStockPolicyService.Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TStockPolicy>;
  const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ARepository, StockPolicy('stock-policies', ['product_id', 'mode', 'base_unit_id',
    'minimum_milli', 'allow_negative']), ADirectory, AAuthorizer, ASessions);
end;

constructor TStockConversionService.Create(const AWork: IUnitOfWork;
  const ARepository: IScopedRepository<TStockConversion>; const ADirectory: IScopeDirectory;
  const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ARepository, StockPolicy('stock-conversions', ['product_id', 'unit_id', 'factor_milli']),
    ADirectory, AAuthorizer, ASessions);
end;

constructor TStockRecipeService.Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TStockRecipe>;
  const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ARepository, StockPolicy('stock-recipes', ['product_id', 'name', 'yield_milli', 'notes']),
    ADirectory, AAuthorizer, ASessions);
end;

constructor TStockRecipeLineService.Create(const AWork: IUnitOfWork;
  const ARepository: IScopedRepository<TStockRecipeComponent>; const ADirectory: IScopeDirectory;
  const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ARepository, StockPolicy('stock-recipe-lines', ['recipe_id', 'component_product_id',
    'quantity_milli', 'loss_milli']), ADirectory, AAuthorizer, ASessions);
end;

{ TStockService }

constructor TStockService.Create(const AWork: IUnitOfWork; const ARepository: IStockRepository;
  const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ADirectory, AAuthorizer, ASessions);
  FRepository := ARepository;
end;

destructor TStockService.Destroy;
begin
  // Repositório solto antes do contexto de persistência (destrutor da base).
  FRepository := nil;
  inherited;
end;

procedure TStockService.RequireWarehouse(const AContext: TAccessContext; const AWarehouseId: string);
begin
  if not IsCanonicalId(LowerCase(AWarehouseId)) or
    not FRepository.WarehouseExists(AContext.Scope.EstablishmentId, LowerCase(AWarehouseId)) then
    raise EDomainValidation.Create('invalid_field:warehouse_id');
end;

function TStockService.Balances(const ACaller: TCaller; const AEstablishmentId, AWarehouseId, ASearch: string;
  const ABelowMinimum: Boolean; const ALimit: Integer): TArray<TStockBalance>;
var
  Found: TArray<TStockBalance>;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'stock.read', False,
    procedure(AContext: TAccessContext)
    begin
      if (AWarehouseId <> '') and not IsCanonicalId(LowerCase(AWarehouseId)) then
        raise EDomainValidation.Create('invalid_field:warehouse_id');
      if (ALimit < 1) or (ALimit > 1000) then
        raise EDomainValidation.Create('invalid_field:limit');
      Found := FRepository.ListBalances(AContext.Scope.EstablishmentId, LowerCase(AWarehouseId), Trim(ASearch),
        ABelowMinimum, ALimit);
    end);
  Result := Found;
end;

// Depósito opcional; quando informado, restringe os contadores derivados de saldo.
function TStockService.Indicators(const ACaller: TCaller; const AEstablishmentId,
  AWarehouseId: string): TStockIndicators;
var
  Found: TStockIndicators;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'stock.read', False,
    procedure(AContext: TAccessContext)
    begin
      if (AWarehouseId <> '') and not IsCanonicalId(LowerCase(AWarehouseId)) then
        raise EDomainValidation.Create('invalid_field:warehouse_id');
      Found := FRepository.Indicators(AContext.Scope.EstablishmentId, LowerCase(AWarehouseId));
    end);
  Result := Found;
end;

function TStockService.Movements(const ACaller: TCaller; const AEstablishmentId, AProductId, AWarehouseId,
  AKind: string; const ALimit: Integer): TArray<TStockMovement>;
var
  Found: TArray<TStockMovement>;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'stock.read', False,
    procedure(AContext: TAccessContext)
    begin
      if (AProductId <> '') and not IsCanonicalId(LowerCase(AProductId)) then
        raise EDomainValidation.Create('invalid_field:product_id');
      if (AWarehouseId <> '') and not IsCanonicalId(LowerCase(AWarehouseId)) then
        raise EDomainValidation.Create('invalid_field:warehouse_id');
      if (AKind <> '') and not CharInSet(AKind[1], ['a'..'z']) then
        raise EDomainValidation.Create('invalid_field:kind');
      if (ALimit < 1) or (ALimit > 1000) then
        raise EDomainValidation.Create('invalid_field:limit');
      Found := FRepository.ListMovements(AContext.Scope.EstablishmentId, LowerCase(AProductId),
        LowerCase(AWarehouseId), LowerCase(AKind), ALimit);
    end);
  Result := Found;
end;

function TStockService.Receive(const ACaller: TCaller; const AEstablishmentId, AWarehouseId, ASupplierName,
  ADocument, AIdempotencyKey: string; const ALines: TArray<TStockLineInput>): TStockReceipt;
var
  Found: TStockReceipt;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'stock.receive', False,
    procedure(AContext: TAccessContext)
    begin
      Found := ReceiveWithin(AContext, AWarehouseId, ASupplierName, ADocument, '', AIdempotencyKey, ALines);
    end);
  Result := Found;
end;

function TStockService.ImportNfe(const ACaller: TCaller; const AEstablishmentId, AWarehouseId, AXml,
  AIdempotencyKey: string): TStockReceipt;
var
  Found: TStockReceipt;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'stock.receive', False,
    procedure(AContext: TAccessContext)
    begin
      Found := ImportNfeWithin(AContext, AWarehouseId, AXml, AIdempotencyKey);
    end);
  Result := Found;
end;

function TStockService.Issue(const ACaller: TCaller; const AEstablishmentId, AWarehouseId, AProductId, AReason,
  AIdempotencyKey: string; const AQuantityMilli, AUnitCostCents: Int64): TStockMovement;
var
  Found: TStockMovement;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'stock.adjust', False,
    procedure(AContext: TAccessContext)
    begin
      if Trim(AReason) = '' then
        raise EDomainValidation.Create('required_field:reason');
      if Length(AReason) > 255 then
        raise EDomainValidation.Create('invalid_field:reason');
      if (AQuantityMilli <= 0) or (AQuantityMilli > MaxQuantityMilli) then
        raise EDomainValidation.Create('invalid_quantity');
      if AIdempotencyKey <> '' then
      begin
        Found := EnsureIdempotentMovement(AContext, AIdempotencyKey);
        if Found.Id <> '' then
          Exit;
      end;
      RequireWarehouse(AContext, AWarehouseId);
      Found := ApplyMovement(AContext, LowerCase(AWarehouseId), LowerCase(AProductId), 'issue', -AQuantityMilli,
        AUnitCostCents, Trim(AReason), 'manual', '', '', AIdempotencyKey, '', UtcNow);
    end);
  Result := Found;
end;

function TStockService.Transfer(const ACaller: TCaller; const AEstablishmentId, AFromWarehouseId, AToWarehouseId,
  AReason, AIdempotencyKey: string; const ALines: TArray<TStockLineInput>): TStockTransfer;
var
  Found: TStockTransfer;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'stock.transfer', False,
    procedure(AContext: TAccessContext)
    var
      ExistingId, At, CompanyId: string;
      I: Integer;
      Applied: TStockMovement;
    begin
      if AIdempotencyKey = '' then
        raise EDomainValidation.Create('required_field:idempotency_key');
      if LowerCase(AFromWarehouseId) = LowerCase(AToWarehouseId) then
        raise EDomainValidation.Create('invalid_field:to_warehouse_id');
      ExistingId := FRepository.TransferIdByKey(AContext.Scope.EstablishmentId, AIdempotencyKey);
      if ExistingId <> '' then
      begin
        if not FRepository.LoadTransfer(AContext.Scope.EstablishmentId, ExistingId, Found) then
          raise ERecordNotFound.Create('not_found');
        Exit;
      end;
      RequireWarehouse(AContext, AFromWarehouseId);
      RequireWarehouse(AContext, AToWarehouseId);
      if Length(ALines) = 0 then
        raise EDomainValidation.Create('required_field:lines');
      At := UtcNow;
      CompanyId := AContext.Scope.CompanyId;
      Found := Default(TStockTransfer);
      Found.Id := NewId;
      Found.FromWarehouseId := LowerCase(AFromWarehouseId);
      Found.ToWarehouseId := LowerCase(AToWarehouseId);
      Found.Reason := Trim(AReason);
      Found.OccurredAt := At;
      FRepository.InsertTransfer(Found, CompanyId, AContext.Scope.EstablishmentId, AIdempotencyKey,
        AContext.Identity.UserId);
      SetLength(Found.Lines, Length(ALines));
      for I := 0 to High(ALines) do
      begin
        if (ALines[I].QuantityMilli <= 0) or (ALines[I].QuantityMilli > MaxQuantityMilli) then
          raise EDomainValidation.Create('invalid_quantity');
        // Saída primeiro (valida disponibilidade); entrada com o mesmo custo de origem.
        Applied := ApplyMovement(AContext, Found.FromWarehouseId, LowerCase(ALines[I].ProductId), 'transfer_out',
          -ALines[I].QuantityMilli, 0, Trim(AReason), 'transfer', Found.Id, ALines[I].ProductId, '', '', At);
        Found.Lines[I].ProductId := LowerCase(ALines[I].ProductId);
        Found.Lines[I].QuantityMilli := ALines[I].QuantityMilli;
        Found.Lines[I].MovementOutId := Applied.Id;
        Found.Lines[I].MovementInId := ApplyMovement(AContext, Found.ToWarehouseId, Found.Lines[I].ProductId,
          'transfer_in', ALines[I].QuantityMilli, Applied.UnitCostCents, Trim(AReason), 'transfer', Found.Id,
          ALines[I].ProductId, '', '', At).Id;
        FRepository.InsertTransferLine(CompanyId, AContext.Scope.EstablishmentId, Found.Id, Found.Lines[I]);
      end;
    end);
  Result := Found;
end;

function TStockService.Reverse(const ACaller: TCaller; const AEstablishmentId, AMovementId, AReason,
  AIdempotencyKey: string): TStockMovement;
var
  Found: TStockMovement;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'stock.reverse', False,
    procedure(AContext: TAccessContext)
    var
      Original: TStockMovement;
    begin
      if Trim(AReason) = '' then
        raise EDomainValidation.Create('required_field:reason');
      if AIdempotencyKey <> '' then
      begin
        Found := EnsureIdempotentMovement(AContext, AIdempotencyKey);
        if Found.Id <> '' then
          Exit;
      end;
      if not IsCanonicalId(LowerCase(AMovementId)) or
        not FRepository.FindMovement(AContext.Scope.EstablishmentId, LowerCase(AMovementId), Original) then
        raise ERecordNotFound.Create('not_found');
      if Original.Kind = 'reversal' then
        raise EDomainValidation.Create('cannot_reverse_reversal');
      if FRepository.ReversalExists(AContext.Scope.EstablishmentId, Original.Id) then
        raise ERecordConflict.Create('movement_already_reversed');
      Found := ApplyMovement(AContext, Original.WarehouseId, Original.ProductId, 'reversal', -Original.QuantityMilli,
        Original.UnitCostCents, Trim(AReason), 'reversal', Original.Id, '', AIdempotencyKey, Original.Id, UtcNow);
    end);
  Result := Found;
end;

// Inventário/contagem (ST05): diferença ajustada no mesmo comando; entrada pelo custo médio.
function TStockService.CreateCount(const ACaller: TCaller; const AEstablishmentId, AWarehouseId, ANotes,
  AIdempotencyKey: string; const ALines: TArray<TStockCountInput>): TStockCount;
var
  Found: TStockCount;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'stock.adjust', False,
    procedure(AContext: TAccessContext)
    var
      ExistingId, At, Notes, WarehouseId, ProductId, Code, Description, BalanceId, Reason: string;
      I, J: Integer;
      Balance, Reserved, Cost, Difference: Int64;
      Version: Integer;
      Applied: TStockMovement;
    begin
      if AIdempotencyKey = '' then
        raise EDomainValidation.Create('required_field:idempotency_key');
      if Length(AIdempotencyKey) > 80 then
        raise EDomainValidation.Create('invalid_field:idempotency_key');
      WarehouseId := LowerCase(AWarehouseId);
      RequireWarehouse(AContext, WarehouseId);
      Notes := Trim(ANotes);
      if Length(Notes) > 255 then
        raise EDomainValidation.Create('invalid_field:notes');
      if Length(ALines) = 0 then
        raise EDomainValidation.Create('required_field:lines');
      if Length(ALines) > 200 then
        raise EDomainValidation.Create('invalid_field:lines');
      ExistingId := FRepository.CountIdByKey(AContext.Scope.EstablishmentId, AIdempotencyKey);
      if ExistingId <> '' then
      begin
        if not FRepository.LoadCount(AContext.Scope.EstablishmentId, ExistingId, Found) then
          raise ERecordNotFound.Create('not_found');
        Exit;
      end;
      // Valida tudo antes de gravar: produto existente, quantidade plausível, sem repetição.
      for I := 0 to High(ALines) do
      begin
        ProductId := LowerCase(ALines[I].ProductId);
        if not IsCanonicalId(ProductId) or
          not FRepository.ResolveProduct(AContext.Scope.CompanyId, ProductId, Code, Description) then
          raise EDomainValidation.Create('invalid_field:product_id');
        if (ALines[I].CountedMilli < 0) or (ALines[I].CountedMilli > MaxQuantityMilli) then
          raise EDomainValidation.Create('invalid_quantity');
        for J := 0 to I - 1 do
          if LowerCase(ALines[J].ProductId) = ProductId then
            raise EDomainValidation.Create('invalid_field:lines');
      end;
      At := UtcNow;
      Found := Default(TStockCount);
      Found.Id := NewId;
      Found.WarehouseId := WarehouseId;
      Found.Notes := Notes;
      Found.ConfirmedAt := At;
      FRepository.InsertCount(Found, AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, WarehouseId,
        AIdempotencyKey, AContext.Identity.UserId);
      SetLength(Found.Lines, Length(ALines));
      for I := 0 to High(ALines) do
      begin
        ProductId := LowerCase(ALines[I].ProductId);
        FRepository.ResolveProduct(AContext.Scope.CompanyId, ProductId, Code, Description);
        FRepository.LockBalance(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, WarehouseId, ProductId,
          BalanceId, Balance, Reserved, Cost, Version);
        Difference := TStockRules.CountDifferenceMilli(ALines[I].CountedMilli, Balance);
        Found.Lines[I] := Default(TStockCountLine);
        Found.Lines[I].ProductId := ProductId;
        Found.Lines[I].ProductCode := Code;
        Found.Lines[I].ProductDescription := Description;
        Found.Lines[I].BalanceMilli := Balance;
        Found.Lines[I].CountedMilli := ALines[I].CountedMilli;
        Found.Lines[I].DifferenceMilli := Difference;
        if Difference <> 0 then
        begin
          Reason := 'Inventário';
          if Notes <> '' then
            Reason := 'Inventário: ' + Notes;
          Applied := ApplyMovement(AContext, WarehouseId, ProductId, 'count_adjust', Difference, Cost,
            Copy(Reason, 1, 255), 'count', Found.Id, ProductId, '', '', At);
          Found.Lines[I].MovementId := Applied.Id;
        end;
        FRepository.InsertCountLine(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, Found.Id,
          Found.Lines[I]);
      end;
    end);
  Result := Found;
end;

function TStockService.ListCounts(const ACaller: TCaller; const AEstablishmentId: string;
  const ALimit: Integer): TArray<TStockCount>;
var
  Found: TArray<TStockCount>;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'stock.read', False,
    procedure(AContext: TAccessContext)
    begin
      if (ALimit < 1) or (ALimit > 200) then
        raise EDomainValidation.Create('invalid_field:limit');
      Found := FRepository.ListCounts(AContext.Scope.EstablishmentId, ALimit);
    end);
  Result := Found;
end;

// Produção pela ficha (ST07): consome os insumos folha e dá entrada no produto pelo custo apurado.
function TStockService.Produce(const ACaller: TCaller; const AEstablishmentId, AWarehouseId, AProductId, ANotes,
  AIdempotencyKey: string; const AQuantityMilli: Int64): TStockProduction;
var
  Found: TStockProduction;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'stock.write', False,
    procedure(AContext: TAccessContext)
    var
      ExistingId, At, Notes, WarehouseId, ProductId, Code, Description: string;
      Leaves: TArray<TStockExplosionLine>;
      Leaf: TStockExplosionLine;
      RecipeLines: TArray<TStockRecipeLine>;
      YieldMilli, CostMilliCents, TotalCostCents: Int64;
      Applied: TStockMovement;
      I: Integer;
    begin
      if AIdempotencyKey = '' then
        raise EDomainValidation.Create('required_field:idempotency_key');
      if Length(AIdempotencyKey) > 80 then
        raise EDomainValidation.Create('invalid_field:idempotency_key');
      WarehouseId := LowerCase(AWarehouseId);
      RequireWarehouse(AContext, WarehouseId);
      Notes := Trim(ANotes);
      if Length(Notes) > 255 then
        raise EDomainValidation.Create('invalid_field:notes');
      if (AQuantityMilli <= 0) or (AQuantityMilli > MaxQuantityMilli) then
        raise EDomainValidation.Create('invalid_quantity');
      ProductId := LowerCase(AProductId);
      if not IsCanonicalId(ProductId) or
        not FRepository.ResolveProduct(AContext.Scope.CompanyId, ProductId, Code, Description) then
        raise EDomainValidation.Create('invalid_field:product_id');
      ExistingId := FRepository.ProductionIdByKey(AContext.Scope.EstablishmentId, AIdempotencyKey);
      if ExistingId <> '' then
      begin
        if not FRepository.LoadProduction(AContext.Scope.EstablishmentId, ExistingId, Found) then
          raise ERecordNotFound.Create('not_found');
        Exit;
      end;
      if not FRepository.LoadRecipeByProduct(AContext.Scope.EstablishmentId, ProductId, RecipeLines, YieldMilli) or
        (Length(RecipeLines) = 0) then
        raise EDomainValidation.Create('missing_recipe');
      // Explode antes de qualquer escrita: ciclo ou quantidade inválida falham sem efeito.
      Leaves := Explode(AContext, ProductId, AQuantityMilli);
      if Length(Leaves) = 0 then
        raise EDomainValidation.Create('missing_recipe');
      At := UtcNow;
      Found := Default(TStockProduction);
      Found.Id := NewId;
      Found.WarehouseId := WarehouseId;
      Found.ProductId := ProductId;
      Found.ProductCode := Code;
      Found.ProductDescription := Description;
      Found.Notes := Notes;
      Found.ProducedAt := At;
      Found.QuantityMilli := AQuantityMilli;
      SetLength(Found.Lines, Length(Leaves));
      CostMilliCents := 0;
      for I := 0 to High(Leaves) do
      begin
        Leaf := Leaves[I];
        Applied := ApplyMovement(AContext, WarehouseId, LowerCase(Leaf.ProductId), 'production_out',
          -Leaf.QuantityMilli, 0, 'Produção', 'production', Found.Id, LowerCase(Leaf.ProductId), '', '', At);
        Found.Lines[I] := Default(TStockProductionLine);
        Found.Lines[I].ComponentProductId := LowerCase(Leaf.ProductId);
        Found.Lines[I].ComponentCode := Applied.ProductCode;
        Found.Lines[I].ComponentDescription := Applied.ProductDescription;
        Found.Lines[I].QuantityMilli := Leaf.QuantityMilli;
        Found.Lines[I].UnitCostCents := Applied.UnitCostCents;
        Found.Lines[I].MovementOutId := Applied.Id;
        Inc(CostMilliCents, Leaf.QuantityMilli * Applied.UnitCostCents);
      end;
      // Custo do lote = insumos consumidos (milésimos de centavo -> centavos), rateado pela
      // quantidade produzida. Tudo inteiro.
      TotalCostCents := TStockRules.ProductionTotalCostCents(CostMilliCents);
      Found.UnitCostCents := TStockRules.ProductionUnitCostCents(TotalCostCents, AQuantityMilli);
      ApplyMovement(AContext, WarehouseId, ProductId, 'production_in', AQuantityMilli, Found.UnitCostCents,
        'Produção', 'production', Found.Id, ProductId, '', '', At);
      FRepository.InsertProduction(Found, AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, WarehouseId,
        AIdempotencyKey, AContext.Identity.UserId);
      for I := 0 to High(Found.Lines) do
        FRepository.InsertProductionLine(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, Found.Id,
          Found.Lines[I]);
    end);
  Result := Found;
end;

function TStockService.ListProductions(const ACaller: TCaller; const AEstablishmentId: string;
  const ALimit: Integer): TArray<TStockProduction>;
var
  Found: TArray<TStockProduction>;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'stock.read', False,
    procedure(AContext: TAccessContext)
    begin
      if (ALimit < 1) or (ALimit > 200) then
        raise EDomainValidation.Create('invalid_field:limit');
      Found := FRepository.ListProductions(AContext.Scope.EstablishmentId, ALimit);
    end);
  Result := Found;
end;

function TStockService.RecipeExplosion(const ACaller: TCaller; const AEstablishmentId, ARecipeId: string;
  const AQuantityMilli: Int64): TArray<TStockExplosionLine>;
var
  Found: TArray<TStockExplosionLine>;
begin
  RunEstablishment(ACaller, AEstablishmentId, 'stock.read', False,
    procedure(AContext: TAccessContext)
    var
      ProductId: string;
      RecipeLines: TArray<TStockRecipeLine>;
      YieldMilli, Quantity: Int64;
    begin
      if not FRepository.LoadRecipeById(AContext.Scope.EstablishmentId, LowerCase(ARecipeId), ProductId,
        RecipeLines, YieldMilli) then
        raise ERecordNotFound.Create('not_found');
      if Length(RecipeLines) = 0 then
        raise EDomainValidation.Create('missing_recipe');
      // Sem quantidade informada, explode um rendimento da ficha.
      Quantity := AQuantityMilli;
      if Quantity = 0 then
        Quantity := YieldMilli;
      if (Quantity <= 0) or (Quantity > MaxQuantityMilli) then
        raise EDomainValidation.Create('invalid_quantity');
      Found := Explode(AContext, ProductId, Quantity);
    end);
  Result := Found;
end;

{ TOrderStockConsumer }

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
  if FService <> nil then
    FService.ConsumeOrderWithin(AContext, AOrderId, ALines);
end;

{ TStockService: núcleo do razão }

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
  At := UtcNow;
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
  At := UtcNow;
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

end.
