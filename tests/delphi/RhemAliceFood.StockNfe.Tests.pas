unit RhemAliceFood.StockNfe.Tests;

// Testes da importação de NF-e (ST03): leitura segura do XML, conversão inteira de
// quantidade/custo, rejeição de XML inválido/produto desconhecido, duplicidade fiscal e
// idempotência pelo mesmo caminho de gravação da entrada manual.

interface

uses
  DUnitX.TestFramework;

type
  {$M+}
  [TestFixture]
  TStockNfeTests = class
  published
    [Test] procedure ParsesSupplierDocumentNumberAndItems;
    [Test] procedure ConvertsQuantitiesAndCostsToScaledIntegers;
    [Test] procedure RejectsMalformedXml;
    [Test] procedure RejectsXmlWithExternalEntities;
    [Test] procedure RejectsUnknownProduct;
    [Test] procedure RepeatedIdempotencyKeyReturnsTheSameReceipt;
    [Test] procedure RejectsDuplicateNfeKey;
  end;
  {$M-}

implementation

uses
  RhemAliceFood.Application.Core.Access,
  RhemAliceFood.Application.Core.Errors,
  System.SysUtils,
  RhemAliceFood.Domain.Rules.Nfe,
  RhemAliceFood.Domain.Rules.Stock,
  RhemAliceFood.Domain.Exceptions,
  RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Services.Security,
  RhemAliceFood.Application.Services.Records,
  RhemAliceFood.Application.Services.Stock;

const
  CompanyId = '11111111-1111-1111-1111-111111111111';
  EstablishmentId = '22222222-2222-2222-2222-222222222222';
  UserId = '33333333-3333-3333-3333-333333333333';
  ProductId = '44444444-4444-4444-4444-444444444444';
  UnitId = '55555555-5555-5555-5555-555555555555';
  WarehouseId = '66666666-6666-6666-6666-666666666666';
  AccessKey = '35240612345678000190550010000001231000001234';

  ValidNfe =
    '<nfeProc xmlns="http://www.portalfiscal.inf.br/nfe" versao="4.00">' +
    '<NFe><infNFe Id="NFe35240612345678000190550010000001231000001234" versao="4.00">' +
    '<ide><nNF>123</nNF></ide>' +
    '<emit><CNPJ>12345678000190</CNPJ><xNome>Distribuidora Teste</xNome></emit>' +
    '<det nItem="1"><prod><cProd>AGUA01</cProd><cEAN>7891234567890</cEAN>' +
    '<xProd>Agua Mineral 500ml</xProd><uCom>UN</uCom><qCom>10.0000</qCom>' +
    '<vUnCom>3.50</vUnCom></prod></det>' +
    '</infNFe></NFe></nfeProc>';

type
  TFakeUnitOfWork = class(TInterfacedObject, IUnitOfWork)
  public
    procedure BeginTransaction;
    procedure Commit;
    procedure Rollback;
    function IsActive: Boolean;
  end;

  TFakeStockRepository = class(TInterfacedObject, IStockRepository)
  public
    ProductFound: Boolean;
    Receipts: TArray<TStockReceipt>;
    ReceiptKeys, ReceiptNfeKeys: TArray<string>;
    InsertReceiptCount: Integer;
    constructor Create;
    function ResolveProduct(const ACompanyId, AProductId: string; out ACode, ADescription: string): Boolean;
    function ResolveProductByCode(const ACompanyId, ACode, AEan: string;
      out AProductId, AUnitId, AProductCode, ADescription: string): Boolean;
    function ResolveUnitByCode(const ACompanyId, ACode: string; out AUnitId: string): Boolean;
    function UnitExists(const ACompanyId, AUnitId: string): Boolean;
    function WarehouseExists(const AEstablishmentId, AWarehouseId: string): Boolean;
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
    function ListBalances(const AEstablishmentId, AWarehouseId, ASearch: string;
      const ABelowMinimum: Boolean; const ALimit: Integer): TArray<TStockBalance>;
    function Indicators(const AEstablishmentId, AWarehouseId: string): TStockIndicators;
    function ListMovements(const AEstablishmentId, AProductId, AWarehouseId, AKind: string;
      const ALimit: Integer): TArray<TStockMovement>;
    function ReversalExists(const AEstablishmentId, AMovementId: string): Boolean;
    // Métodos de ST04/ST05/ST07 não exercitados pelos testes de NF-e.
    function DefaultWarehouseId(const AEstablishmentId: string): string;
    function PolicyMode(const AEstablishmentId, AProductId: string): string;
    function ProductUnit(const ACompanyId, AProductId: string; out AUnitId: string): Boolean;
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
  end;

function TestContext: TAccessContext;
begin
  Result := Default(TAccessContext);
  Result.Permission := 'stock.receive';
  Result.Scope.CompanyId := CompanyId;
  Result.Scope.EstablishmentId := EstablishmentId;
  Result.Identity.UserId := UserId;
end;

function NewService(const ARepository: IStockRepository): TStockService;
var
  Work: IUnitOfWork;
begin
  Work := TFakeUnitOfWork.Create;
  Result := TStockService.Create(Work, ARepository, nil, nil, nil);
end;

{ TFakeUnitOfWork }

procedure TFakeUnitOfWork.BeginTransaction;
begin
end;

procedure TFakeUnitOfWork.Commit;
begin
end;

procedure TFakeUnitOfWork.Rollback;
begin
end;

function TFakeUnitOfWork.IsActive: Boolean;
begin
  Result := False;
end;

{ TFakeStockRepository }

constructor TFakeStockRepository.Create;
begin
  inherited Create;
  ProductFound := True;
end;

function TFakeStockRepository.ResolveProduct(const ACompanyId, AProductId: string;
  out ACode, ADescription: string): Boolean;
begin
  ACode := 'AGUA01';
  ADescription := 'Agua Mineral 500ml';
  Result := SameText(AProductId, ProductId);
end;

function TFakeStockRepository.ResolveProductByCode(const ACompanyId, ACode, AEan: string;
  out AProductId, AUnitId, AProductCode, ADescription: string): Boolean;
begin
  AProductId := '';
  AUnitId := '';
  AProductCode := '';
  ADescription := '';
  Result := ProductFound and (SameText(ACode, 'AGUA01') or SameText(AEan, '7891234567890'));
  if Result then
  begin
    AProductId := ProductId;
    AUnitId := UnitId;
    AProductCode := 'AGUA01';
    ADescription := 'Agua Mineral 500ml';
  end;
end;

function TFakeStockRepository.ResolveUnitByCode(const ACompanyId, ACode: string;
  out AUnitId: string): Boolean;
begin
  AUnitId := '';
  Result := SameText(ACode, 'UN');
  if Result then AUnitId := UnitId;
end;

function TFakeStockRepository.UnitExists(const ACompanyId, AUnitId: string): Boolean;
begin
  Result := True;
end;

function TFakeStockRepository.WarehouseExists(const AEstablishmentId, AWarehouseId: string): Boolean;
begin
  Result := SameText(AWarehouseId, WarehouseId);
end;

function TFakeStockRepository.ConversionFactor(const AEstablishmentId, AProductId,
  AUnitId: string): Int64;
begin
  Result := 1000;
end;

function TFakeStockRepository.AllowNegative(const AEstablishmentId, AProductId: string): Boolean;
begin
  Result := False;
end;

procedure TFakeStockRepository.LockBalance(const ACompanyId, AEstablishmentId, AWarehouseId,
  AProductId: string; out ABalanceId: string; out AQuantity, AReserved, ACost: Int64;
  out AVersion: Integer);
begin
  ABalanceId := '77777777-7777-7777-7777-777777777777';
  AQuantity := 0;
  AReserved := 0;
  ACost := 0;
  AVersion := 1;
end;

procedure TFakeStockRepository.UpdateBalance(const ABalanceId: string;
  const AExpectedVersion: Integer; const AQuantity, AReserved, ACost: Int64);
begin
end;

procedure TFakeStockRepository.AddMovement(const AMovement: TStockMovement);
begin
end;

function TFakeStockRepository.FindMovement(const AEstablishmentId, AId: string;
  out AMovement: TStockMovement): Boolean;
begin
  AMovement := Default(TStockMovement);
  Result := False;
end;

function TFakeStockRepository.MovementIdByKey(const AEstablishmentId, AKey: string): string;
begin
  Result := '';
end;

function TFakeStockRepository.ReceiptIdByKey(const AEstablishmentId, AKey: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(ReceiptKeys) do
    if ReceiptKeys[I] = AKey then Exit(Receipts[I].Id);
end;

function TFakeStockRepository.ReceiptIdByNfeKey(const AEstablishmentId, AKey: string): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to High(ReceiptNfeKeys) do
    if ReceiptNfeKeys[I] = AKey then Exit(Receipts[I].Id);
end;

function TFakeStockRepository.LoadReceipt(const AEstablishmentId, AId: string;
  out AReceipt: TStockReceipt): Boolean;
var
  I: Integer;
begin
  AReceipt := Default(TStockReceipt);
  for I := 0 to High(Receipts) do
    if SameText(Receipts[I].Id, AId) then
    begin
      AReceipt := Receipts[I];
      Exit(True);
    end;
  Result := False;
end;

procedure TFakeStockRepository.InsertReceipt(const AReceipt: TStockReceipt; const ACompanyId,
  AEstablishmentId, AWarehouseId, AIdempotencyKey, AActorId, AAt: string);
begin
  Inc(InsertReceiptCount);
  Receipts := Receipts + [AReceipt];
  ReceiptKeys := ReceiptKeys + [AIdempotencyKey];
  ReceiptNfeKeys := ReceiptNfeKeys + [AReceipt.NfeKey];
end;

procedure TFakeStockRepository.InsertReceiptLine(const AEstablishmentId, ACompanyId,
  AReceiptId: string; const ALine: TStockReceiptLine);
begin
end;

function TFakeStockRepository.TransferIdByKey(const AEstablishmentId, AKey: string): string;
begin
  Result := '';
end;

function TFakeStockRepository.LoadTransfer(const AEstablishmentId, AId: string;
  out ATransfer: TStockTransfer): Boolean;
begin
  ATransfer := Default(TStockTransfer);
  Result := False;
end;

procedure TFakeStockRepository.InsertTransfer(const ATransfer: TStockTransfer; const ACompanyId,
  AEstablishmentId, AIdempotencyKey, AActorId: string);
begin
end;

procedure TFakeStockRepository.InsertTransferLine(const ACompanyId, AEstablishmentId,
  ATransferId: string; const ALine: TStockTransferLine);
begin
end;

function TFakeStockRepository.ListBalances(const AEstablishmentId, AWarehouseId, ASearch: string;
  const ABelowMinimum: Boolean; const ALimit: Integer): TArray<TStockBalance>;
begin
  Result := nil;
end;

function TFakeStockRepository.Indicators(const AEstablishmentId,
  AWarehouseId: string): TStockIndicators;
begin
  Result := Default(TStockIndicators);
end;

function TFakeStockRepository.ListMovements(const AEstablishmentId, AProductId, AWarehouseId,
  AKind: string; const ALimit: Integer): TArray<TStockMovement>;
begin
  Result := nil;
end;

function TFakeStockRepository.ReversalExists(const AEstablishmentId, AMovementId: string): Boolean;
begin
  Result := False;
end;

function TFakeStockRepository.DefaultWarehouseId(const AEstablishmentId: string): string;
begin
  Result := '';
end;

function TFakeStockRepository.PolicyMode(const AEstablishmentId, AProductId: string): string;
begin
  Result := '';
end;

function TFakeStockRepository.ProductUnit(const ACompanyId, AProductId: string;
  out AUnitId: string): Boolean;
begin
  AUnitId := '';
  Result := False;
end;

function TFakeStockRepository.LoadRecipeByProduct(const AEstablishmentId, AProductId: string;
  out ALines: TArray<TStockRecipeLine>; out AYieldMilli: Int64): Boolean;
begin
  ALines := nil;
  AYieldMilli := 0;
  Result := False;
end;

function TFakeStockRepository.LoadRecipeById(const AEstablishmentId, ARecipeId: string;
  out AProductId: string; out ALines: TArray<TStockRecipeLine>;
  out AYieldMilli: Int64): Boolean;
begin
  AProductId := '';
  ALines := nil;
  AYieldMilli := 0;
  Result := False;
end;

function TFakeStockRepository.CountIdByKey(const AEstablishmentId, AKey: string): string;
begin
  Result := '';
end;

function TFakeStockRepository.LoadCount(const AEstablishmentId, AId: string;
  out ACount: TStockCount): Boolean;
begin
  ACount := Default(TStockCount);
  Result := False;
end;

procedure TFakeStockRepository.InsertCount(const ACount: TStockCount; const ACompanyId,
  AEstablishmentId, AWarehouseId, AIdempotencyKey, AActorId: string);
begin
end;

procedure TFakeStockRepository.InsertCountLine(const ACompanyId, AEstablishmentId,
  ACountId: string; const ALine: TStockCountLine);
begin
end;

function TFakeStockRepository.ListCounts(const AEstablishmentId: string;
  const ALimit: Integer): TArray<TStockCount>;
begin
  Result := nil;
end;

function TFakeStockRepository.ListProductions(const AEstablishmentId: string;
  const ALimit: Integer): TArray<TStockProduction>;
begin
  Result := nil;
end;

function TFakeStockRepository.ProductionIdByKey(const AEstablishmentId, AKey: string): string;
begin
  Result := '';
end;

function TFakeStockRepository.LoadProduction(const AEstablishmentId, AId: string;
  out AProduction: TStockProduction): Boolean;
begin
  AProduction := Default(TStockProduction);
  Result := False;
end;

procedure TFakeStockRepository.InsertProduction(const AProduction: TStockProduction;
  const ACompanyId, AEstablishmentId, AWarehouseId, AIdempotencyKey, AActorId: string);
begin
end;

procedure TFakeStockRepository.InsertProductionLine(const ACompanyId, AEstablishmentId,
  AProductionId: string; const ALine: TStockProductionLine);
begin
end;

{ TStockNfeTests }

procedure TStockNfeTests.ParsesSupplierDocumentNumberAndItems;
var
  Nfe: TNfeDocument;
begin
  Nfe := TNfeXml.Parse(ValidNfe);
  Assert.AreEqual(AccessKey, Nfe.AccessKey);
  Assert.AreEqual('123', Nfe.Number);
  Assert.AreEqual('Distribuidora Teste', Nfe.SupplierName);
  Assert.AreEqual('12345678000190', Nfe.SupplierDocument);
  Assert.AreEqual(1, Length(Nfe.Items));
  Assert.AreEqual('AGUA01', Nfe.Items[0].ProductCode);
  Assert.AreEqual('7891234567890', Nfe.Items[0].Ean);
  Assert.AreEqual('UN', Nfe.Items[0].UnitCode);
  Assert.AreEqual(Int64(10000), Nfe.Items[0].QuantityMilli);
  Assert.AreEqual(Int64(350), Nfe.Items[0].UnitCostCents);
end;

procedure TStockNfeTests.ConvertsQuantitiesAndCostsToScaledIntegers;
begin
  Assert.AreEqual(Int64(10000), TNfeXml.QuantityMilliFromText('10.0000'));
  Assert.AreEqual(Int64(350), TNfeXml.UnitCostCentsFromText('3.50'));
  Assert.AreEqual(Int64(350), TNfeXml.ScaleDecimal('3,50', 2));
  Assert.AreEqual(Int64(500), TNfeXml.ScaleDecimal('0.5', 3));
  // Arredonda o algarismo seguinte para cima, sem ponto flutuante.
  Assert.AreEqual(Int64(101), TNfeXml.ScaleDecimal('1.005', 2));
end;

procedure TStockNfeTests.RejectsMalformedXml;
begin
  Assert.WillRaise(
    procedure
    begin
      TNfeXml.Parse('<NFe><infNFe Id="NFe123"');
    end, ENfeParseError);
end;

procedure TStockNfeTests.RejectsXmlWithExternalEntities;
begin
  Assert.WillRaise(
    procedure
    begin
      TNfeXml.Parse('<!DOCTYPE foo [<!ENTITY xxe SYSTEM "file:///etc/passwd">]><foo/>');
    end, ENfeParseError);
end;

procedure TStockNfeTests.RejectsUnknownProduct;
var
  Repository: TFakeStockRepository;
  Service: TStockService;
  Context: TAccessContext;
begin
  Repository := TFakeStockRepository.Create;
  Service := NewService(Repository);
  try
    Repository.ProductFound := False;
    Context := TestContext;
    Assert.WillRaise(
      procedure
      begin
        Service.ImportNfeWithin(Context, WarehouseId, ValidNfe, 'key-unknown');
      end, EDomainValidation);
    Assert.AreEqual(0, Repository.InsertReceiptCount);
  finally
    Service.Free;
  end;
end;

procedure TStockNfeTests.RepeatedIdempotencyKeyReturnsTheSameReceipt;
var
  Repository: TFakeStockRepository;
  Service: TStockService;
  Context: TAccessContext;
  First, Second: TStockReceipt;
begin
  Repository := TFakeStockRepository.Create;
  Service := NewService(Repository);
  try
    Context := TestContext;
    First := Service.ImportNfeWithin(Context, WarehouseId, ValidNfe, 'key-repeat');
    Second := Service.ImportNfeWithin(Context, WarehouseId, ValidNfe, 'key-repeat');
    Assert.AreEqual(First.Id, Second.Id);
    Assert.AreEqual(AccessKey, First.NfeKey);
    Assert.AreEqual(Int64(3500), First.TotalCents);
    Assert.AreEqual(1, Repository.InsertReceiptCount);
  finally
    Service.Free;
  end;
end;

procedure TStockNfeTests.RejectsDuplicateNfeKey;
var
  Repository: TFakeStockRepository;
  Service: TStockService;
  Context: TAccessContext;
begin
  Repository := TFakeStockRepository.Create;
  Service := NewService(Repository);
  try
    Context := TestContext;
    Service.ImportNfeWithin(Context, WarehouseId, ValidNfe, 'key-first');
    Assert.WillRaise(
      procedure
      begin
        // Mesmo XML/chave de acesso, outra chave de idempotência: rejeita a duplicidade fiscal.
        Service.ImportNfeWithin(Context, WarehouseId, ValidNfe, 'key-second');
      end, ERecordConflict);
    Assert.AreEqual(1, Repository.InsertReceiptCount);
  finally
    Service.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TStockNfeTests);

end.
