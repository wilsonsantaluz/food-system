unit RhemAliceFood.Catalog.Tests;

// Catálogo: regras de campo e caso de uso de preço com fakes.

interface

uses
  DUnitX.TestFramework, RhemAliceFood.Application.Catalog.PricePorts, RhemAliceFood.Domain.Catalog.Price,
  RhemAliceFood.Domain.Core.Listing;

type
  TPriceRepositoryFake = class(TInterfacedObject, IPriceRepository)
  public
    Inserted: TPrice;
    ProductState: TReferenceState;
    function Find(const ACompanyId, AEstablishmentId, AId: string; out APrice: TPrice): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TPrice>;
    procedure Insert(const APrice: TPrice);
    function Update(const APrice: TPrice; const AExpectedVersion: Integer): Boolean;
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
    function ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
  end;

  {$M+}
  [TestFixture]
  TCatalogTests = class
  published
    [Test] procedure PriceRulesAreEnforced;
    [Test] procedure CodesRejectSpacesAndControls;
    [Test] procedure OptionGroupLimitsAreCoherent;
    [Test] procedure CreatePriceChecksTheProduct;
  end;
  {$M-}

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Catalog.CreatePrice, RhemAliceFood.Domain.Catalog.UnitOfMeasure,
  RhemAliceFood.Domain.Catalog.OptionGroup, RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.RegistryFakes;

const
  Product = '33333333-3333-4333-8333-333333333333';

function TPriceRepositoryFake.Find(const ACompanyId, AEstablishmentId, AId: string; out APrice: TPrice): Boolean;
begin
  Result := AId = Inserted.Id;
  if Result then
    APrice := Inserted;
end;

function TPriceRepositoryFake.List(const ACompanyId, AEstablishmentId: string;
  const AQuery: TListQuery): TListResult<TPrice>;
begin
  Result := Default(TListResult<TPrice>);
end;

procedure TPriceRepositoryFake.Insert(const APrice: TPrice);
begin
  Inserted := APrice;
end;

function TPriceRepositoryFake.Update(const APrice: TPrice; const AExpectedVersion: Integer): Boolean;
begin
  Result := True;
end;

function TPriceRepositoryFake.Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
begin
  Result := True;
end;

function TPriceRepositoryFake.ReferenceState(const AField, ACompanyId, AEstablishmentId,
  AId: string): TReferenceState;
begin
  Result := ProductState;
end;

function ValidPrice: TPrice;
begin
  Result := Default(TPrice);
  Result.ProductId := Product;
  Result.Channel := 'salon';
  Result.ValidFrom := '2026-01-01T00:00:00Z';
  Result.AmountCents := 99999999999;
end;

procedure TCatalogTests.PriceRulesAreEnforced;
var
  Price: TPrice;
begin
  ValidatePrice(ValidPrice);
  Price := ValidPrice;
  Price.AmountCents := -1;
  Assert.WillRaise(procedure begin ValidatePrice(Price); end, EDomainValidation);
  Price := ValidPrice;
  Price.AmountCents := 100000000000;
  Assert.WillRaise(procedure begin ValidatePrice(Price); end, EDomainValidation);
  Price := ValidPrice;
  Price.ValidUntil := Price.ValidFrom;
  Assert.WillRaise(procedure begin ValidatePrice(Price); end, EDomainValidation);
  Price := ValidPrice;
  Price.Channel := 'pickup';
  Assert.WillRaise(procedure begin ValidatePrice(Price); end, EDomainValidation);
end;

procedure TCatalogTests.CodesRejectSpacesAndControls;
var
  Measure: TUnitOfMeasure;
begin
  Measure := Default(TUnitOfMeasure);
  Measure.Code := 'K G';
  Measure.Description := 'Quilo';
  Assert.WillRaise(procedure begin ValidateUnitOfMeasure(Measure); end, EDomainValidation);
  Measure.Code := 'KG';
  Measure.Description := 'A'#10'B';
  Assert.WillRaise(procedure begin ValidateUnitOfMeasure(Measure); end, EDomainValidation);
end;

procedure TCatalogTests.OptionGroupLimitsAreCoherent;
var
  Group: TOptionGroup;
begin
  Group := Default(TOptionGroup);
  Group.Question := 'Ponto';
  Group.Pricing := 'additional';
  Group.MaxAnswers := 1;
  Group.MaxQuantity := 1;
  ValidateOptionGroup(Group);
  Group.MinAnswers := 2;
  Assert.WillRaise(procedure begin ValidateOptionGroup(Group); end, EDomainValidation);
end;

procedure TCatalogTests.CreatePriceChecksTheProduct;
var
  Work: TWorkFake;
  Access: TAccessFake;
  Repository: TPriceRepositoryFake;
  WorkRef: IUnitOfWork;
  DirectoryRef: IScopeDirectory;
  RepositoryRef: IPriceRepository;
  UseCase: TCreatePrice;
begin
  Work := TWorkFake.Create;
  WorkRef := Work;
  Access := TAccessFake.Create;
  DirectoryRef := Access;
  Repository := TPriceRepositoryFake.Create;
  RepositoryRef := Repository;
  Repository.ProductState := rfMissing;
  UseCase := TCreatePrice.Create(WorkRef, RepositoryRef, DirectoryRef, Access, Access);
  try
    Assert.WillRaise(procedure begin UseCase.Execute('t', FakeEstablishment, ValidPrice, 'r', 'o'); end,
      EDomainValidation);
    Assert.AreEqual(1, Work.Rollbacks);
    Repository.ProductState := rfActive;
    Assert.AreEqual(FakeCompany, UseCase.Execute('t', FakeEstablishment, ValidPrice, 'r', 'o').CompanyId);
  finally
    UseCase.Free;
  end;
  Assert.AreEqual('prices.write', Access.Permission);
  Assert.AreEqual('prices.create', Access.Audited);
  Assert.AreEqual(1, Work.Commits);
end;

initialization
  TDUnitX.RegisterTestFixture(TCatalogTests);

end.
