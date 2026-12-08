unit RhemAliceFood.Infrastructure.Repositories.Stock;

// Persistência do domínio de estoque. SQL parametrizado na mesma conexão/transação do serviço.
// O saldo é lido com WITH LOCK para serializar movimentos concorrentes do mesmo par
// depósito/produto; o razão só recebe INSERT (imutável por trigger no banco).

interface

uses
  System.SysUtils, System.Variants, FireDAC.Comp.Client, FireDAC.Stan.Param,
  RhemAliceFood.Domain.Rules.Stock,
  RhemAliceFood.Application.Stock.Ports,
  RhemAliceFood.Domain.Core.Exceptions;

type
  TStockRepository = class(TInterfacedObject, IStockRepository)
  private
    FConnection: TFDConnection;
    function NewQuery(const ASql: string): TFDQuery;
    function ScalarInt64(const ASql, AParam: string; const AValue: string): Int64;
    // Executa um contador de indicador. Vincula :e sempre e :w apenas quando o SQL filtra
    // depósito (AHasWarehouse); assim o mesmo helper serve aos contadores por filial.
    function IndicatorsScalar(const ASql, AEstablishmentId, AWarehouseId: string;
      const AHasWarehouse: Boolean): Int64;
  public
    constructor Create(const AConnection: TFDConnection);
    function ResolveProduct(const ACompanyId, AProductId: string; out ACode, ADescription: string): Boolean;
    function ResolveProductByCode(const ACompanyId, ACode, AEan: string;
      out AProductId, AUnitId, AProductCode, ADescription: string): Boolean;
    function ResolveUnitByCode(const ACompanyId, ACode: string; out AUnitId: string): Boolean;
    function UnitExists(const ACompanyId, AUnitId: string): Boolean;
    function WarehouseExists(const AEstablishmentId, AWarehouseId: string): Boolean;
    function DefaultWarehouseId(const AEstablishmentId: string): string;
    function PolicyMode(const AEstablishmentId, AProductId: string): string;
    function ProductUnit(const ACompanyId, AProductId: string; out AUnitId: string): Boolean;
    function ConversionFactor(const AEstablishmentId, AProductId, AUnitId: string): Int64;
    function AllowNegative(const AEstablishmentId, AProductId: string): Boolean;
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
    function LoadRecipeByProduct(const AEstablishmentId, AProductId: string;
      out ALines: TArray<TStockRecipeLine>; out AYieldMilli: Int64): Boolean;
    function LoadRecipeById(const AEstablishmentId, ARecipeId: string;
      out AProductId: string; out ALines: TArray<TStockRecipeLine>;
      out AYieldMilli: Int64): Boolean;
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
    function Indicators(const AEstablishmentId, AWarehouseId: string): TStockIndicators;
    function ListMovements(const AEstablishmentId, AProductId, AWarehouseId, AKind: string;
      const ALimit: Integer): TArray<TStockMovement>;
    function ReversalExists(const AEstablishmentId, AMovementId: string): Boolean;
  end;

implementation

procedure ReadMovement(const AQuery: TFDQuery; out AMovement: TStockMovement); forward;

const
  MovementColumns = 'm.id, m.company_id, m.establishment_id, m.warehouse_id, ' +
    'w.name AS warehouse_name, m.product_id, p.code AS product_code, ' +
    'p.description AS product_description, m.kind, m.reason, m.origin_type, m.origin_id, ' +
    'm.origin_line_id, m.actor_id, u.display_name AS actor_name, m.idempotency_key, ' +
    'm.reverses_movement_id, m.occurred_at, m.quantity_milli, m.unit_cost_cents, ' +
    'm.balance_after_milli';
  MovementFrom = ' FROM stock_movements m JOIN stock_warehouses w ON w.id = m.warehouse_id ' +
    'JOIN products p ON p.id = m.product_id LEFT JOIN users u ON u.id = m.actor_id';

function NewId: string;
begin
  Result := LowerCase(TGUID.NewGuid.ToString.Substring(1, 36));
end;

function Nullable(const AText: string): Variant;
begin
  if AText = '' then Result := Null else Result := AText;
end;

constructor TStockRepository.Create(const AConnection: TFDConnection);
begin
  inherited Create;
  FConnection := AConnection;
end;

function TStockRepository.NewQuery(const ASql: string): TFDQuery;
begin
  Result := TFDQuery.Create(nil);
  Result.Connection := FConnection;
  Result.SQL.Text := ASql;
end;

function TStockRepository.ScalarInt64(const ASql, AParam: string; const AValue: string): Int64;
var
  Q: TFDQuery;
begin
  Result := 0;
  Q := NewQuery(ASql);
  try
    Q.ParamByName(AParam).AsString := AValue;
    Q.Open;
    if not Q.Eof then Result := Q.Fields[0].AsLargeInt;
  finally
    Q.Free;
  end;
end;

function TStockRepository.IndicatorsScalar(const ASql, AEstablishmentId,
  AWarehouseId: string; const AHasWarehouse: Boolean): Int64;
var
  Q: TFDQuery;
begin
  Result := 0;
  Q := NewQuery(ASql);
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    if AHasWarehouse then Q.ParamByName('w').AsString := AWarehouseId;
    Q.Open;
    if not Q.Eof then Result := Q.Fields[0].AsLargeInt;
  finally
    Q.Free;
  end;
end;

function TStockRepository.ResolveProduct(const ACompanyId, AProductId: string;
  out ACode, ADescription: string): Boolean;
var
  Q: TFDQuery;
begin
  ACode := '';
  ADescription := '';
  Q := NewQuery('SELECT code, description FROM products WHERE id = :id AND company_id = :c AND active = 1');
  try
    Q.ParamByName('id').AsString := AProductId;
    Q.ParamByName('c').AsString := ACompanyId;
    Q.Open;
    Result := not Q.Eof;
    if Result then
    begin
      ACode := Q.FieldByName('code').AsString;
      ADescription := Q.FieldByName('description').AsString;
    end;
  finally
    Q.Free;
  end;
end;

function TStockRepository.ResolveProductByCode(const ACompanyId, ACode, AEan: string;
  out AProductId, AUnitId, AProductCode, ADescription: string): Boolean;
var
  Q: TFDQuery;
begin
  AProductId := '';
  AUnitId := '';
  AProductCode := '';
  ADescription := '';
  Q := NewQuery('SELECT id, unit_id, code, description FROM products WHERE company_id = :c AND ' +
    'active = 1 AND LOWER(code) = LOWER(:code)');
  try
    Q.ParamByName('c').AsString := ACompanyId;
    Q.ParamByName('code').AsString := ACode;
    Q.Open;
    // Sem coluna de código de barras no cadastro: o EAN da NF-e é usado apenas como
    // alternativa ao código do produto (mesma coluna `code`).
    if Q.Eof and (AEan <> '') then
    begin
      Q.Close;
      Q.ParamByName('code').AsString := AEan;
      Q.Open;
    end;
    Result := not Q.Eof;
    if Result then
    begin
      AProductId := LowerCase(Q.FieldByName('id').AsString);
      AUnitId := LowerCase(Q.FieldByName('unit_id').AsString);
      AProductCode := Q.FieldByName('code').AsString;
      ADescription := Q.FieldByName('description').AsString;
    end;
  finally
    Q.Free;
  end;
end;

function TStockRepository.ResolveUnitByCode(const ACompanyId, ACode: string;
  out AUnitId: string): Boolean;
var
  Q: TFDQuery;
begin
  AUnitId := '';
  Q := NewQuery('SELECT id FROM units WHERE company_id = :c AND active = 1 AND LOWER(code) = LOWER(:code)');
  try
    Q.ParamByName('c').AsString := ACompanyId;
    Q.ParamByName('code').AsString := ACode;
    Q.Open;
    Result := not Q.Eof;
    if Result then AUnitId := LowerCase(Q.FieldByName('id').AsString);
  finally
    Q.Free;
  end;
end;

function TStockRepository.UnitExists(const ACompanyId, AUnitId: string): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewQuery('SELECT 1 FROM units WHERE id = :id AND company_id = :c AND active = 1');
  try
    Q.ParamByName('id').AsString := AUnitId;
    Q.ParamByName('c').AsString := ACompanyId;
    Q.Open;
    Result := not Q.Eof;
  finally
    Q.Free;
  end;
end;

function TStockRepository.WarehouseExists(const AEstablishmentId, AWarehouseId: string): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewQuery('SELECT 1 FROM stock_warehouses WHERE id = :id AND establishment_id = :e AND active = 1');
  try
    Q.ParamByName('id').AsString := AWarehouseId;
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.Open;
    Result := not Q.Eof;
  finally
    Q.Free;
  end;
end;

// Fator da unidade comercial para a unidade base em milésimos (12 -> 12000). Sem conversão
// cadastrada, só vale 1000 quando a unidade é a própria base da política do produto.
function TStockRepository.ConversionFactor(const AEstablishmentId, AProductId,
  AUnitId: string): Int64;
var
  Q: TFDQuery;
  BaseUnitId: string;
begin
  Q := NewQuery('SELECT factor_milli FROM stock_conversions WHERE establishment_id = :e AND ' +
    'product_id = :p AND unit_id = :u AND active = 1');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('p').AsString := AProductId;
    Q.ParamByName('u').AsString := AUnitId;
    Q.Open;
    if not Q.Eof then Exit(Q.Fields[0].AsLargeInt);
  finally
    Q.Free;
  end;
  Q := NewQuery('SELECT base_unit_id FROM stock_policies WHERE establishment_id = :e AND ' +
    'product_id = :p AND active = 1');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('p').AsString := AProductId;
    Q.Open;
    if not Q.Eof then BaseUnitId := Q.FieldByName('base_unit_id').AsString else BaseUnitId := '';
  finally
    Q.Free;
  end;
  if BaseUnitId = AUnitId then Exit(1000);
  if BaseUnitId = '' then Exit(1000); // produto sem política: unidade informada é tratada como base
  raise EDomainValidation.Create('missing_conversion');
end;

function TStockRepository.AllowNegative(const AEstablishmentId, AProductId: string): Boolean;
var
  Q: TFDQuery;
begin
  Result := False;
  Q := NewQuery('SELECT allow_negative FROM stock_policies WHERE establishment_id = :e AND ' +
    'product_id = :p AND active = 1');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('p').AsString := AProductId;
    Q.Open;
    if not Q.Eof then Result := Q.FieldByName('allow_negative').AsInteger = 1;
  finally
    Q.Free;
  end;
end;

procedure TStockRepository.LockBalance(const ACompanyId, AEstablishmentId, AWarehouseId,
  AProductId: string; out ABalanceId: string; out AQuantity, AReserved, ACost: Int64;
  out AVersion: Integer);
var
  Q: TFDQuery;
begin
  Q := NewQuery('SELECT id, quantity_milli, reserved_milli, cost_cents, version FROM stock_balances ' +
    'WHERE warehouse_id = :w AND product_id = :p WITH LOCK');
  try
    Q.ParamByName('w').AsString := AWarehouseId;
    Q.ParamByName('p').AsString := AProductId;
    Q.Open;
    if not Q.Eof then
    begin
      ABalanceId := Q.FieldByName('id').AsString;
      AQuantity := Q.FieldByName('quantity_milli').AsLargeInt;
      AReserved := Q.FieldByName('reserved_milli').AsLargeInt;
      ACost := Q.FieldByName('cost_cents').AsLargeInt;
      AVersion := Q.FieldByName('version').AsInteger;
      Exit;
    end;
  finally
    Q.Free;
  end;

  ABalanceId := NewId;
  AQuantity := 0;
  AReserved := 0;
  ACost := 0;
  AVersion := 1;
  Q := NewQuery('INSERT INTO stock_balances (id, company_id, establishment_id, warehouse_id, ' +
    'product_id, quantity_milli, reserved_milli, cost_cents, version) ' +
    'VALUES (:id, :c, :e, :w, :p, 0, 0, 0, 1)');
  try
    Q.ParamByName('id').AsString := ABalanceId;
    Q.ParamByName('c').AsString := ACompanyId;
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('w').AsString := AWarehouseId;
    Q.ParamByName('p').AsString := AProductId;
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

procedure TStockRepository.UpdateBalance(const ABalanceId: string; const AExpectedVersion: Integer;
  const AQuantity, AReserved, ACost: Int64);
var
  Q: TFDQuery;
begin
  Q := NewQuery('UPDATE stock_balances SET quantity_milli = :q, reserved_milli = :r, ' +
    'cost_cents = :cost, version = version + 1, updated_at = utc_now() ' +
    'WHERE id = :id AND version = :v');
  try
    Q.ParamByName('q').AsLargeInt := AQuantity;
    Q.ParamByName('r').AsLargeInt := AReserved;
    Q.ParamByName('cost').AsLargeInt := ACost;
    Q.ParamByName('id').AsString := ABalanceId;
    Q.ParamByName('v').AsInteger := AExpectedVersion;
    Q.ExecSQL;
    if Q.RowsAffected = 0 then raise EVersionConflict.Create('stock_balance_conflict');
  finally
    Q.Free;
  end;
end;

procedure TStockRepository.AddMovement(const AMovement: TStockMovement);
var
  Q: TFDQuery;
begin
  Q := NewQuery('INSERT INTO stock_movements (id, company_id, establishment_id, warehouse_id, ' +
    'product_id, kind, quantity_milli, unit_cost_cents, balance_after_milli, effective_at, ' +
    'occurred_at, actor_id, reason, origin_type, origin_id, origin_line_id, idempotency_key, ' +
    'reverses_movement_id, created_at) VALUES (:id, :c, :e, :w, :p, :kind, :qty, :cost, :after, ' +
    ':effective, :occurred, :actor, :reason, :origin_type, :origin, :origin_line, :key, :reverses, :created)');
  try
    Q.ParamByName('id').AsString := AMovement.Id;
    Q.ParamByName('c').AsString := AMovement.CompanyId;
    Q.ParamByName('e').AsString := AMovement.EstablishmentId;
    Q.ParamByName('w').AsString := AMovement.WarehouseId;
    Q.ParamByName('p').AsString := AMovement.ProductId;
    Q.ParamByName('kind').AsString := AMovement.Kind;
    Q.ParamByName('qty').AsLargeInt := AMovement.QuantityMilli;
    Q.ParamByName('cost').AsLargeInt := AMovement.UnitCostCents;
    Q.ParamByName('after').AsLargeInt := AMovement.BalanceAfterMilli;
    Q.ParamByName('effective').AsString := AMovement.OccurredAt;
    Q.ParamByName('occurred').AsString := AMovement.OccurredAt;
    Q.ParamByName('created').AsString := AMovement.OccurredAt;
    Q.ParamByName('actor').Value := Nullable(AMovement.ActorId);
    Q.ParamByName('reason').Value := Nullable(AMovement.Reason);
    Q.ParamByName('origin_type').Value := Nullable(AMovement.OriginType);
    Q.ParamByName('origin').Value := Nullable(AMovement.OriginId);
    Q.ParamByName('origin_line').Value := Nullable(AMovement.OriginLineId);
    Q.ParamByName('key').Value := Nullable(AMovement.IdempotencyKey);
    Q.ParamByName('reverses').Value := Nullable(AMovement.ReversesMovementId);
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

procedure ReadMovement(const AQuery: TFDQuery; out AMovement: TStockMovement);
begin
  AMovement := Default(TStockMovement);
  AMovement.Id := AQuery.FieldByName('id').AsString;
  AMovement.CompanyId := AQuery.FieldByName('company_id').AsString;
  AMovement.EstablishmentId := AQuery.FieldByName('establishment_id').AsString;
  AMovement.WarehouseId := AQuery.FieldByName('warehouse_id').AsString;
  AMovement.WarehouseName := AQuery.FieldByName('warehouse_name').AsString;
  AMovement.ProductId := AQuery.FieldByName('product_id').AsString;
  AMovement.ProductCode := AQuery.FieldByName('product_code').AsString;
  AMovement.ProductDescription := AQuery.FieldByName('product_description').AsString;
  AMovement.Kind := AQuery.FieldByName('kind').AsString;
  AMovement.Reason := AQuery.FieldByName('reason').AsString;
  AMovement.OriginType := AQuery.FieldByName('origin_type').AsString;
  AMovement.OriginId := AQuery.FieldByName('origin_id').AsString;
  AMovement.OriginLineId := AQuery.FieldByName('origin_line_id').AsString;
  AMovement.ActorId := AQuery.FieldByName('actor_id').AsString;
  AMovement.ActorName := AQuery.FieldByName('actor_name').AsString;
  AMovement.IdempotencyKey := AQuery.FieldByName('idempotency_key').AsString;
  AMovement.ReversesMovementId := AQuery.FieldByName('reverses_movement_id').AsString;
  AMovement.OccurredAt := AQuery.FieldByName('occurred_at').AsString;
  AMovement.QuantityMilli := AQuery.FieldByName('quantity_milli').AsLargeInt;
  AMovement.UnitCostCents := AQuery.FieldByName('unit_cost_cents').AsLargeInt;
  AMovement.BalanceAfterMilli := AQuery.FieldByName('balance_after_milli').AsLargeInt;
end;

function TStockRepository.FindMovement(const AEstablishmentId, AId: string;
  out AMovement: TStockMovement): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewQuery('SELECT ' + MovementColumns + MovementFrom +
    ' WHERE m.establishment_id = :e AND m.id = :id');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('id').AsString := AId;
    Q.Open;
    Result := not Q.Eof;
    if Result then ReadMovement(Q, AMovement);
  finally
    Q.Free;
  end;
end;

function TStockRepository.MovementIdByKey(const AEstablishmentId, AKey: string): string;
var
  Q: TFDQuery;
begin
  Result := '';
  Q := NewQuery('SELECT id FROM stock_movements WHERE establishment_id = :e AND idempotency_key = :k');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('k').AsString := AKey;
    Q.Open;
    if not Q.Eof then Result := Q.FieldByName('id').AsString;
  finally
    Q.Free;
  end;
end;

function TStockRepository.ReceiptIdByKey(const AEstablishmentId, AKey: string): string;
var
  Q: TFDQuery;
begin
  Result := '';
  Q := NewQuery('SELECT id FROM stock_receipts WHERE establishment_id = :e AND idempotency_key = :k');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('k').AsString := AKey;
    Q.Open;
    if not Q.Eof then Result := Q.FieldByName('id').AsString;
  finally
    Q.Free;
  end;
end;

function TStockRepository.ReceiptIdByNfeKey(const AEstablishmentId, AKey: string): string;
var
  Q: TFDQuery;
begin
  Result := '';
  if AKey = '' then Exit;
  Q := NewQuery('SELECT id FROM stock_receipts WHERE establishment_id = :e AND nfe_key = :k');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('k').AsString := AKey;
    Q.Open;
    if not Q.Eof then Result := Q.FieldByName('id').AsString;
  finally
    Q.Free;
  end;
end;

function TStockRepository.TransferIdByKey(const AEstablishmentId, AKey: string): string;
var
  Q: TFDQuery;
begin
  Result := '';
  Q := NewQuery('SELECT id FROM stock_transfers WHERE establishment_id = :e AND idempotency_key = :k');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('k').AsString := AKey;
    Q.Open;
    if not Q.Eof then Result := Q.FieldByName('id').AsString;
  finally
    Q.Free;
  end;
end;

procedure TStockRepository.InsertReceipt(const AReceipt: TStockReceipt; const ACompanyId,
  AEstablishmentId, AWarehouseId, AIdempotencyKey, AActorId, AAt: string);
var
  Q: TFDQuery;
begin
  Q := NewQuery('INSERT INTO stock_receipts (id, company_id, establishment_id, warehouse_id, ' +
    'supplier_name, document, nfe_key, status, total_cents, idempotency_key, confirmed_at, actor_id) ' +
    'VALUES (:id, :c, :e, :w, :supplier, :doc, :nfe, ''confirmed'', :total, :key, :at, :actor)');
  try
    Q.ParamByName('id').AsString := AReceipt.Id;
    Q.ParamByName('c').AsString := ACompanyId;
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('w').AsString := AWarehouseId;
    Q.ParamByName('supplier').Value := Nullable(AReceipt.SupplierName);
    Q.ParamByName('doc').Value := Nullable(AReceipt.Document);
    Q.ParamByName('nfe').Value := Nullable(AReceipt.NfeKey);
    Q.ParamByName('total').AsLargeInt := AReceipt.TotalCents;
    Q.ParamByName('key').Value := Nullable(AIdempotencyKey);
    Q.ParamByName('at').AsString := AAt;
    Q.ParamByName('actor').Value := Nullable(AActorId);
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

procedure TStockRepository.InsertReceiptLine(const AEstablishmentId, ACompanyId, AReceiptId: string;
  const ALine: TStockReceiptLine);
var
  Q: TFDQuery;
begin
  Q := NewQuery('INSERT INTO stock_receipt_lines (id, company_id, establishment_id, receipt_id, ' +
    'product_id, unit_id, quantity_milli, factor_milli, base_quantity_milli, unit_cost_cents, ' +
    'base_cost_cents, movement_id) VALUES (:id, :c, :e, :receipt, :p, :u, :qty, :factor, :base, ' +
    ':cost, :basecost, :movement)');
  try
    Q.ParamByName('id').AsString := NewId;
    Q.ParamByName('c').AsString := ACompanyId;
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('receipt').AsString := AReceiptId;
    Q.ParamByName('p').AsString := ALine.ProductId;
    Q.ParamByName('u').AsString := ALine.UnitId;
    Q.ParamByName('qty').AsLargeInt := ALine.QuantityMilli;
    Q.ParamByName('factor').AsLargeInt := ALine.FactorMilli;
    Q.ParamByName('base').AsLargeInt := ALine.BaseQuantityMilli;
    Q.ParamByName('cost').AsLargeInt := ALine.UnitCostCents;
    Q.ParamByName('basecost').AsLargeInt := ALine.BaseCostCents;
    Q.ParamByName('movement').Value := Nullable(ALine.MovementId);
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

function TStockRepository.LoadReceipt(const AEstablishmentId, AId: string;
  out AReceipt: TStockReceipt): Boolean;
var
  Q: TFDQuery;
  Line: TStockReceiptLine;
begin
  AReceipt := Default(TStockReceipt);
  Q := NewQuery('SELECT id, warehouse_id, supplier_name, document, nfe_key, confirmed_at, total_cents ' +
    'FROM stock_receipts WHERE establishment_id = :e AND id = :id');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('id').AsString := AId;
    Q.Open;
    Result := not Q.Eof;
    if not Result then Exit;
    AReceipt.Id := Q.FieldByName('id').AsString;
    AReceipt.WarehouseId := Q.FieldByName('warehouse_id').AsString;
    AReceipt.SupplierName := Q.FieldByName('supplier_name').AsString;
    AReceipt.Document := Q.FieldByName('document').AsString;
    AReceipt.NfeKey := Q.FieldByName('nfe_key').AsString;
    AReceipt.ConfirmedAt := Q.FieldByName('confirmed_at').AsString;
    AReceipt.TotalCents := Q.FieldByName('total_cents').AsLargeInt;
  finally
    Q.Free;
  end;

  Q := NewQuery('SELECT product_id, unit_id, quantity_milli, factor_milli, base_quantity_milli, ' +
    'unit_cost_cents, base_cost_cents, movement_id FROM stock_receipt_lines ' +
    'WHERE receipt_id = :id ORDER BY created_at');
  try
    Q.ParamByName('id').AsString := AId;
    Q.Open;
    while not Q.Eof do
    begin
      Line := Default(TStockReceiptLine);
      Line.ProductId := Q.FieldByName('product_id').AsString;
      Line.UnitId := Q.FieldByName('unit_id').AsString;
      Line.QuantityMilli := Q.FieldByName('quantity_milli').AsLargeInt;
      Line.FactorMilli := Q.FieldByName('factor_milli').AsLargeInt;
      Line.BaseQuantityMilli := Q.FieldByName('base_quantity_milli').AsLargeInt;
      Line.UnitCostCents := Q.FieldByName('unit_cost_cents').AsLargeInt;
      Line.BaseCostCents := Q.FieldByName('base_cost_cents').AsLargeInt;
      Line.MovementId := Q.FieldByName('movement_id').AsString;
      AReceipt.Lines := AReceipt.Lines + [Line];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TStockRepository.InsertTransfer(const ATransfer: TStockTransfer; const ACompanyId,
  AEstablishmentId, AIdempotencyKey, AActorId: string);
var
  Q: TFDQuery;
begin
  Q := NewQuery('INSERT INTO stock_transfers (id, company_id, establishment_id, from_warehouse_id, ' +
    'to_warehouse_id, status, reason, idempotency_key, occurred_at, actor_id) VALUES (:id, :c, :e, ' +
    ':from_w, :to_w, ''confirmed'', :reason, :key, :at, :actor)');
  try
    Q.ParamByName('id').AsString := ATransfer.Id;
    Q.ParamByName('c').AsString := ACompanyId;
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('from_w').AsString := ATransfer.FromWarehouseId;
    Q.ParamByName('to_w').AsString := ATransfer.ToWarehouseId;
    Q.ParamByName('reason').Value := Nullable(ATransfer.Reason);
    Q.ParamByName('key').Value := Nullable(AIdempotencyKey);
    Q.ParamByName('at').AsString := ATransfer.OccurredAt;
    Q.ParamByName('actor').Value := Nullable(AActorId);
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

procedure TStockRepository.InsertTransferLine(const ACompanyId, AEstablishmentId,
  ATransferId: string; const ALine: TStockTransferLine);
var
  Q: TFDQuery;
begin
  Q := NewQuery('INSERT INTO stock_transfer_lines (id, company_id, establishment_id, transfer_id, ' +
    'product_id, quantity_milli, movement_out_id, movement_in_id) ' +
    'VALUES (:id, :c, :e, :transfer, :p, :qty, :out_m, :in_m)');
  try
    Q.ParamByName('id').AsString := NewId;
    Q.ParamByName('c').AsString := ACompanyId;
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('transfer').AsString := ATransferId;
    Q.ParamByName('p').AsString := ALine.ProductId;
    Q.ParamByName('qty').AsLargeInt := ALine.QuantityMilli;
    Q.ParamByName('out_m').Value := Nullable(ALine.MovementOutId);
    Q.ParamByName('in_m').Value := Nullable(ALine.MovementInId);
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

function TStockRepository.LoadTransfer(const AEstablishmentId, AId: string;
  out ATransfer: TStockTransfer): Boolean;
var
  Q: TFDQuery;
  Line: TStockTransferLine;
begin
  ATransfer := Default(TStockTransfer);
  Q := NewQuery('SELECT id, from_warehouse_id, to_warehouse_id, reason, occurred_at ' +
    'FROM stock_transfers WHERE establishment_id = :e AND id = :id');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('id').AsString := AId;
    Q.Open;
    Result := not Q.Eof;
    if not Result then Exit;
    ATransfer.Id := Q.FieldByName('id').AsString;
    ATransfer.FromWarehouseId := Q.FieldByName('from_warehouse_id').AsString;
    ATransfer.ToWarehouseId := Q.FieldByName('to_warehouse_id').AsString;
    ATransfer.Reason := Q.FieldByName('reason').AsString;
    ATransfer.OccurredAt := Q.FieldByName('occurred_at').AsString;
  finally
    Q.Free;
  end;

  Q := NewQuery('SELECT product_id, quantity_milli, movement_out_id, movement_in_id ' +
    'FROM stock_transfer_lines WHERE transfer_id = :id ORDER BY created_at');
  try
    Q.ParamByName('id').AsString := AId;
    Q.Open;
    while not Q.Eof do
    begin
      Line := Default(TStockTransferLine);
      Line.ProductId := Q.FieldByName('product_id').AsString;
      Line.QuantityMilli := Q.FieldByName('quantity_milli').AsLargeInt;
      Line.MovementOutId := Q.FieldByName('movement_out_id').AsString;
      Line.MovementInId := Q.FieldByName('movement_in_id').AsString;
      ATransfer.Lines := ATransfer.Lines + [Line];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TStockRepository.ListBalances(const AEstablishmentId, AWarehouseId, ASearch: string;
  const ABelowMinimum: Boolean; const ALimit: Integer): TArray<TStockBalance>;
var
  Q: TFDQuery;
  Item: TStockBalance;
  Sql: string;
begin
  Sql := 'SELECT b.product_id, p.code AS product_code, p.description, b.warehouse_id, ' +
    'w.name AS warehouse_name, b.quantity_milli, b.reserved_milli, b.cost_cents, b.version, ' +
    'b.updated_at, pol.minimum_milli, pol.id AS policy_id FROM stock_balances b ' +
    'JOIN products p ON p.id = b.product_id JOIN stock_warehouses w ON w.id = b.warehouse_id ' +
    'LEFT JOIN stock_policies pol ON pol.establishment_id = b.establishment_id AND ' +
    'pol.product_id = b.product_id AND pol.active = 1 ' +
    'WHERE b.establishment_id = :e AND w.active = 1 ';
  if AWarehouseId <> '' then Sql := Sql + 'AND b.warehouse_id = :w ';
  if ASearch <> '' then
    Sql := Sql + 'AND (LOWER(p.code) LIKE :q1 OR LOWER(p.description) LIKE :q2) ';
  if ABelowMinimum then
    Sql := Sql + 'AND b.quantity_milli < COALESCE(pol.minimum_milli, 0) ';
  Sql := Sql + 'ORDER BY p.description, w.code ROWS :limit';
  Q := NewQuery(Sql);
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    if AWarehouseId <> '' then Q.ParamByName('w').AsString := AWarehouseId;
    if ASearch <> '' then
    begin
      Q.ParamByName('q1').AsString := '%' + LowerCase(ASearch) + '%';
      Q.ParamByName('q2').AsString := Q.ParamByName('q1').AsString;
    end;
    Q.ParamByName('limit').AsInteger := ALimit;
    Q.Open;
    Result := nil;
    while not Q.Eof do
    begin
      Item := Default(TStockBalance);
      Item.ProductId := Q.FieldByName('product_id').AsString;
      Item.ProductCode := Q.FieldByName('product_code').AsString;
      Item.ProductDescription := Q.FieldByName('description').AsString;
      Item.WarehouseId := Q.FieldByName('warehouse_id').AsString;
      Item.WarehouseName := Q.FieldByName('warehouse_name').AsString;
      Item.QuantityMilli := Q.FieldByName('quantity_milli').AsLargeInt;
      Item.ReservedMilli := Q.FieldByName('reserved_milli').AsLargeInt;
      Item.CostCents := Q.FieldByName('cost_cents').AsLargeInt;
      Item.HasPolicy := not Q.FieldByName('policy_id').IsNull;
      if Item.HasPolicy then Item.MinimumMilli := Q.FieldByName('minimum_milli').AsLargeInt;
      Item.Version := Q.FieldByName('version').AsInteger;
      Item.UpdatedAt := Q.FieldByName('updated_at').AsString;
      Result := Result + [Item];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TStockRepository.Indicators(const AEstablishmentId,
  AWarehouseId: string): TStockIndicators;
var
  Sql: string;
  FilterWarehouse: Boolean;
begin
  Result := Default(TStockIndicators);
  FilterWarehouse := AWarehouseId <> '';

  // Política é por empresa/filial, não por depósito: o filtro de depósito não se aplica aqui
  // (ele só restringe os contadores derivados de saldo). Conta políticas ativas da filial.
  Result.ProductsTracked := IndicatorsScalar(
    'SELECT COUNT(*) FROM stock_policies pol ' +
    'WHERE pol.establishment_id = :e AND pol.active = 1',
    AEstablishmentId, '', False);

  // Abaixo do mínimo: mesma comparação de ListBalances (quantity_milli < minimum_milli),
  // porém exigindo mínimo positivo para não contar saldo negativo de política sem mínimo.
  Sql := 'SELECT COUNT(*) FROM stock_balances b ' +
    'JOIN stock_warehouses w ON w.id = b.warehouse_id ' +
    'JOIN stock_policies pol ON pol.establishment_id = b.establishment_id ' +
    'AND pol.product_id = b.product_id AND pol.active = 1 ' +
    'WHERE b.establishment_id = :e AND w.active = 1 ' +
    'AND pol.minimum_milli > 0 AND b.quantity_milli < pol.minimum_milli';
  if FilterWarehouse then Sql := Sql + ' AND b.warehouse_id = :w';
  Result.BelowMinimum := IndicatorsScalar(Sql, AEstablishmentId, AWarehouseId, FilterWarehouse);

  // Sem estoque: saldo <= 0 entre os produtos rastreados (que têm política ativa).
  Sql := 'SELECT COUNT(*) FROM stock_balances b ' +
    'JOIN stock_warehouses w ON w.id = b.warehouse_id ' +
    'JOIN stock_policies pol ON pol.establishment_id = b.establishment_id ' +
    'AND pol.product_id = b.product_id AND pol.active = 1 ' +
    'WHERE b.establishment_id = :e AND w.active = 1 AND b.quantity_milli <= 0';
  if FilterWarehouse then Sql := Sql + ' AND b.warehouse_id = :w';
  Result.OutOfStock := IndicatorsScalar(Sql, AEstablishmentId, AWarehouseId, FilterWarehouse);

  // Valor do estoque: milésimos x centavos -> centavos, divisão inteira por 1000 (BIGINT).
  // Só saldos positivos; sem linhas, o SUM é NULL e o COALESCE devolve 0.
  Sql := 'SELECT COALESCE(SUM(b.quantity_milli * b.cost_cents) / 1000, 0) ' +
    'FROM stock_balances b ' +
    'WHERE b.establishment_id = :e AND b.quantity_milli > 0';
  if FilterWarehouse then Sql := Sql + ' AND b.warehouse_id = :w';
  Result.TotalValueCents := IndicatorsScalar(Sql, AEstablishmentId, AWarehouseId, FilterWarehouse);

  // Reconciliação: cada saldo deve ser igual à soma do razão do mesmo depósito/produto.
  // Divergência indica projeção corrompida; base consistente devolve 0.
  Sql := 'SELECT COUNT(*) FROM stock_balances b LEFT JOIN (' +
    'SELECT establishment_id, warehouse_id, product_id, SUM(quantity_milli) AS total_milli ' +
    'FROM stock_movements GROUP BY establishment_id, warehouse_id, product_id) m ' +
    'ON m.establishment_id = b.establishment_id AND m.warehouse_id = b.warehouse_id ' +
    'AND m.product_id = b.product_id ' +
    'WHERE b.establishment_id = :e AND b.quantity_milli <> COALESCE(m.total_milli, 0)';
  if FilterWarehouse then Sql := Sql + ' AND b.warehouse_id = :w';
  Result.ReconciliationMismatches :=
    IndicatorsScalar(Sql, AEstablishmentId, AWarehouseId, FilterWarehouse);
end;

function TStockRepository.ListMovements(const AEstablishmentId, AProductId, AWarehouseId,
  AKind: string; const ALimit: Integer): TArray<TStockMovement>;
var
  Q: TFDQuery;
  Item: TStockMovement;
  Sql: string;
begin
  Sql := 'SELECT ' + MovementColumns + MovementFrom + ' WHERE m.establishment_id = :e ';
  if AProductId <> '' then Sql := Sql + 'AND m.product_id = :p ';
  if AWarehouseId <> '' then Sql := Sql + 'AND m.warehouse_id = :w ';
  if AKind <> '' then Sql := Sql + 'AND m.kind = :kind ';
  Sql := Sql + 'ORDER BY m.occurred_at DESC, m.created_at DESC ROWS :limit';
  Q := NewQuery(Sql);
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    if AProductId <> '' then Q.ParamByName('p').AsString := AProductId;
    if AWarehouseId <> '' then Q.ParamByName('w').AsString := AWarehouseId;
    if AKind <> '' then Q.ParamByName('kind').AsString := AKind;
    Q.ParamByName('limit').AsInteger := ALimit;
    Q.Open;
    Result := nil;
    while not Q.Eof do
    begin
      ReadMovement(Q, Item);
      Result := Result + [Item];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TStockRepository.ReversalExists(const AEstablishmentId, AMovementId: string): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewQuery('SELECT 1 FROM stock_movements WHERE establishment_id = :e AND ' +
    'reverses_movement_id = :id');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('id').AsString := AMovementId;
    Q.Open;
    Result := not Q.Eof;
  finally
    Q.Free;
  end;
end;

// ---------------------------------------------------------------------------------------------
// ST04 — insumos da baixa de venda.
// ---------------------------------------------------------------------------------------------

function TStockRepository.DefaultWarehouseId(const AEstablishmentId: string): string;
var
  Q: TFDQuery;
begin
  Result := '';
  Q := NewQuery('SELECT id FROM stock_warehouses WHERE establishment_id = :e AND active = 1 ' +
    'ORDER BY is_default DESC, code ROWS 1');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.Open;
    if not Q.Eof then Result := LowerCase(Q.FieldByName('id').AsString);
  finally
    Q.Free;
  end;
end;

function TStockRepository.PolicyMode(const AEstablishmentId, AProductId: string): string;
var
  Q: TFDQuery;
begin
  Result := '';
  Q := NewQuery('SELECT mode FROM stock_policies WHERE establishment_id = :e AND ' +
    'product_id = :p AND active = 1');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('p').AsString := AProductId;
    Q.Open;
    if not Q.Eof then Result := LowerCase(Q.FieldByName('mode').AsString);
  finally
    Q.Free;
  end;
end;

function TStockRepository.ProductUnit(const ACompanyId, AProductId: string;
  out AUnitId: string): Boolean;
var
  Q: TFDQuery;
begin
  AUnitId := '';
  Q := NewQuery('SELECT unit_id FROM products WHERE id = :id AND company_id = :c AND active = 1');
  try
    Q.ParamByName('id').AsString := AProductId;
    Q.ParamByName('c').AsString := ACompanyId;
    Q.Open;
    Result := (not Q.Eof) and (not Q.FieldByName('unit_id').IsNull);
    if Result then AUnitId := LowerCase(Q.FieldByName('unit_id').AsString);
  finally
    Q.Free;
  end;
end;

// ---------------------------------------------------------------------------------------------
// ST05 — inventário/contagem.
// ---------------------------------------------------------------------------------------------

function TStockRepository.CountIdByKey(const AEstablishmentId, AKey: string): string;
var
  Q: TFDQuery;
begin
  Result := '';
  if AKey = '' then Exit;
  Q := NewQuery('SELECT id FROM stock_counts WHERE establishment_id = :e AND idempotency_key = :k');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('k').AsString := AKey;
    Q.Open;
    if not Q.Eof then Result := Q.FieldByName('id').AsString;
  finally
    Q.Free;
  end;
end;

procedure TStockRepository.InsertCount(const ACount: TStockCount; const ACompanyId,
  AEstablishmentId, AWarehouseId, AIdempotencyKey, AActorId: string);
var
  Q: TFDQuery;
begin
  Q := NewQuery('INSERT INTO stock_counts (id, company_id, establishment_id, warehouse_id, ' +
    'notes, status, idempotency_key, confirmed_at, actor_id) VALUES (:id, :c, :e, :w, :notes, ' +
    '''confirmed'', :key, :at, :actor)');
  try
    Q.ParamByName('id').AsString := ACount.Id;
    Q.ParamByName('c').AsString := ACompanyId;
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('w').AsString := AWarehouseId;
    Q.ParamByName('notes').Value := Nullable(ACount.Notes);
    Q.ParamByName('key').Value := Nullable(AIdempotencyKey);
    Q.ParamByName('at').AsString := ACount.ConfirmedAt;
    Q.ParamByName('actor').Value := Nullable(AActorId);
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

procedure TStockRepository.InsertCountLine(const ACompanyId, AEstablishmentId, ACountId: string;
  const ALine: TStockCountLine);
var
  Q: TFDQuery;
begin
  Q := NewQuery('INSERT INTO stock_count_lines (id, company_id, establishment_id, count_id, ' +
    'product_id, balance_milli, counted_milli, difference_milli, movement_id) ' +
    'VALUES (:id, :c, :e, :count, :p, :balance, :counted, :diff, :movement)');
  try
    Q.ParamByName('id').AsString := NewId;
    Q.ParamByName('c').AsString := ACompanyId;
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('count').AsString := ACountId;
    Q.ParamByName('p').AsString := ALine.ProductId;
    Q.ParamByName('balance').AsLargeInt := ALine.BalanceMilli;
    Q.ParamByName('counted').AsLargeInt := ALine.CountedMilli;
    Q.ParamByName('diff').AsLargeInt := ALine.DifferenceMilli;
    Q.ParamByName('movement').Value := Nullable(ALine.MovementId);
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

function TStockRepository.LoadCount(const AEstablishmentId, AId: string;
  out ACount: TStockCount): Boolean;
var
  Q: TFDQuery;
  Line: TStockCountLine;
begin
  ACount := Default(TStockCount);
  Q := NewQuery('SELECT id, warehouse_id, notes, confirmed_at FROM stock_counts ' +
    'WHERE establishment_id = :e AND id = :id');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('id').AsString := AId;
    Q.Open;
    Result := not Q.Eof;
    if not Result then Exit;
    ACount.Id := Q.FieldByName('id').AsString;
    ACount.WarehouseId := Q.FieldByName('warehouse_id').AsString;
    ACount.Notes := Q.FieldByName('notes').AsString;
    ACount.ConfirmedAt := Q.FieldByName('confirmed_at').AsString;
  finally
    Q.Free;
  end;

  Q := NewQuery('SELECT l.product_id, p.code AS product_code, p.description, l.balance_milli, ' +
    'l.counted_milli, l.difference_milli, l.movement_id FROM stock_count_lines l ' +
    'JOIN products p ON p.id = l.product_id WHERE l.count_id = :id ORDER BY l.created_at');
  try
    Q.ParamByName('id').AsString := AId;
    Q.Open;
    while not Q.Eof do
    begin
      Line := Default(TStockCountLine);
      Line.ProductId := Q.FieldByName('product_id').AsString;
      Line.ProductCode := Q.FieldByName('product_code').AsString;
      Line.ProductDescription := Q.FieldByName('description').AsString;
      Line.BalanceMilli := Q.FieldByName('balance_milli').AsLargeInt;
      Line.CountedMilli := Q.FieldByName('counted_milli').AsLargeInt;
      Line.DifferenceMilli := Q.FieldByName('difference_milli').AsLargeInt;
      Line.MovementId := Q.FieldByName('movement_id').AsString;
      ACount.Lines := ACount.Lines + [Line];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TStockRepository.ListCounts(const AEstablishmentId: string;
  const ALimit: Integer): TArray<TStockCount>;
var
  Q: TFDQuery;
  Ids: TArray<string>;
  Item: TStockCount;
  I: Integer;
begin
  Result := nil;
  Q := NewQuery('SELECT id FROM stock_counts WHERE establishment_id = :e ' +
    'ORDER BY confirmed_at DESC, created_at DESC ROWS :limit');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('limit').AsInteger := ALimit;
    Q.Open;
    while not Q.Eof do
    begin
      Ids := Ids + [Q.FieldByName('id').AsString];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
  for I := 0 to High(Ids) do
    if LoadCount(AEstablishmentId, Ids[I], Item) then
      Result := Result + [Item];
end;

// ---------------------------------------------------------------------------------------------
// ST07 — fichas e produção.
// ---------------------------------------------------------------------------------------------

function TStockRepository.LoadRecipeByProduct(const AEstablishmentId, AProductId: string;
  out ALines: TArray<TStockRecipeLine>; out AYieldMilli: Int64): Boolean;
var
  Q: TFDQuery;
  RecipeId: string;
  Line: TStockRecipeLine;
begin
  ALines := nil;
  AYieldMilli := 0;
  RecipeId := '';
  Q := NewQuery('SELECT id, yield_milli FROM stock_recipes WHERE establishment_id = :e AND ' +
    'product_id = :p AND active = 1');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('p').AsString := AProductId;
    Q.Open;
    Result := not Q.Eof;
    if not Result then Exit;
    RecipeId := Q.FieldByName('id').AsString;
    AYieldMilli := Q.FieldByName('yield_milli').AsLargeInt;
  finally
    Q.Free;
  end;

  Q := NewQuery('SELECT component_product_id, quantity_milli, loss_milli FROM stock_recipe_lines ' +
    'WHERE recipe_id = :id AND active = 1 ORDER BY created_at');
  try
    Q.ParamByName('id').AsString := RecipeId;
    Q.Open;
    while not Q.Eof do
    begin
      Line := Default(TStockRecipeLine);
      Line.ComponentProductId := LowerCase(Q.FieldByName('component_product_id').AsString);
      Line.QuantityMilli := Q.FieldByName('quantity_milli').AsLargeInt;
      Line.LossMilli := Q.FieldByName('loss_milli').AsLargeInt;
      ALines := ALines + [Line];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TStockRepository.LoadRecipeById(const AEstablishmentId, ARecipeId: string;
  out AProductId: string; out ALines: TArray<TStockRecipeLine>;
  out AYieldMilli: Int64): Boolean;
var
  Q: TFDQuery;
  RecipeId: string;
  Line: TStockRecipeLine;
begin
  AProductId := '';
  ALines := nil;
  AYieldMilli := 0;
  RecipeId := '';
  Q := NewQuery('SELECT id, product_id, yield_milli FROM stock_recipes ' +
    'WHERE establishment_id = :e AND id = :id AND active = 1');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('id').AsString := ARecipeId;
    Q.Open;
    Result := not Q.Eof;
    if not Result then Exit;
    RecipeId := Q.FieldByName('id').AsString;
    AProductId := LowerCase(Q.FieldByName('product_id').AsString);
    AYieldMilli := Q.FieldByName('yield_milli').AsLargeInt;
  finally
    Q.Free;
  end;

  Q := NewQuery('SELECT component_product_id, quantity_milli, loss_milli FROM stock_recipe_lines ' +
    'WHERE recipe_id = :id AND active = 1 ORDER BY created_at');
  try
    Q.ParamByName('id').AsString := RecipeId;
    Q.Open;
    while not Q.Eof do
    begin
      Line := Default(TStockRecipeLine);
      Line.ComponentProductId := LowerCase(Q.FieldByName('component_product_id').AsString);
      Line.QuantityMilli := Q.FieldByName('quantity_milli').AsLargeInt;
      Line.LossMilli := Q.FieldByName('loss_milli').AsLargeInt;
      ALines := ALines + [Line];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

function TStockRepository.ProductionIdByKey(const AEstablishmentId, AKey: string): string;
var
  Q: TFDQuery;
begin
  Result := '';
  if AKey = '' then Exit;
  Q := NewQuery('SELECT id FROM stock_productions WHERE establishment_id = :e AND idempotency_key = :k');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('k').AsString := AKey;
    Q.Open;
    if not Q.Eof then Result := Q.FieldByName('id').AsString;
  finally
    Q.Free;
  end;
end;

procedure TStockRepository.InsertProduction(const AProduction: TStockProduction; const ACompanyId,
  AEstablishmentId, AWarehouseId, AIdempotencyKey, AActorId: string);
var
  Q: TFDQuery;
begin
  Q := NewQuery('INSERT INTO stock_productions (id, company_id, establishment_id, warehouse_id, ' +
    'product_id, quantity_milli, unit_cost_cents, notes, status, idempotency_key, produced_at, ' +
    'actor_id) VALUES (:id, :c, :e, :w, :p, :qty, :cost, :notes, ''confirmed'', :key, :at, :actor)');
  try
    Q.ParamByName('id').AsString := AProduction.Id;
    Q.ParamByName('c').AsString := ACompanyId;
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('w').AsString := AWarehouseId;
    Q.ParamByName('p').AsString := AProduction.ProductId;
    Q.ParamByName('qty').AsLargeInt := AProduction.QuantityMilli;
    Q.ParamByName('cost').AsLargeInt := AProduction.UnitCostCents;
    Q.ParamByName('notes').Value := Nullable(AProduction.Notes);
    Q.ParamByName('key').Value := Nullable(AIdempotencyKey);
    Q.ParamByName('at').AsString := AProduction.ProducedAt;
    Q.ParamByName('actor').Value := Nullable(AActorId);
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

procedure TStockRepository.InsertProductionLine(const ACompanyId, AEstablishmentId,
  AProductionId: string; const ALine: TStockProductionLine);
var
  Q: TFDQuery;
begin
  Q := NewQuery('INSERT INTO stock_production_lines (id, company_id, establishment_id, ' +
    'production_id, component_product_id, quantity_milli, unit_cost_cents, movement_out_id) ' +
    'VALUES (:id, :c, :e, :production, :p, :qty, :cost, :movement)');
  try
    Q.ParamByName('id').AsString := NewId;
    Q.ParamByName('c').AsString := ACompanyId;
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('production').AsString := AProductionId;
    Q.ParamByName('p').AsString := ALine.ComponentProductId;
    Q.ParamByName('qty').AsLargeInt := ALine.QuantityMilli;
    Q.ParamByName('cost').AsLargeInt := ALine.UnitCostCents;
    Q.ParamByName('movement').Value := Nullable(ALine.MovementOutId);
    Q.ExecSQL;
  finally
    Q.Free;
  end;
end;

function TStockRepository.LoadProduction(const AEstablishmentId, AId: string;
  out AProduction: TStockProduction): Boolean;
var
  Q: TFDQuery;
  Line: TStockProductionLine;
begin
  AProduction := Default(TStockProduction);
  Q := NewQuery('SELECT id, warehouse_id, product_id, quantity_milli, unit_cost_cents, notes, ' +
    'produced_at FROM stock_productions WHERE establishment_id = :e AND id = :id');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('id').AsString := AId;
    Q.Open;
    Result := not Q.Eof;
    if not Result then Exit;
    AProduction.Id := Q.FieldByName('id').AsString;
    AProduction.WarehouseId := Q.FieldByName('warehouse_id').AsString;
    AProduction.ProductId := Q.FieldByName('product_id').AsString;
    AProduction.QuantityMilli := Q.FieldByName('quantity_milli').AsLargeInt;
    AProduction.UnitCostCents := Q.FieldByName('unit_cost_cents').AsLargeInt;
    AProduction.Notes := Q.FieldByName('notes').AsString;
    AProduction.ProducedAt := Q.FieldByName('produced_at').AsString;
  finally
    Q.Free;
  end;

  Q := NewQuery('SELECT l.component_product_id, p.code AS product_code, p.description, ' +
    'l.quantity_milli, l.unit_cost_cents, l.movement_out_id FROM stock_production_lines l ' +
    'JOIN products p ON p.id = l.component_product_id WHERE l.production_id = :id ' +
    'ORDER BY l.created_at');
  try
    Q.ParamByName('id').AsString := AId;
    Q.Open;
    while not Q.Eof do
    begin
      Line := Default(TStockProductionLine);
      Line.ComponentProductId := Q.FieldByName('component_product_id').AsString;
      Line.ComponentCode := Q.FieldByName('product_code').AsString;
      Line.ComponentDescription := Q.FieldByName('description').AsString;
      Line.QuantityMilli := Q.FieldByName('quantity_milli').AsLargeInt;
      Line.UnitCostCents := Q.FieldByName('unit_cost_cents').AsLargeInt;
      Line.MovementOutId := Q.FieldByName('movement_out_id').AsString;
      AProduction.Lines := AProduction.Lines + [Line];
      Q.Next;
    end;
  finally
    Q.Free;
  end;

  // Código/descrição do produto acabado não são persistidos como snapshot; resolve no cadastro.
  Q := NewQuery('SELECT code, description FROM products WHERE id = :id');
  try
    Q.ParamByName('id').AsString := AProduction.ProductId;
    Q.Open;
    if not Q.Eof then
    begin
      AProduction.ProductCode := Q.FieldByName('code').AsString;
      AProduction.ProductDescription := Q.FieldByName('description').AsString;
    end;
  finally
    Q.Free;
  end;
end;

function TStockRepository.ListProductions(const AEstablishmentId: string;
  const ALimit: Integer): TArray<TStockProduction>;
var
  Q: TFDQuery;
  Headers: TArray<TStockProduction>;
  Item, Production: TStockProduction;
  Line: TStockProductionLine;
  I: Integer;
begin
  Result := nil;
  Headers := nil;
  Q := NewQuery('SELECT p.id, p.warehouse_id, p.product_id, pr.code AS product_code, ' +
    'pr.description AS product_description, p.quantity_milli, p.unit_cost_cents, p.notes, ' +
    'p.produced_at FROM stock_productions p JOIN products pr ON pr.id = p.product_id ' +
    'WHERE p.establishment_id = :e ORDER BY p.produced_at DESC, p.created_at DESC ROWS :limit');
  try
    Q.ParamByName('e').AsString := AEstablishmentId;
    Q.ParamByName('limit').AsInteger := ALimit;
    Q.Open;
    while not Q.Eof do
    begin
      Item := Default(TStockProduction);
      Item.Id := Q.FieldByName('id').AsString;
      Item.WarehouseId := Q.FieldByName('warehouse_id').AsString;
      Item.ProductId := Q.FieldByName('product_id').AsString;
      Item.ProductCode := Q.FieldByName('product_code').AsString;
      Item.ProductDescription := Q.FieldByName('product_description').AsString;
      Item.QuantityMilli := Q.FieldByName('quantity_milli').AsLargeInt;
      Item.UnitCostCents := Q.FieldByName('unit_cost_cents').AsLargeInt;
      Item.Notes := Q.FieldByName('notes').AsString;
      Item.ProducedAt := Q.FieldByName('produced_at').AsString;
      Headers := Headers + [Item];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
  for I := 0 to High(Headers) do
  begin
    Production := Headers[I];
    Q := NewQuery('SELECT l.component_product_id, pr.code AS product_code, pr.description, ' +
      'l.quantity_milli, l.unit_cost_cents, l.movement_out_id FROM stock_production_lines l ' +
      'JOIN products pr ON pr.id = l.component_product_id WHERE l.production_id = :id ' +
      'ORDER BY l.created_at');
    try
      Q.ParamByName('id').AsString := Production.Id;
      Q.Open;
      while not Q.Eof do
      begin
        Line := Default(TStockProductionLine);
        Line.ComponentProductId := Q.FieldByName('component_product_id').AsString;
        Line.ComponentCode := Q.FieldByName('product_code').AsString;
        Line.ComponentDescription := Q.FieldByName('description').AsString;
        Line.QuantityMilli := Q.FieldByName('quantity_milli').AsLargeInt;
        Line.UnitCostCents := Q.FieldByName('unit_cost_cents').AsLargeInt;
        Line.MovementOutId := Q.FieldByName('movement_out_id').AsString;
        Production.Lines := Production.Lines + [Line];
        Q.Next;
      end;
    finally
      Q.Free;
    end;
    Result := Result + [Production];
  end;
end;

end.
