unit RhemAliceFood.Customers.Tests;

interface

uses
  DUnitX.TestFramework, RhemAliceFood.Domain.Customers.Account, RhemAliceFood.Domain.Rules.Resources;

type
  {$M+}
  [TestFixture]
  TCustomerRuleTests = class
  private
    function Text(const AName, AValue: string): TRawValue;
    function Customer(const AExtra: array of TRawValue): TResourceValues;
  published
    [Test] procedure DebitUpToTheLimit;
    [Test] procedure DebitWithoutLimitIsBlocked;
    [Test] procedure CreditUpToTheBalance;
    [Test] procedure AvailableNeverNegative;
    [Test] procedure CustomerDefaultsLimitToZero;
    [Test] procedure CustomerValidatesDocument;
    [Test] procedure CustomerValidatesEmail;
    [Test] procedure CustomersAreWritableByBranch;
  end;
  {$M-}

implementation

uses
  System.SysUtils;

function TCustomerRuleTests.Text(const AName, AValue: string): TRawValue;
begin
  Result := Default(TRawValue);
  Result.Name := AName;
  Result.IsString := True;
  Result.Text := AValue;
end;

function TCustomerRuleTests.Customer(const AExtra: array of TRawValue): TResourceValues;
var
  Input: TArray<TRawValue>;
  Raw: TRawValue;
  Active: Boolean;
begin
  Input := [Text('name', 'Maria')];
  for Raw in AExtra do
    Input := Input + [Raw];
  Result := TResourceValidator.Normalize(TResourceCatalog.ByRoute('customers'), Input, Active, False);
end;

procedure TCustomerRuleTests.DebitUpToTheLimit;
begin
  Assert.AreEqual(Int64(10000), TCustomerRules.Debit(4000, 10000, 6000));
  Assert.WillRaiseWithMessage(
    procedure begin TCustomerRules.Debit(4000, 10000, 6001); end, ECustomerRule, 'credit_limit_exceeded');
  Assert.WillRaise(procedure begin TCustomerRules.Debit(0, 10000, 0); end, ECustomerRule);
end;

procedure TCustomerRuleTests.DebitWithoutLimitIsBlocked;
begin
  Assert.WillRaiseWithMessage(
    procedure begin TCustomerRules.Debit(0, 0, 1); end, ECustomerRule, 'credit_limit_exceeded');
end;

procedure TCustomerRuleTests.CreditUpToTheBalance;
begin
  Assert.AreEqual(Int64(0), TCustomerRules.Credit(2500, 2500));
  Assert.AreEqual(Int64(1500), TCustomerRules.Credit(2500, 1000));
  Assert.WillRaiseWithMessage(
    procedure begin TCustomerRules.Credit(2500, 2501); end, ECustomerRule, 'amount_exceeds_balance');
  Assert.WillRaise(procedure begin TCustomerRules.Credit(2500, -1); end, ECustomerRule);
end;

procedure TCustomerRuleTests.AvailableNeverNegative;
begin
  Assert.AreEqual(Int64(6000), TCustomerRules.Available(4000, 10000));
  // Limite reduzido abaixo da dívida: nada disponível, a dívida continua.
  Assert.AreEqual(Int64(0), TCustomerRules.Available(4000, 1000));
end;

procedure TCustomerRuleTests.CustomerDefaultsLimitToZero;
var
  Values: TResourceValues;
begin
  Values := Customer([]);
  Assert.IsFalse(TResourceValidator.ValueOf(Values, 'credit_limit_cents').IsNull);
  Assert.AreEqual(Int64(0), TResourceValidator.ValueOf(Values, 'credit_limit_cents').Number);
  Assert.IsTrue(TResourceValidator.ValueOf(Values, 'document').IsNull);
end;

procedure TCustomerRuleTests.CustomerValidatesDocument;
begin
  // CPF e CNPJ válidos (dígitos verificadores) passam; inválidos e com máscara não.
  Customer([Text('document', '52998224725')]);
  Customer([Text('document', '11222333000181')]);
  Assert.WillRaiseWithMessage(procedure begin Customer([Text('document', '52998224724')]); end,
    EResourceValidation, 'invalid_field:document');
  Assert.WillRaiseWithMessage(procedure begin Customer([Text('document', '11111111111')]); end,
    EResourceValidation, 'invalid_field:document');
  Assert.WillRaiseWithMessage(procedure begin Customer([Text('document', '529.982.247-25')]); end,
    EResourceValidation, 'invalid_field:document');
  Assert.WillRaiseWithMessage(procedure begin Customer([Text('phone', '(11) 99999-0000')]); end,
    EResourceValidation, 'invalid_field:phone');
end;

procedure TCustomerRuleTests.CustomerValidatesEmail;
begin
  Customer([Text('email', 'maria@example.com')]);
  Assert.WillRaise(procedure begin Customer([Text('email', 'maria')]); end, EResourceValidation);
  Assert.WillRaise(procedure begin Customer([Text('email', '@example.com')]); end, EResourceValidation);
  Assert.WillRaise(procedure begin Customer([Text('email', 'maria@')]); end, EResourceValidation);
  Assert.WillRaise(procedure begin Customer([Text('email', 'a@b@c')]); end, EResourceValidation);
  Assert.WillRaise(procedure begin Customer([Text('email', 'ma ria@example.com')]); end, EResourceValidation);
end;

procedure TCustomerRuleTests.CustomersAreWritableByBranch;
begin
  Assert.IsTrue(TResourceCatalog.ByRoute('customers').BranchWrite);
  Assert.IsTrue(TResourceCatalog.ByRoute('customer-addresses').BranchWrite);
  Assert.IsFalse(TResourceCatalog.ByRoute('products').BranchWrite);
end;

initialization
  TDUnitX.RegisterTestFixture(TCustomerRuleTests);

end.
