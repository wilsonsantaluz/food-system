unit RhemAliceFood.Api.Stock.Controller;

// Estoque (Frente B). Rotas de leitura e de comandos explícitos; a movimentação nunca é CRUD
// genérico porque o razão é imutável. Escopo empresa/filial vem da rota autenticada e é autorizado
// no serviço. Cadastros simples (depósitos, políticas, conversões, fichas) usam o CRUD declarativo.
//   GET  /v1/establishments/{e}/stock/balances
//   GET  /v1/establishments/{e}/stock/indicators
//   GET  /v1/establishments/{e}/stock/movements
//   POST /v1/establishments/{e}/stock/receipts
//   POST /v1/establishments/{e}/stock/receipts/nfe
//   POST /v1/establishments/{e}/stock/issues
//   POST /v1/establishments/{e}/stock/transfers
//   POST /v1/establishments/{e}/stock/movements/{id}/reverse
//   POST /v1/establishments/{e}/stock/counts
//   GET  /v1/establishments/{e}/stock/counts
//   POST /v1/establishments/{e}/stock/production
//   GET  /v1/establishments/{e}/stock/productions
//   GET  /v1/establishments/{e}/stock/recipes/{recipe_id}/explosion

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller, RhemAliceFood.Domain.Stock.Rules;

type
  TStockController = class(TApiController)
  private
    procedure Balances(Req: THorseRequest; Res: THorseResponse);
    procedure Indicators(Req: THorseRequest; Res: THorseResponse);
    procedure Movements(Req: THorseRequest; Res: THorseResponse);
    procedure Receive(Req: THorseRequest; Res: THorseResponse);
    procedure ReceiveNfe(Req: THorseRequest; Res: THorseResponse);
    procedure Issue(Req: THorseRequest; Res: THorseResponse);
    procedure Transfer(Req: THorseRequest; Res: THorseResponse);
    procedure Reverse(Req: THorseRequest; Res: THorseResponse);
    procedure CreateCount(Req: THorseRequest; Res: THorseResponse);
    procedure ListCounts(Req: THorseRequest; Res: THorseResponse);
    procedure Produce(Req: THorseRequest; Res: THorseResponse);
    procedure ListProductions(Req: THorseRequest; Res: THorseResponse);
    procedure RecipeExplosion(Req: THorseRequest; Res: THorseResponse);
  public
    procedure RegisterRoutes; override;
  end;

implementation

uses
  RhemAliceFood.Application.Stock.GetStockBalances,
  RhemAliceFood.Application.Stock.GetStockIndicators,
  RhemAliceFood.Application.Stock.ListStockMovements,
  RhemAliceFood.Application.Stock.ReceiveStock,
  RhemAliceFood.Application.Stock.ImportStockNfe,
  RhemAliceFood.Application.Stock.IssueStock,
  RhemAliceFood.Application.Stock.TransferStock,
  RhemAliceFood.Application.Stock.ReverseStockMovement,
  RhemAliceFood.Application.Stock.CreateStockCount,
  RhemAliceFood.Application.Stock.ListStockCounts,
  RhemAliceFood.Application.Stock.ListStockProductions,
  RhemAliceFood.Application.Stock.ProduceStock,
  RhemAliceFood.Application.Stock.GetRecipeExplosion,
  System.SysUtils, System.JSON, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Api.Core.Http,
  RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Application.Stock.Ports;

const
  Base = '/v1/establishments/:establishment_id/stock';

function Nullable(const AText: string): TJSONValue;
begin
  if AText = '' then Result := TJSONNull.Create else Result := TJSONString.Create(AText);
end;

function OptionalText(const ABody: TJSONObject; const AName: string): string;
var
  Value: TJSONValue;
begin
  Value := ABody.GetValue(AName);
  if (Value = nil) or (Value is TJSONNull) then Exit('');
  if not (Value is TJSONString) then raise EResourceValidation.Create('invalid_field:' + AName);
  Result := Trim(Value.Value);
end;

function RequiredText(const ABody: TJSONObject; const AName: string): string;
begin
  Result := OptionalText(ABody, AName);
  if Result = '' then raise EResourceValidation.Create('required_field:' + AName);
end;

function OptionalInt64(const ABody: TJSONObject; const AName: string; const ADefault: Int64): Int64;
var
  Value: TJSONValue;
begin
  Value := ABody.GetValue(AName);
  if (Value = nil) or (Value is TJSONNull) then Exit(ADefault);
  if not (Value is TJSONNumber) or not TryStrToInt64(Value.ToString, Result) then
    raise EResourceValidation.Create('invalid_field:' + AName);
end;

function OptionalBool(const ABody: TJSONObject; const AName: string; const ADefault: Boolean): Boolean;
var
  Value: TJSONValue;
begin
  Value := ABody.GetValue(AName);
  if (Value = nil) or (Value is TJSONNull) then Exit(ADefault);
  if not (Value is TJSONBool) then raise EResourceValidation.Create('invalid_field:' + AName);
  Result := TJSONBool(Value).AsBoolean;
end;

function ParseLines(const ABody: TJSONObject): TArray<TStockLineInput>;
var
  Value: TJSONValue;
  ArrayValue: TJSONArray;
  Item: TJSONValue;
  Line: TStockLineInput;
  I: Integer;
begin
  Value := ABody.GetValue('lines');
  if (Value = nil) or not (Value is TJSONArray) then
    raise EResourceValidation.Create('required_field:lines');
  ArrayValue := TJSONArray(Value);
  if ArrayValue.Count = 0 then raise EResourceValidation.Create('required_field:lines');
  if ArrayValue.Count > 200 then raise EResourceValidation.Create('invalid_field:lines');
  Result := nil;
  for I := 0 to ArrayValue.Count - 1 do
  begin
    Item := ArrayValue.Items[I];
    if not (Item is TJSONObject) then raise EResourceValidation.Create('invalid_field:lines');
    Line := Default(TStockLineInput);
    Line.ProductId := RequiredText(TJSONObject(Item), 'product_id');
    Line.UnitId := RequiredText(TJSONObject(Item), 'unit_id');
    Line.QuantityMilli := OptionalInt64(TJSONObject(Item), 'quantity_milli', 0);
    Line.UnitCostCents := OptionalInt64(TJSONObject(Item), 'unit_cost_cents', 0);
    if Line.QuantityMilli <= 0 then raise EResourceValidation.Create('invalid_quantity');
    if Line.UnitCostCents < 0 then raise EResourceValidation.Create('invalid_field:unit_cost_cents');
    Result := Result + [Line];
  end;
end;

function BalanceJson(const ABalance: TStockBalance): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('product_id', ABalance.ProductId);
  Result.AddPair('product_code', ABalance.ProductCode);
  Result.AddPair('product_description', ABalance.ProductDescription);
  Result.AddPair('warehouse_id', ABalance.WarehouseId);
  Result.AddPair('warehouse_name', ABalance.WarehouseName);
  Result.AddPair('quantity_milli', TJSONNumber.Create(ABalance.QuantityMilli));
  Result.AddPair('reserved_milli', TJSONNumber.Create(ABalance.ReservedMilli));
  Result.AddPair('available_milli',
    TJSONNumber.Create(ABalance.QuantityMilli - ABalance.ReservedMilli));
  Result.AddPair('cost_cents', TJSONNumber.Create(ABalance.CostCents));
  Result.AddPair('has_policy', TJSONBool.Create(ABalance.HasPolicy));
  Result.AddPair('minimum_milli', TJSONNumber.Create(ABalance.MinimumMilli));
  Result.AddPair('below_minimum', TJSONBool.Create(ABalance.HasPolicy and
    (ABalance.QuantityMilli < ABalance.MinimumMilli)));
  Result.AddPair('version', TJSONNumber.Create(ABalance.Version));
  Result.AddPair('updated_at', ABalance.UpdatedAt);
end;

function MovementJson(const AMovement: TStockMovement): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AMovement.Id);
  Result.AddPair('warehouse_id', AMovement.WarehouseId);
  Result.AddPair('warehouse_name', Nullable(AMovement.WarehouseName));
  Result.AddPair('product_id', AMovement.ProductId);
  Result.AddPair('product_code', Nullable(AMovement.ProductCode));
  Result.AddPair('product_description', Nullable(AMovement.ProductDescription));
  Result.AddPair('kind', AMovement.Kind);
  Result.AddPair('quantity_milli', TJSONNumber.Create(AMovement.QuantityMilli));
  Result.AddPair('unit_cost_cents', TJSONNumber.Create(AMovement.UnitCostCents));
  Result.AddPair('balance_after_milli', TJSONNumber.Create(AMovement.BalanceAfterMilli));
  Result.AddPair('reason', Nullable(AMovement.Reason));
  Result.AddPair('origin_type', Nullable(AMovement.OriginType));
  Result.AddPair('origin_id', Nullable(AMovement.OriginId));
  Result.AddPair('actor_id', Nullable(AMovement.ActorId));
  Result.AddPair('actor_name', Nullable(AMovement.ActorName));
  Result.AddPair('reverses_movement_id', Nullable(AMovement.ReversesMovementId));
  Result.AddPair('occurred_at', AMovement.OccurredAt);
end;

function ReceiptLineJson(const ALine: TStockReceiptLine): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('product_id', ALine.ProductId);
  Result.AddPair('unit_id', ALine.UnitId);
  Result.AddPair('quantity_milli', TJSONNumber.Create(ALine.QuantityMilli));
  Result.AddPair('factor_milli', TJSONNumber.Create(ALine.FactorMilli));
  Result.AddPair('base_quantity_milli', TJSONNumber.Create(ALine.BaseQuantityMilli));
  Result.AddPair('unit_cost_cents', TJSONNumber.Create(ALine.UnitCostCents));
  Result.AddPair('base_cost_cents', TJSONNumber.Create(ALine.BaseCostCents));
  Result.AddPair('movement_id', Nullable(ALine.MovementId));
end;

function ReceiptJson(const AReceipt: TStockReceipt): TJSONObject;
var
  Lines: TJSONArray;
  Line: TStockReceiptLine;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AReceipt.Id);
  Result.AddPair('warehouse_id', AReceipt.WarehouseId);
  Result.AddPair('supplier_name', Nullable(AReceipt.SupplierName));
  Result.AddPair('document', Nullable(AReceipt.Document));
  Result.AddPair('nfe_key', Nullable(AReceipt.NfeKey));
  Result.AddPair('total_cents', TJSONNumber.Create(AReceipt.TotalCents));
  Result.AddPair('confirmed_at', Nullable(AReceipt.ConfirmedAt));
  Lines := TJSONArray.Create;
  Result.AddPair('lines', Lines);
  for Line in AReceipt.Lines do Lines.AddElement(ReceiptLineJson(Line));
end;

function TransferJson(const ATransfer: TStockTransfer): TJSONObject;
var
  Lines: TJSONArray;
  Line: TStockTransferLine;
  Row: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', ATransfer.Id);
  Result.AddPair('from_warehouse_id', ATransfer.FromWarehouseId);
  Result.AddPair('to_warehouse_id', ATransfer.ToWarehouseId);
  Result.AddPair('reason', Nullable(ATransfer.Reason));
  Result.AddPair('occurred_at', ATransfer.OccurredAt);
  Lines := TJSONArray.Create;
  Result.AddPair('lines', Lines);
  for Line in ATransfer.Lines do
  begin
    Row := TJSONObject.Create;
    Row.AddPair('product_id', Line.ProductId);
    Row.AddPair('quantity_milli', TJSONNumber.Create(Line.QuantityMilli));
    Row.AddPair('movement_out_id', Nullable(Line.MovementOutId));
    Row.AddPair('movement_in_id', Nullable(Line.MovementInId));
    Lines.AddElement(Row);
  end;
end;

function ParseCountLines(const ABody: TJSONObject): TArray<TStockCountInput>;
var
  Value: TJSONValue;
  ArrayValue: TJSONArray;
  Item: TJSONValue;
  Line: TStockCountInput;
  I: Integer;
begin
  Value := ABody.GetValue('lines');
  if (Value = nil) or not (Value is TJSONArray) then
    raise EResourceValidation.Create('required_field:lines');
  ArrayValue := TJSONArray(Value);
  if ArrayValue.Count = 0 then raise EResourceValidation.Create('required_field:lines');
  if ArrayValue.Count > 200 then raise EResourceValidation.Create('invalid_field:lines');
  Result := nil;
  for I := 0 to ArrayValue.Count - 1 do
  begin
    Item := ArrayValue.Items[I];
    if not (Item is TJSONObject) then raise EResourceValidation.Create('invalid_field:lines');
    Line := Default(TStockCountInput);
    Line.ProductId := RequiredText(TJSONObject(Item), 'product_id');
    Line.CountedMilli := OptionalInt64(TJSONObject(Item), 'counted_milli', 0);
    if Line.CountedMilli < 0 then raise EResourceValidation.Create('invalid_quantity');
    Result := Result + [Line];
  end;
end;

function CountJson(const ACount: TStockCount): TJSONObject;
var
  Lines: TJSONArray;
  Line: TStockCountLine;
  Row: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', ACount.Id);
  Result.AddPair('warehouse_id', ACount.WarehouseId);
  Result.AddPair('notes', Nullable(ACount.Notes));
  Result.AddPair('confirmed_at', ACount.ConfirmedAt);
  Lines := TJSONArray.Create;
  Result.AddPair('lines', Lines);
  for Line in ACount.Lines do
  begin
    Row := TJSONObject.Create;
    Row.AddPair('product_id', Line.ProductId);
    Row.AddPair('product_code', Nullable(Line.ProductCode));
    Row.AddPair('product_description', Nullable(Line.ProductDescription));
    Row.AddPair('balance_milli', TJSONNumber.Create(Line.BalanceMilli));
    Row.AddPair('counted_milli', TJSONNumber.Create(Line.CountedMilli));
    Row.AddPair('difference_milli', TJSONNumber.Create(Line.DifferenceMilli));
    Row.AddPair('movement_id', Nullable(Line.MovementId));
    Lines.AddElement(Row);
  end;
end;

function ProductionJson(const AProduction: TStockProduction): TJSONObject;
var
  Lines: TJSONArray;
  Line: TStockProductionLine;
  Row: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AProduction.Id);
  Result.AddPair('warehouse_id', AProduction.WarehouseId);
  Result.AddPair('product_id', AProduction.ProductId);
  Result.AddPair('product_code', Nullable(AProduction.ProductCode));
  Result.AddPair('product_description', Nullable(AProduction.ProductDescription));
  Result.AddPair('quantity_milli', TJSONNumber.Create(AProduction.QuantityMilli));
  Result.AddPair('unit_cost_cents', TJSONNumber.Create(AProduction.UnitCostCents));
  Result.AddPair('notes', Nullable(AProduction.Notes));
  Result.AddPair('produced_at', AProduction.ProducedAt);
  Lines := TJSONArray.Create;
  Result.AddPair('lines', Lines);
  for Line in AProduction.Lines do
  begin
    Row := TJSONObject.Create;
    Row.AddPair('component_product_id', Line.ComponentProductId);
    Row.AddPair('component_code', Nullable(Line.ComponentCode));
    Row.AddPair('component_description', Nullable(Line.ComponentDescription));
    Row.AddPair('quantity_milli', TJSONNumber.Create(Line.QuantityMilli));
    Row.AddPair('unit_cost_cents', TJSONNumber.Create(Line.UnitCostCents));
    Row.AddPair('movement_out_id', Nullable(Line.MovementOutId));
    Lines.AddElement(Row);
  end;
end;

procedure TStockController.RegisterRoutes;
begin
  THorse.Get(Base + '/balances', Balances);
  THorse.Get(Base + '/indicators', Indicators);
  THorse.Get(Base + '/movements', Movements);
  THorse.Post(Base + '/receipts', Receive);
  THorse.Post(Base + '/receipts/nfe', ReceiveNfe);
  THorse.Post(Base + '/issues', Issue);
  THorse.Post(Base + '/transfers', Transfer);
  THorse.Post(Base + '/movements/:movement_id/reverse', Reverse);
  THorse.Post(Base + '/counts', CreateCount);
  THorse.Get(Base + '/counts', ListCounts);
  THorse.Post(Base + '/production', Produce);
  THorse.Get(Base + '/productions', ListProductions);
  THorse.Get(Base + '/recipes/:recipe_id/explosion', RecipeExplosion);
end;

procedure TStockController.Balances(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Items: TArray<TStockBalance>;
  Item: TStockBalance;
  Data: TJSONArray;
  LimitText, BelowText: string;
  Limit: Integer;
begin
  Context := TApiRequestContext.Current(Req);
  LimitText := QueryValue(Req, 'limit');
  if LimitText = '' then Limit := 200
  else if not TryStrToInt(LimitText, Limit) then
    raise EResourceValidation.Create('invalid_field:limit');
  BelowText := QueryValue(Req, 'below_minimum');
  Items := TApiScope.Resolve<TGetStockBalances>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'],
    QueryValue(Req, 'warehouse_id'), QueryValue(Req, 'search'),
    (BelowText = '1') or (BelowText = 'true'), Limit, Context.RequestId, Context.RemoteIp);
  Data := TJSONArray.Create;
  for Item in Items do Data.AddElement(BalanceJson(Item));
  WriteJson(Res, 200, TJSONObject.Create.AddPair('data', Data));
end;

// Painel de indicadores (ST09): resposta plana, sem paginação. `warehouse_id` é opcional e
// restringe os contadores derivados de saldo.
procedure TStockController.Indicators(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Item: TStockIndicators;
  Body: TJSONObject;
begin
  Context := TApiRequestContext.Current(Req);
  Item := TApiScope.Resolve<TGetStockIndicators>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'],
    QueryValue(Req, 'warehouse_id'), Context.RequestId, Context.RemoteIp);
  Body := TJSONObject.Create;
  Body.AddPair('products_tracked', TJSONNumber.Create(Item.ProductsTracked));
  Body.AddPair('below_minimum', TJSONNumber.Create(Item.BelowMinimum));
  Body.AddPair('out_of_stock', TJSONNumber.Create(Item.OutOfStock));
  Body.AddPair('total_value_cents', TJSONNumber.Create(Item.TotalValueCents));
  Body.AddPair('reconciliation_mismatches', TJSONNumber.Create(Item.ReconciliationMismatches));
  WriteJson(Res, 200, Body);
end;

procedure TStockController.Movements(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Items: TArray<TStockMovement>;
  Item: TStockMovement;
  Data: TJSONArray;
  LimitText: string;
  Limit: Integer;
begin
  Context := TApiRequestContext.Current(Req);
  LimitText := QueryValue(Req, 'limit');
  if LimitText = '' then Limit := 200
  else if not TryStrToInt(LimitText, Limit) then
    raise EResourceValidation.Create('invalid_field:limit');
  Items := TApiScope.Resolve<TListStockMovements>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'],
    QueryValue(Req, 'product_id'), QueryValue(Req, 'warehouse_id'), QueryValue(Req, 'kind'),
    Limit, Context.RequestId, Context.RemoteIp);
  Data := TJSONArray.Create;
  for Item in Items do Data.AddElement(MovementJson(Item));
  WriteJson(Res, 200, TJSONObject.Create.AddPair('data', Data));
end;

procedure TStockController.Receive(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['warehouse_id', 'supplier_name', 'document', 'idempotency_key', 'lines']);
    WriteJson(Res, 201, ReceiptJson(TApiScope.Resolve<TReceiveStock>(Req).Execute(BearerToken(Req),
      Req.Params['establishment_id'], RequiredText(Body, 'warehouse_id'),
      OptionalText(Body, 'supplier_name'), OptionalText(Body, 'document'),
      RequiredText(Body, 'idempotency_key'), ParseLines(Body), Context.RequestId, Context.RemoteIp)));
  finally
    Body.Free;
  end;
end;

procedure TStockController.ReceiveNfe(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['warehouse_id', 'idempotency_key', 'xml']);
    WriteJson(Res, 201, ReceiptJson(TApiScope.Resolve<TImportStockNfe>(Req).Execute(BearerToken(Req),
      Req.Params['establishment_id'], RequiredText(Body, 'warehouse_id'),
      RequiredText(Body, 'xml'), RequiredText(Body, 'idempotency_key'),
      Context.RequestId, Context.RemoteIp)));
  finally
    Body.Free;
  end;
end;

procedure TStockController.Issue(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['warehouse_id', 'product_id', 'reason', 'idempotency_key',
      'quantity_milli', 'unit_cost_cents']);
    WriteJson(Res, 201, MovementJson(TApiScope.Resolve<TIssueStock>(Req).Execute(BearerToken(Req),
      Req.Params['establishment_id'], RequiredText(Body, 'warehouse_id'),
      RequiredText(Body, 'product_id'), RequiredText(Body, 'reason'),
      OptionalText(Body, 'idempotency_key'), OptionalInt64(Body, 'quantity_milli', 0),
      OptionalInt64(Body, 'unit_cost_cents', 0), Context.RequestId, Context.RemoteIp)));
  finally
    Body.Free;
  end;
end;

procedure TStockController.Transfer(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['from_warehouse_id', 'to_warehouse_id', 'reason',
      'idempotency_key', 'lines']);
    WriteJson(Res, 201, TransferJson(TApiScope.Resolve<TTransferStock>(Req).Execute(BearerToken(Req),
      Req.Params['establishment_id'], RequiredText(Body, 'from_warehouse_id'),
      RequiredText(Body, 'to_warehouse_id'), OptionalText(Body, 'reason'),
      RequiredText(Body, 'idempotency_key'), ParseLines(Body), Context.RequestId, Context.RemoteIp)));
  finally
    Body.Free;
  end;
end;

procedure TStockController.Reverse(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['reason', 'idempotency_key']);
    WriteJson(Res, 201, MovementJson(TApiScope.Resolve<TReverseStockMovement>(Req).Execute(BearerToken(Req),
      Req.Params['establishment_id'], Req.Params['movement_id'], RequiredText(Body, 'reason'),
      OptionalText(Body, 'idempotency_key'), Context.RequestId, Context.RemoteIp)));
  finally
    Body.Free;
  end;
end;

procedure TStockController.CreateCount(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['warehouse_id', 'idempotency_key', 'notes', 'lines']);
    WriteJson(Res, 201, CountJson(TApiScope.Resolve<TCreateStockCount>(Req).Execute(BearerToken(Req),
      Req.Params['establishment_id'], RequiredText(Body, 'warehouse_id'),
      OptionalText(Body, 'notes'), RequiredText(Body, 'idempotency_key'), ParseCountLines(Body),
      Context.RequestId, Context.RemoteIp)));
  finally
    Body.Free;
  end;
end;

procedure TStockController.ListCounts(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Items: TArray<TStockCount>;
  Item: TStockCount;
  Data: TJSONArray;
  LimitText: string;
  Limit: Integer;
begin
  Context := TApiRequestContext.Current(Req);
  LimitText := QueryValue(Req, 'limit');
  if LimitText = '' then Limit := 100
  else if not TryStrToInt(LimitText, Limit) then
    raise EResourceValidation.Create('invalid_field:limit');
  Items := TApiScope.Resolve<TListStockCounts>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'], Limit,
    Context.RequestId, Context.RemoteIp);
  Data := TJSONArray.Create;
  for Item in Items do Data.AddElement(CountJson(Item));
  WriteJson(Res, 200, TJSONObject.Create.AddPair('data', Data));
end;

procedure TStockController.Produce(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Body: TJSONObject;
begin
  Context := TApiRequestContext.Current(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['warehouse_id', 'product_id', 'quantity_milli',
      'idempotency_key', 'notes']);
    WriteJson(Res, 201, ProductionJson(TApiScope.Resolve<TProduceStock>(Req).Execute(BearerToken(Req),
      Req.Params['establishment_id'], RequiredText(Body, 'warehouse_id'),
      RequiredText(Body, 'product_id'), OptionalText(Body, 'notes'),
      RequiredText(Body, 'idempotency_key'), OptionalInt64(Body, 'quantity_milli', 0),
      Context.RequestId, Context.RemoteIp)));
  finally
    Body.Free;
  end;
end;

procedure TStockController.ListProductions(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Items: TArray<TStockProduction>;
  Item: TStockProduction;
  Data: TJSONArray;
  LimitText: string;
  Limit: Integer;
begin
  Context := TApiRequestContext.Current(Req);
  LimitText := QueryValue(Req, 'limit');
  if LimitText = '' then Limit := 100
  else if not TryStrToInt(LimitText, Limit) then
    raise EResourceValidation.Create('invalid_field:limit');
  Items := TApiScope.Resolve<TListStockProductions>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'], Limit,
    Context.RequestId, Context.RemoteIp);
  Data := TJSONArray.Create;
  for Item in Items do Data.AddElement(ProductionJson(Item));
  WriteJson(Res, 200, TJSONObject.Create.AddPair('data', Data));
end;

procedure TStockController.RecipeExplosion(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Items: TArray<TStockExplosionLine>;
  Item: TStockExplosionLine;
  Data: TJSONArray;
  Row: TJSONObject;
  Quantity: Int64;
  QuantityText: string;
begin
  Context := TApiRequestContext.Current(Req);
  QuantityText := QueryValue(Req, 'quantity_milli');
  if QuantityText = '' then Quantity := 0
  else if not TryStrToInt64(QuantityText, Quantity) then
    raise EResourceValidation.Create('invalid_field:quantity_milli');
  Items := TApiScope.Resolve<TGetRecipeExplosion>(Req).Execute(BearerToken(Req), Req.Params['establishment_id'],
    Req.Params['recipe_id'], Quantity, Context.RequestId, Context.RemoteIp);
  Data := TJSONArray.Create;
  for Item in Items do
  begin
    Row := TJSONObject.Create;
    Row.AddPair('product_id', Item.ProductId);
    Row.AddPair('quantity_milli', TJSONNumber.Create(Item.QuantityMilli));
    Data.AddElement(Row);
  end;
  WriteJson(Res, 200, TJSONObject.Create.AddPair('data', Data));
end;

end.
