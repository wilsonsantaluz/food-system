unit RhemAliceFood.Application.Stock.UseCase;

// Estado e passos comuns dos casos de uso (Stock).

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, System.DateUtils, System.Hash,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Stock.Rules, RhemAliceFood.Domain.Stock.NfeRules,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Application.Stock.Ports;

const
  MaxQuantityMilli = Int64(9000000000000000);

function UtcNowText: string;
function NewId: string;

type
  TStockUseCase = class
  protected
    FWork: IUnitOfWork;
    FRepository: IStockRepository;
    FRecords: IScopeDirectory;
    FAuthorizer: IAuthorizer;
    FSecurity: ISessionAuthenticator;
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
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IStockRepository;
      const ARecords: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASecurity: ISessionAuthenticator); virtual;
    destructor Destroy; override;
    // Seam de composição/teste: contexto já autorizado por 'stock.receive' (sem autenticar).
    function ImportNfeWithin(const AContext: TAccessContext; const AWarehouseId, AXml,
      AIdempotencyKey: string): TStockReceipt;
    procedure ConsumeOrderWithin(const AContext: TAccessContext; const AOrderId: string;
      const ALines: TArray<TOrderStockLine>);
  end;

  TStockUseCaseClass = class of TStockUseCase;

implementation

uses
  RhemAliceFood.Application.Core.Errors;

// Chave determinística por comanda/item/insumo. Cabe em 80 caracteres (prefixo + SHA-256)
// e garante que um reenvio do pagamento não baixe o mesmo item duas vezes.
function SaleKey(const AOrderId, AItemId, AProductId: string): string;
begin
  Result := 'sale-' + THashSHA2.GetHashString(AOrderId + '|' + AItemId + '|' + AProductId);
end;

function UtcNowText: string;
begin
  Result := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"',
    TTimeZone.Local.ToUniversalTime(Now));
end;

function NewId: string;
begin
  Result := LowerCase(TGUID.NewGuid.ToString.Substring(1, 36));
end;

constructor TStockUseCase.Create(const AWork: IUnitOfWork; const ARepository: IStockRepository;
  const ARecords: IScopeDirectory; const AAuthorizer: IAuthorizer; const ASecurity: ISessionAuthenticator);
begin
  inherited Create;
  FWork := AWork;
  FRepository := ARepository;
  FRecords := ARecords;
  FAuthorizer := AAuthorizer;
  FSecurity := ASecurity;
end;

destructor TStockUseCase.Destroy;
begin
  inherited;
end;

procedure TStockUseCase.Fail(const E: Exception);
begin
  if FWork.IsActive then FWork.Rollback;
end;

function TStockUseCase.Start(const AToken, AEstablishmentId, APermission, ARequestId,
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

procedure TStockUseCase.RequireWarehouse(const AContext: TAccessContext; const AWarehouseId: string);
begin
  if not IsCanonicalId(LowerCase(AWarehouseId)) or
    not FRepository.WarehouseExists(AContext.Scope.EstablishmentId, LowerCase(AWarehouseId)) then
    raise EDomainValidation.Create('invalid_field:warehouse_id');
end;

// Aplica um movimento e atualiza o saldo na mesma transação. Positivo = entrada; negativo = saída.
function TStockUseCase.ApplyMovement(const AContext: TAccessContext; const AWarehouseId, AProductId,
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

function TStockUseCase.EnsureIdempotentMovement(const AContext: TAccessContext;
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

function TStockUseCase.ReceiveWithin(const AContext: TAccessContext; const AWarehouseId,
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

function TStockUseCase.ImportNfeWithin(const AContext: TAccessContext; const AWarehouseId,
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

function TStockUseCase.OrderLineBaseMilli(const AContext: TAccessContext; const AProductId,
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

function TStockUseCase.Explode(const AContext: TAccessContext; const AProductId: string;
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

procedure TStockUseCase.ConsumeLeaf(const AContext: TAccessContext; const AWarehouseId, AOrderId,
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

procedure TStockUseCase.ConsumeOrderWithin(const AContext: TAccessContext; const AOrderId: string;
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

end.
