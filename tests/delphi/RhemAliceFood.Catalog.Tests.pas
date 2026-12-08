unit RhemAliceFood.Catalog.Tests;

// Catálogo: regras de campo das entidades e serviço de preço com fakes.

interface

uses
  DUnitX.TestFramework, RhemAliceFood.Application.Core.Service, RhemAliceFood.Application.Core.Dto,
  RhemAliceFood.Domain.Catalog.Entities, RhemAliceFood.Application.Catalog.Services, RhemAliceFood.RegistryFakes;

type
  {$M+}
  [TestFixture]
  TCatalogTests = class
  published
    [Test] procedure PriceRulesAreEnforced;
    [Test] procedure PriceInstantsAreNormalized;
    [Test] procedure CodesRejectSpacesAndControls;
    [Test] procedure OptionGroupLimitsAreCoherent;
    [Test] procedure CreatePriceChecksTheProduct;
  end;
  {$M-}

implementation

uses
  System.SysUtils, RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Core.Exceptions;

const
  Product = '33333333-3333-4333-8333-333333333333';
  Caller: TCaller = (Token: 't'; RequestId: 'r'; Origin: 'o');

function ValidPrice: TPriceData;
begin
  Result := Default(TPriceData);
  Result.ProductId := Product;
  Result.Channel := 'salon';
  Result.ValidFrom := '2026-01-01T00:00:00Z';
  Result.AmountCents := 99999999999;
end;

// Define valida o record; a entidade avulsa é liberada pelo teste.
procedure DefinePrice(const AData: TPriceData);
var
  Price: TPrice;
begin
  Price := TPrice.Create;
  try
    Price.Define(FakeCompany, FakeEstablishment, AData, True);
  finally
    Price.Free;
  end;
end;

procedure TCatalogTests.PriceRulesAreEnforced;
var
  Data: TPriceData;
begin
  DefinePrice(ValidPrice);
  Data := ValidPrice;
  Data.AmountCents := -1;
  Assert.WillRaise(procedure begin DefinePrice(Data); end, EDomainValidation);
  Data := ValidPrice;
  Data.AmountCents := 100000000000;
  Assert.WillRaise(procedure begin DefinePrice(Data); end, EDomainValidation);
  Data := ValidPrice;
  Data.ValidUntil := Data.ValidFrom;
  Assert.WillRaise(procedure begin DefinePrice(Data); end, EDomainValidation);
  Data := ValidPrice;
  Data.Channel := 'pickup';
  Assert.WillRaise(procedure begin DefinePrice(Data); end, EDomainValidation);
  Data := ValidPrice;
  Data.ValidFrom := 'ontem';
  Assert.WillRaiseWithMessage(procedure begin DefinePrice(Data); end, EDomainValidation, 'invalid_field:valid_from');
end;

procedure TCatalogTests.PriceInstantsAreNormalized;
var
  Price: TPrice;
  Data: TPriceData;
begin
  Data := ValidPrice;
  Data.ValidFrom := '2026-01-01T03:00:00+03:00';
  Price := TPrice.Create;
  try
    Price.Define(FakeCompany, FakeEstablishment, Data, True);
    Assert.AreEqual('2026-01-01T00:00:00Z', Price.Data.ValidFrom);
  finally
    Price.Free;
  end;
end;

procedure TCatalogTests.CodesRejectSpacesAndControls;
var
  Data: TUnitOfMeasureData;
  Measure: TUnitOfMeasure;
begin
  Measure := TUnitOfMeasure.Create;
  try
    Data.Code := 'K G';
    Data.Description := 'Quilo';
    Assert.WillRaise(procedure begin Measure.Define(FakeCompany, '', Data, True); end, EDomainValidation);
    Data.Code := 'KG';
    Data.Description := 'A'#10'B';
    Assert.WillRaise(procedure begin Measure.Define(FakeCompany, '', Data, True); end, EDomainValidation);
  finally
    Measure.Free;
  end;
end;

procedure TCatalogTests.OptionGroupLimitsAreCoherent;
var
  Data: TOptionGroupData;
  Group: TOptionGroup;
begin
  Data := Default(TOptionGroupData);
  Data.Question := 'Ponto';
  Data.Pricing := 'additional';
  Data.MaxAnswers := 1;
  Data.MaxQuantity := 1;
  Group := TOptionGroup.Create;
  try
    Group.Define(FakeCompany, '', Data, True);
    Data.MinAnswers := 2;
    Assert.WillRaise(procedure begin Group.Define(FakeCompany, '', Data, True); end, EDomainValidation);
  finally
    Group.Free;
  end;
end;

procedure TCatalogTests.CreatePriceChecksTheProduct;
var
  Work: TWorkFake;
  Access: TAccessFake;
  Prices: TMemoryRepository<TPrice>;
  Service: TPriceService;
  Input: TRecordInput<TPriceData>;
begin
  Work := TWorkFake.Create;
  Access := TAccessFake.Create;
  Prices := TMemoryRepository<TPrice>.Create;
  Prices.ReferenceFields := ['product_id'];
  Prices.ReferenceStateValue := rfMissing;
  Input := Default(TRecordInput<TPriceData>);
  Input.Data := ValidPrice;
  Input.Active := True;
  // O serviço segura as referências; os fakes vivem até ele ser liberado.
  Service := TPriceService.Create(Work, Prices, Access, Access, Access);
  try
    Assert.WillRaise(procedure begin Service.Add(Caller, FakeEstablishment, Input); end, EDomainValidation);
    Assert.AreEqual(1, Work.Rollbacks);
    Prices.ReferenceStateValue := rfActive;
    Assert.AreEqual(FakeCompany, Service.Add(Caller, FakeEstablishment, Input).CompanyId);
    Assert.AreEqual('prices.write', Access.Permission);
    Assert.AreEqual('prices.create', Access.Audited);
    Assert.AreEqual(1, Work.Commits);
  finally
    Service.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TCatalogTests);

end.
