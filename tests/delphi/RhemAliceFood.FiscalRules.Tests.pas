unit RhemAliceFood.FiscalRules.Tests;

interface

uses
  DUnitX.TestFramework, RhemAliceFood.Domain.Rules.Fiscal, RhemAliceFood.Domain.Rules.Printing;

type
  {$M+}
  [TestFixture]
  TFiscalRuleTests = class
  published
    [Test] procedure ClassifiesSefazCodes;
    [Test] procedure AllocationSumsExactly;
    [Test] procedure JustificationAndDuplicateKey;
    [Test] procedure DanfeHasKeyProtocolAndContingencyNotice;
  end;
  {$M-}

implementation

uses
  System.SysUtils;

procedure TFiscalRuleTests.ClassifiesSefazCodes;
begin
  Assert.AreEqual(Ord(foAuthorized), Ord(TFiscalRules.Classify(100)));
  Assert.AreEqual(Ord(foAuthorized), Ord(TFiscalRules.Classify(150)));
  Assert.AreEqual(Ord(foDuplicate), Ord(TFiscalRules.Classify(204)));
  Assert.AreEqual(Ord(foDenied), Ord(TFiscalRules.Classify(302)));
  Assert.AreEqual(Ord(foUnavailable), Ord(TFiscalRules.Classify(108)));
  Assert.AreEqual(Ord(foCancelled), Ord(TFiscalRules.Classify(101)));
  Assert.AreEqual(Ord(foRejected), Ord(TFiscalRules.Classify(225)));
  Assert.IsTrue(TFiscalRules.CanRetransmit('contingency'));
  Assert.IsTrue(TFiscalRules.CanRetransmit('rejected'));
  Assert.IsFalse(TFiscalRules.CanRetransmit('authorized'));
end;

procedure TFiscalRuleTests.AllocationSumsExactly;
var Parts: TArray<Int64>;
begin
  // Desconto de 10,00 sobre itens de 45,90 / 45,90 / 7,00: soma exata, sobra no maior item.
  Parts := TFiscalRules.Allocate(1000, [4590, 4590, 700]);
  Assert.AreEqual(Int64(1000), Parts[0] + Parts[1] + Parts[2]);
  Assert.AreEqual(Int64(70), Parts[2]); // 1000 * 700 / 9880 = 70,8; a sobra vai para o maior item
  Assert.IsTrue(Parts[0] >= Parts[1]);
  Parts := TFiscalRules.Allocate(1, [1, 1, 1]);
  Assert.AreEqual(Int64(1), Parts[0] + Parts[1] + Parts[2]);
  Parts := TFiscalRules.Allocate(0, [5, 5]);
  Assert.AreEqual(Int64(0), Parts[0] + Parts[1]);
end;

procedure TFiscalRuleTests.JustificationAndDuplicateKey;
const
  Key = '35261111222333000181650010000000011123456780';
begin
  Assert.WillRaise(procedure begin TFiscalRules.CheckJustification('curta demais'); end, EFiscalRule);
  TFiscalRules.CheckJustification('Pedido cancelado pelo cliente');
  Assert.AreEqual(Key, TFiscalRules.KeyInMessage('Rejeição: Duplicidade de NF-e, com diferença na Chave de ' +
    'Acesso [chNFe:' + Key + '][nRec:351000000000001]'));
  Assert.AreEqual('', TFiscalRules.KeyInMessage('Rejeição: Duplicidade de NF-e'));
end;

procedure TFiscalRuleTests.DanfeHasKeyProtocolAndContingencyNotice;
var
  Danfe: TDanfeTicket;
  Line: TDanfeLine;
  Text: string;
begin
  Danfe := Default(TDanfeTicket);
  Danfe.Columns := 48;
  Danfe.LegalName := 'RHEMALICE TESTE LTDA';
  Danfe.Cnpj := '11222333000181';
  Danfe.Homologation := True;
  Danfe.Number := 7;
  Danfe.Series := 1;
  Danfe.AccessKey := '35261111222333000181650010000000071123456780';
  Danfe.QrCode := 'https://www.homologacao.nfce.fazenda.sp.gov.br/qrcode?p=3526';
  Line.Code := 'P1'; Line.Description := 'Parmegiana'; Line.UnitCode := 'UN'; Line.Quantity := 2;
  Line.UnitCents := 4590; Line.TotalCents := 9180;
  Danfe.Lines := [Line];
  Danfe.TotalCents := 9180;
  Danfe.Protocol := '135261130000001';
  Text := TPrintRules.BuildDanfe(Danfe);
  Assert.Contains(Text, '11.222.333/0001-81');
  Assert.Contains(Text, '3526 1111 2223 3300 0181');
  Assert.Contains(Text, 'SEM VALOR FISCAL');
  Assert.Contains(Text, 'Protocolo de autorização: 135261130000001');
  Assert.Contains(Text, '[QR]https://');
  Assert.Contains(Text, 'CONSUMIDOR NÃO IDENTIFICADO');
  Danfe.Protocol := '';
  Danfe.Contingency := True;
  Text := TPrintRules.BuildDanfe(Danfe);
  Assert.Contains(Text, 'EMITIDA EM CONTINGÊNCIA');
end;

initialization
  TDUnitX.RegisterTestFixture(TFiscalRuleTests);

end.
