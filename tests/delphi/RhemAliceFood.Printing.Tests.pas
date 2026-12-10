unit RhemAliceFood.Printing.Tests;

interface

uses
  DUnitX.TestFramework, RhemAliceFood.Domain.Printing.Rules;

type
  {$M+}
  [TestFixture]
  TPrintRuleTests = class
  published
    [Test] procedure WrapAndColumnsRespectWidth;
    [Test] procedure ProductionTicketHasSectorItemsAndAddons;
    [Test] procedure BillHasTotalsPaymentsAndNotice;
    [Test] procedure ReprintIsMarked;
  end;
  {$M-}

implementation

uses
  System.SysUtils, System.Classes;

function Line(const AQuantity: Integer; const ADescription, AKind: string; const ATotal: Int64): TTicketLine;
begin
  Result := Default(TTicketLine);
  Result.Quantity := AQuantity;
  Result.Description := ADescription;
  Result.Kind := AKind;
  Result.TotalCents := ATotal;
end;

procedure CheckWidth(const AText: string; const AWidth: Integer);
var
  Lines: TStringList;
  Item: string;
begin
  Lines := TStringList.Create;
  try
    Lines.Text := AText;
    for Item in Lines do
      Assert.IsTrue(Length(Item) <= AWidth, 'linha maior que a bobina: "' + Item + '"');
  finally
    Lines.Free;
  end;
end;

procedure TPrintRuleTests.WrapAndColumnsRespectWidth;
var Parts: TArray<string>;
begin
  Parts := TPrintRules.Wrap('Parmegiana de frango com arroz e fritas', 16);
  Assert.AreEqual(3, Length(Parts));
  Assert.AreEqual('Parmegiana de', Parts[0]);
  Parts := TPrintRules.Wrap('ABCDEFGHIJKLMNOPQRSTUVWXYZ', 10);
  Assert.AreEqual(3, Length(Parts));
  Assert.AreEqual('KLMNOPQRST', Parts[1]);
  Assert.AreEqual('Total      12,50', TPrintRules.Columns('Total', '12,50', 16));
  Assert.AreEqual('1234,56', TPrintRules.Money(123456));
  Assert.AreEqual('-0,05', TPrintRules.Money(-5));
end;

procedure TPrintRuleTests.ProductionTicketHasSectorItemsAndAddons;
var
  Ticket: TTicket;
  Text: string;
begin
  Ticket := Default(TTicket);
  Ticket.Kind := tkProduction;
  Ticket.Columns := 32;
  Ticket.SectorName := 'Cozinha';
  Ticket.Number := 12;
  Ticket.ChannelLabel := TPrintRules.ChannelLabel('delivery');
  Ticket.CustomerName := 'Maria';
  Ticket.Address := 'Rua das Flores, 100 - Centro - Campinas/SP';
  Ticket.Courier := 'João';
  Ticket.Note := 'Sem cebola';
  Ticket.CallNumber := '23';
  Ticket.TabName := 'rest-001';
  Ticket.Lines := [Line(2, 'Parmegiana', 'product', 9180), Line(1, 'Ketchup extra', 'addon', 150),
    Line(1, 'Molho', 'included', 0), Line(1, 'Porção de camarão', 'product', 6800)];
  Text := TPrintRules.Build(Ticket);
  CheckWidth(Text, 32);
  Assert.Contains(Text, 'COZINHA');
  Assert.Contains(Text, 'PEDIDO 12');
  Assert.Contains(Text, 'DELIVERY');
  Assert.Contains(Text, '2x PARMEGIANA');
  Assert.Contains(Text, '1x PORÇÃO DE CAMARÃO'); // acentos também em maiúsculas
  Assert.Contains(Text, '  + 1x Ketchup extra');
  Assert.Contains(Text, '  = 1x Molho');
  Assert.Contains(Text, 'Entregador: João');
  Assert.Contains(Text, 'Obs.: Sem cebola');
  Assert.Contains(Text, 'SENHA 23');
  Assert.Contains(Text, 'COMANDA REST-001');
  Assert.DoesNotContain(Text, '91,80'); // a produção não mostra valores
end;

procedure TPrintRuleTests.BillHasTotalsPaymentsAndNotice;
var
  Ticket: TTicket;
  Payment: TTicketPayment;
  Text: string;
begin
  Ticket := Default(TTicket);
  Ticket.Kind := tkBill;
  Ticket.Columns := 48;
  Ticket.CompanyName := 'Sabor da Casa';
  Ticket.Number := 3;
  Ticket.ChannelLabel := 'MESA';
  Ticket.Table := '5';
  Ticket.Lines := [Line(1, 'Parmegiana', 'product', 4590), Line(1, 'Ketchup extra', 'addon', 150)];
  Ticket.SubtotalCents := 4740;
  Ticket.ServiceFeeCents := 474;
  Ticket.TotalCents := 5214;
  Payment.Description := 'Dinheiro';
  Payment.AmountCents := 6000;
  Ticket.Payments := [Payment];
  Ticket.PaidCents := 6000;
  Ticket.ChangeCents := 786;
  Text := TPrintRules.Build(Ticket);
  CheckWidth(Text, 48);
  Assert.Contains(Text, 'PRÉ-CONTA');
  Assert.Contains(Text, 'Sabor da Casa');
  Assert.Contains(Text, 'Mesa: 5');
  Assert.Contains(Text, '45,90');
  Assert.Contains(Text, 'Taxa de serviço');
  Assert.Contains(Text, TPrintRules.Columns('TOTAL', '52,14', 48));
  Assert.Contains(Text, TPrintRules.Columns('Troco', '7,86', 48));
  Assert.Contains(Text, TPrintRules.Columns('Falta pagar', '0,00', 48));
  Assert.Contains(Text, 'NÃO É DOCUMENTO FISCAL');
end;

procedure TPrintRuleTests.ReprintIsMarked;
var
  Ticket: TTicket;
  Kind: TTicketKind;
begin
  Ticket := Default(TTicket);
  Ticket.Kind := tkProduction;
  Ticket.Columns := 40;
  Ticket.Reprint := True;
  Ticket.Lines := [Line(1, 'Suco', 'product', 800)];
  Assert.Contains(TPrintRules.Build(Ticket), '*** REIMPRESSÃO ***');
  Assert.IsTrue(TPrintRules.ParseKind('receipt', Kind));
  Assert.AreEqual('receipt', TPrintRules.KindText(Kind));
  Assert.IsFalse(TPrintRules.ParseKind('fiscal', Kind));
end;

initialization
  TDUnitX.RegisterTestFixture(TPrintRuleTests);

end.
