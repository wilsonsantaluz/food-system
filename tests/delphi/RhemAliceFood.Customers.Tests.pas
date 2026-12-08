unit RhemAliceFood.Customers.Tests;

interface

uses
  DUnitX.TestFramework, RhemAliceFood.Domain.People.Account, RhemAliceFood.Domain.People.Customer;

type
  {$M+}
  [TestFixture]
  TCustomerRuleTests = class
  private
    procedure Check(const ADocument, AEmail, APhone: string);
  published
    [Test] procedure DebitUpToTheLimit;
    [Test] procedure DebitWithoutLimitIsBlocked;
    [Test] procedure CreditUpToTheBalance;
    [Test] procedure AvailableNeverNegative;
    [Test] procedure CustomerRequiresName;
    [Test] procedure CustomerValidatesDocument;
    [Test] procedure CustomerValidatesEmail;
    [Test] procedure AddressValidatesState;
  end;
  {$M-}

implementation

uses
  System.SysUtils, RhemAliceFood.Domain.Core.Exceptions;

procedure TCustomerRuleTests.Check(const ADocument, AEmail, APhone: string);
var
  Customer: TCustomerData;
begin
  Customer := Default(TCustomerData);
  Customer.Name := 'Maria';
  Customer.Document := ADocument;
  Customer.Email := AEmail;
  Customer.Phone := APhone;
  ValidateCustomer(Customer);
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

procedure TCustomerRuleTests.CustomerRequiresName;
begin
  Assert.WillRaiseWithMessage(procedure begin ValidateCustomer(Default(TCustomerData)); end,
    EDomainValidation, 'required_field:name');
end;

procedure TCustomerRuleTests.CustomerValidatesDocument;
begin
  // CPF e CNPJ válidos (dígitos verificadores) passam; inválidos e com máscara não.
  Check('52998224725', '', '');
  Check('11222333000181', '', '');
  Assert.WillRaiseWithMessage(procedure begin Check('52998224724', '', ''); end,
    EDomainValidation, 'invalid_field:document');
  Assert.WillRaiseWithMessage(procedure begin Check('11111111111', '', ''); end,
    EDomainValidation, 'invalid_field:document');
  Assert.WillRaiseWithMessage(procedure begin Check('529.982.247-25', '', ''); end,
    EDomainValidation, 'invalid_field:document');
  Assert.WillRaiseWithMessage(procedure begin Check('', '', '(11) 99999-0000'); end,
    EDomainValidation, 'invalid_field:phone');
end;

procedure TCustomerRuleTests.CustomerValidatesEmail;
begin
  Check('', 'maria@example.com', '');
  Assert.WillRaise(procedure begin Check('', 'maria', ''); end, EDomainValidation);
  Assert.WillRaise(procedure begin Check('', '@example.com', ''); end, EDomainValidation);
  Assert.WillRaise(procedure begin Check('', 'maria@', ''); end, EDomainValidation);
  Assert.WillRaise(procedure begin Check('', 'a@b@c', ''); end, EDomainValidation);
  Assert.WillRaise(procedure begin Check('', 'ma ria@example.com', ''); end, EDomainValidation);
end;

procedure TCustomerRuleTests.AddressValidatesState;
var
  Address: TCustomerAddressData;
begin
  Address := Default(TCustomerAddressData);
  Address.CustomerId := '11111111-1111-1111-1111-111111111111';
  Address.Street := 'Rua A';
  Address.City := 'Natal';
  Address.State := 'RN';
  ValidateCustomerAddress(Address);
  Address.State := 'XX';
  Assert.WillRaiseWithMessage(procedure begin ValidateCustomerAddress(Address); end,
    EDomainValidation, 'invalid_field:state');
end;

initialization
  TDUnitX.RegisterTestFixture(TCustomerRuleTests);

end.
