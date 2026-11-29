unit RhemAliceFood.Domain.Tests;

interface

uses
  DUnitX.TestFramework;

type
  {$M+}
  [TestFixture]
  TCompanyTests = class
  published
    [Test]
    procedure NewCompanyPreservesName;

    [Test]
    procedure NewCompaniesHaveDifferentIds;
  end;
  {$M-}

implementation

uses
  RhemAliceFood.Domain;

procedure TCompanyTests.NewCompaniesHaveDifferentIds;
var
  FirstCompany: TCompany;
  SecondCompany: TCompany;
begin
  FirstCompany := TCompany.New('A');
  SecondCompany := TCompany.New('B');

  Assert.IsTrue(FirstCompany.Id <> SecondCompany.Id);
end;

procedure TCompanyTests.NewCompanyPreservesName;
var
  Company: TCompany;
begin
  Company := TCompany.New('Restaurant');

  Assert.AreEqual('Restaurant', Company.Name);
end;

initialization
  TDUnitX.RegisterTestFixture(TCompanyTests);

end.
