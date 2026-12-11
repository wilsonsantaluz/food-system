unit RhemAliceFood.Terminals.Tests;

interface

uses
  DUnitX.TestFramework, RhemAliceFood.Domain.Catalog.OptionRules, RhemAliceFood.Domain.SelfService.TerminalRules,
  RhemAliceFood.Domain.Operations.DeploymentRules;

type
  {$M+}
  [TestFixture]
  TTerminalRuleTests = class
  published
    [Test] procedure CodeUsesUnambiguousAlphabet;
    [Test] procedure CodeRejectsInsufficientRandomness;
    [Test] procedure NormalizesTypedCodes;
    [Test] procedure ReadsOnlyTheTerminalCookie;
    [Test] procedure ValidatesSecrets;
    [Test] procedure DerivesState;
    [Test] procedure ComparesUtcInstants;
    [Test] procedure KeepsFirstOccurrences;
    // Fase 9.4: envio do carrinho e cache das fotos.
    [Test] procedure ValidatesIdempotencyKeys;
    [Test] procedure SubmissionHashDetectsAnyContentChange;
    [Test] procedure MatchesConditionalEtags;
    // Fase 9.5: chamados da mesa.
    [Test] procedure ServiceRequestTransitions;
    // Fase 9.7: PIN do garçom e código curto da mesa.
    [Test] procedure UsesTableIdentificationAsCode;
    [Test] procedure ValidatesEmployeePins;
    // Fase 9.6: implantação (endereço dos tablets e pendências).
    [Test] procedure DeploymentTabletAddresses;
    [Test] procedure DeploymentIssues;
  end;
  {$M-}

implementation

uses
  System.SysUtils;

procedure TTerminalRuleTests.CodeUsesUnambiguousAlphabet;
var
  Code: string;
  C: Char;
begin
  Code := TTerminalRules.CodeFromRandom('00011e1f20f7f8ffaabbccddeeff00112233445566778899aabbccddeeff0011');
  Assert.AreEqual(PairingCodeLength, Length(Code));
  for C in Code do
    Assert.IsTrue(Pos(C, PairingCodeAlphabet) > 0, Code);
  // 0x00 -> 'A', 0x01 -> 'B', 0x1e (30) -> '9', 0x1f (31) -> 'A'; 0xf8 e 0xff são descartados.
  Assert.AreEqual('AB9A', Copy(Code, 1, 4));
  Assert.AreEqual('ABCD-EFGH', TTerminalRules.FormatCode('ABCDEFGH'));
end;

procedure TTerminalRuleTests.CodeRejectsInsufficientRandomness;
begin
  Assert.WillRaise(procedure begin TTerminalRules.CodeFromRandom('ffffffffffffffffffff') end, EArgumentException);
  Assert.WillRaise(procedure begin TTerminalRules.CodeFromRandom('zz') end, EArgumentException);
end;

procedure TTerminalRuleTests.NormalizesTypedCodes;
begin
  Assert.AreEqual('ABCDEFGH', TTerminalRules.NormalizeCode('abcd-efgh'));
  Assert.AreEqual('ABCDEFGH', TTerminalRules.NormalizeCode(' ABCD EFGH '));
  Assert.AreEqual('', TTerminalRules.NormalizeCode('ABCDEFG'));       // curto
  Assert.AreEqual('', TTerminalRules.NormalizeCode('ABCDEFGHJ'));     // longo
  Assert.AreEqual('', TTerminalRules.NormalizeCode('ABCDEFG0'));      // 0 fora do alfabeto
  Assert.AreEqual('', TTerminalRules.NormalizeCode('ABCD;EFGH'));
  Assert.AreEqual('', TTerminalRules.NormalizeCode(StringOfChar('A', 40)));
end;

procedure TTerminalRuleTests.ReadsOnlyTheTerminalCookie;
begin
  Assert.AreEqual('abc', TTerminalRules.CookieValue('x=1; rf_terminal=abc; y=2', TerminalCookieName));
  Assert.AreEqual('abc', TTerminalRules.CookieValue('rf_terminal=abc', TerminalCookieName));
  Assert.AreEqual('', TTerminalRules.CookieValue('xrf_terminal=abc; other=1', TerminalCookieName));
  Assert.AreEqual('', TTerminalRules.CookieValue('', TerminalCookieName));
end;

procedure TTerminalRuleTests.ValidatesSecrets;
begin
  Assert.IsTrue(TTerminalRules.ValidSecret(StringOfChar('a', 64)));
  Assert.IsFalse(TTerminalRules.ValidSecret(StringOfChar('A', 64)));
  Assert.IsFalse(TTerminalRules.ValidSecret(StringOfChar('a', 63)));
  Assert.IsFalse(TTerminalRules.ValidSecret(''));
end;

procedure TTerminalRuleTests.DerivesState;
begin
  Assert.AreEqual('inactive', TTerminalRules.StateName(TTerminalRules.State(False, True, True)));
  Assert.AreEqual('paired', TTerminalRules.StateName(TTerminalRules.State(True, True, True)));
  Assert.AreEqual('pending', TTerminalRules.StateName(TTerminalRules.State(True, False, True)));
  Assert.AreEqual('unpaired', TTerminalRules.StateName(TTerminalRules.State(True, False, False)));
end;

procedure TTerminalRuleTests.ComparesUtcInstants;
begin
  Assert.AreEqual('2026-12-01T10:10:00Z', TTerminalRules.AddSeconds('2026-12-01T10:00:00Z', PairingCodeSeconds));
  Assert.AreEqual('2026-12-02T00:00:30Z', TTerminalRules.AddSeconds('2026-12-01T23:59:30Z', 60));
  Assert.IsTrue(TTerminalRules.TouchDue('', '2026-12-01T10:00:00Z'));
  Assert.IsFalse(TTerminalRules.TouchDue('2026-12-01T10:00:00Z', '2026-12-01T10:00:59Z'));
  Assert.IsTrue(TTerminalRules.TouchDue('2026-12-01T10:00:00Z', '2026-12-01T10:01:00Z'));
end;

procedure TTerminalRuleTests.KeepsFirstOccurrences;
var
  Indexes: TArray<Integer>;
begin
  Indexes := TTerminalRules.FirstOccurrences(['p1', 'p2', 'p1', 'p3', 'p2']);
  Assert.AreEqual(3, Length(Indexes));
  Assert.AreEqual(0, Indexes[0]);
  Assert.AreEqual(1, Indexes[1]);
  Assert.AreEqual(3, Indexes[2]);
  Assert.AreEqual(0, Length(TTerminalRules.FirstOccurrences(nil)));
end;

procedure TTerminalRuleTests.ValidatesIdempotencyKeys;
begin
  Assert.IsTrue(TTerminalRules.ValidIdempotencyKey('5f0c2b9e-8a41-4c1e-9d3a-0b7e6f2a1c44'));
  Assert.IsTrue(TTerminalRules.ValidIdempotencyKey(StringOfChar('a', 16)));
  Assert.IsTrue(TTerminalRules.ValidIdempotencyKey(StringOfChar('Z', 64)));
  Assert.IsFalse(TTerminalRules.ValidIdempotencyKey(StringOfChar('a', 15)));
  Assert.IsFalse(TTerminalRules.ValidIdempotencyKey(StringOfChar('a', 65)));
  Assert.IsFalse(TTerminalRules.ValidIdempotencyKey('chave com espaco 123'));
  Assert.IsFalse(TTerminalRules.ValidIdempotencyKey('chave;drop-table-12'));
end;

function Line(const AProduct: string; const AQuantity: Integer; const AExpected: Int64; const ANote: string;
  const AOptions: array of string): TTabletLine;
var
  Option: string;
  Selection: TOptionSelection;
begin
  Result := Default(TTabletLine);
  Result.ProductId := AProduct;
  Result.Quantity := AQuantity;
  Result.ExpectedTotalCents := AExpected;
  Result.Note := ANote;
  for Option in AOptions do
  begin
    Selection.OptionId := Option;
    Selection.Quantity := 1;
    Result.Options := Result.Options + [Selection];
  end;
end;

procedure TTerminalRuleTests.SubmissionHashDetectsAnyContentChange;
const
  Attendance = '11111111-1111-1111-1111-111111111111';
var
  Base: TArray<TTabletLine>;
  Hash: string;
begin
  Base := [Line('p1', 1, 3500, 'sem cebola', ['o1', 'o2']), Line('p2', 2, 1800, '', [])];
  Hash := TTerminalRules.SubmissionHash(Attendance, Base);
  Assert.AreEqual(64, Length(Hash));
  // Mesmo conteúdo (maiúsculas nos ids não mudam): mesmo hash.
  Assert.AreEqual(Hash, TTerminalRules.SubmissionHash(UpperCase(Attendance),
    [Line('P1', 1, 3500, 'sem cebola', ['O1', 'O2']), Line('p2', 2, 1800, '', [])]));
  // Qualquer diferença muda o hash: atendimento, quantidade, valor visto, observação, opções, ordem.
  Assert.AreNotEqual(Hash, TTerminalRules.SubmissionHash('22222222-2222-2222-2222-222222222222', Base));
  Assert.AreNotEqual(Hash, TTerminalRules.SubmissionHash(Attendance,
    [Line('p1', 2, 3500, 'sem cebola', ['o1', 'o2']), Line('p2', 2, 1800, '', [])]));
  Assert.AreNotEqual(Hash, TTerminalRules.SubmissionHash(Attendance,
    [Line('p1', 1, 3400, 'sem cebola', ['o1', 'o2']), Line('p2', 2, 1800, '', [])]));
  Assert.AreNotEqual(Hash, TTerminalRules.SubmissionHash(Attendance,
    [Line('p1', 1, 3500, 'sem cebol', ['o1', 'o2']), Line('p2', 2, 1800, '', [])]));
  Assert.AreNotEqual(Hash, TTerminalRules.SubmissionHash(Attendance,
    [Line('p1', 1, 3500, 'sem cebola', ['o1']), Line('p2', 2, 1800, '', [])]));
  Assert.AreNotEqual(Hash, TTerminalRules.SubmissionHash(Attendance,
    [Line('p2', 2, 1800, '', []), Line('p1', 1, 3500, 'sem cebola', ['o1', 'o2'])]));
  // Observação com separadores não colide com outra linha (comprimento na frente).
  Assert.AreNotEqual(
    TTerminalRules.SubmissionText(Attendance, [Line('p1', 1, 0, 'a;o=', []), Line('p2', 1, 0, '', [])]),
    TTerminalRules.SubmissionText(Attendance, [Line('p1', 1, 0, 'a', []), Line('p2', 1, 0, ';o=', [])]));
end;

procedure TTerminalRuleTests.MatchesConditionalEtags;
begin
  Assert.IsTrue(TTerminalRules.ETagMatches('"abc"', '"abc"'));
  Assert.IsTrue(TTerminalRules.ETagMatches('"x", W/"abc"', '"abc"'));
  Assert.IsTrue(TTerminalRules.ETagMatches('*', '"abc"'));
  Assert.IsFalse(TTerminalRules.ETagMatches('', '"abc"'));
  Assert.IsFalse(TTerminalRules.ETagMatches('"abd"', '"abc"'));
  Assert.IsFalse(TTerminalRules.ETagMatches('"abc"', ''));
end;

procedure TTerminalRuleTests.ServiceRequestTransitions;
begin
  Assert.IsTrue(TTerminalRules.ValidRequestKind('waiter') and TTerminalRules.ValidRequestKind('bill') and
    TTerminalRules.ValidRequestKind('help'));
  Assert.IsFalse(TTerminalRules.ValidRequestKind('Waiter'));
  Assert.IsFalse(TTerminalRules.ValidRequestKind(''));
  Assert.IsTrue(TTerminalRules.RequestOpen('pending') and TTerminalRules.RequestOpen('acknowledged'));
  Assert.IsFalse(TTerminalRules.RequestOpen('resolved') or TTerminalRules.RequestOpen('cancelled'));
  Assert.AreEqual('acknowledged', TTerminalRules.RequestTransition('pending', 'acknowledge'));
  Assert.AreEqual('', TTerminalRules.RequestTransition('acknowledged', 'acknowledge'));
  Assert.AreEqual('resolved', TTerminalRules.RequestTransition('pending', 'resolve'));
  Assert.AreEqual('resolved', TTerminalRules.RequestTransition('acknowledged', 'resolve'));
  Assert.AreEqual('', TTerminalRules.RequestTransition('resolved', 'resolve'));
  Assert.AreEqual('cancelled', TTerminalRules.RequestTransition('pending', 'cancel'));
  // O consumidor não cancela o que o atendente já viu, nem o encerrado.
  Assert.AreEqual('', TTerminalRules.RequestTransition('acknowledged', 'cancel'));
  Assert.AreEqual('', TTerminalRules.RequestTransition('cancelled', 'cancel'));
  Assert.AreEqual('', TTerminalRules.RequestTransition('pending', 'close'));
end;

procedure TTerminalRuleTests.UsesTableIdentificationAsCode;
begin
  // O código da mesa é a identificação cadastrada; não há geração aleatória.
  Assert.AreEqual('M1', TTerminalRules.FormatTableCode('M1'));
  Assert.AreEqual('M1', TTerminalRules.NormalizeTableCode(' m1 '));
  Assert.AreEqual('MESA-01', TTerminalRules.NormalizeTableCode('mesa-01'));
  Assert.AreEqual('', TTerminalRules.NormalizeTableCode(''));
  Assert.AreEqual('', TTerminalRules.NormalizeTableCode(StringOfChar('A', 21)));
end;

procedure TTerminalRuleTests.ValidatesEmployeePins;
begin
  Assert.IsTrue(TTerminalRules.ValidPin('012345'));
  Assert.IsTrue(TTerminalRules.ValidPin('999999'));
  Assert.IsFalse(TTerminalRules.ValidPin('12345'));
  Assert.IsFalse(TTerminalRules.ValidPin('1234567'));
  Assert.IsFalse(TTerminalRules.ValidPin('12a456'));
  Assert.IsFalse(TTerminalRules.ValidPin(''));
  Assert.IsFalse(TTerminalRules.ValidPin(' 12345'));
end;

procedure TTerminalRuleTests.DeploymentTabletAddresses;
var
  Hosts: TArray<string>;
begin
  // Nome configurado primeiro; loopback e APIPA fora; sem duplicados; minúsculas.
  Hosts := TDeploymentRules.TabletHosts('PDV.Local', 'Caixa01', ['127.0.0.1', '169.254.3.4', '192.168.0.10',
    '192.168.0.10', '10.0.0.5']);
  Assert.AreEqual(4, Length(Hosts));
  Assert.AreEqual('pdv.local', Hosts[0]);
  Assert.AreEqual('192.168.0.10', Hosts[1]);
  Assert.AreEqual('10.0.0.5', Hosts[2]);
  Assert.AreEqual('caixa01', Hosts[3]);
  Assert.AreEqual(1, Length(TDeploymentRules.TabletHosts('', 'caixa01', [])));
  // VPN (26.x do Radmin/Hamachi, 100.64/10 do Tailscale) nunca antes da rede local, qualquer que seja a ordem.
  Hosts := TDeploymentRules.TabletHosts('', 'caixa01', ['26.202.187.167', '100.100.1.2', '192.168.10.115']);
  Assert.AreEqual('192.168.10.115', Hosts[0]);
  Assert.AreEqual('26.202.187.167', Hosts[1]);
  Assert.AreEqual('192.168.10.115', TDeploymentRules.PreferLan(['26.202.187.167', '192.168.10.115'])[0]);
  Assert.AreEqual(0, TDeploymentRules.AddressRank('172.20.0.5'));
  Assert.AreEqual(1, TDeploymentRules.AddressRank('45.234.137.97'));
  Assert.AreEqual(2, TDeploymentRules.AddressRank('100.64.0.1'));
  Assert.AreEqual('https://pdv.local', TDeploymentRules.BaseUrl('https', 'pdv.local', 443));
  Assert.AreEqual('https://192.168.0.10:8443', TDeploymentRules.BaseUrl('https', '192.168.0.10', 8443));
  Assert.AreEqual('http://servidor', TDeploymentRules.BaseUrl('HTTP', 'servidor', 80));
  Assert.AreEqual('https://[fe80::1]:8443', TDeploymentRules.BaseUrl('https', 'fe80::1', 8443));
end;

procedure TTerminalRuleTests.DeploymentIssues;
var
  Facts: TDeploymentFacts;
  Issues: TArray<string>;

  function Has(const ACode: string): Boolean;
  var
    Code: string;
  begin
    Result := False;
    for Code in Issues do
      Result := Result or (Code = ACode);
  end;

begin
  Facts := Default(TDeploymentFacts);
  Facts.HttpsPort := 8443;
  Facts.CertificateBound := True;
  Facts.CertificateFound := True;
  Facts.CertificateDaysLeft := 800;
  Facts.WebPublished := True;
  Facts.FirewallChecked := True;
  Facts.FirewallHttpOpen := True;
  Facts.FirewallHttpsOpen := True;
  Facts.Addresses := ['192.168.0.10'];
  Facts.CaCertificateAvailable := True;
  Issues := TDeploymentRules.Issues(Facts);
  Assert.AreEqual(0, Length(Issues), 'instalação completa não tem pendências');

  Facts.CertificateDaysLeft := 10;
  Issues := TDeploymentRules.Issues(Facts);
  Assert.IsTrue(Has('certificate_expiring'));
  Facts.CertificateDaysLeft := -1;
  Issues := TDeploymentRules.Issues(Facts);
  Assert.IsTrue(Has('certificate_expired') and not Has('certificate_expiring'));
  Facts.CertificateFound := False;
  Issues := TDeploymentRules.Issues(Facts);
  Assert.IsTrue(Has('certificate_not_found') and not Has('certificate_expired'));
  Facts.CertificateBound := False;
  Issues := TDeploymentRules.Issues(Facts);
  Assert.IsTrue(Has('certificate_not_bound'));

  // Sem HTTPS: só "https_disabled" (nada de certificado nem firewall da porta HTTPS).
  Facts.HttpsPort := 0;
  Facts.FirewallHttpsOpen := False;
  Issues := TDeploymentRules.Issues(Facts);
  Assert.IsTrue(Has('https_disabled') and not Has('certificate_not_bound') and not Has('firewall_https_closed'));
  Assert.IsFalse(Has('ca_certificate_missing'));

  Facts.HttpsPort := 8443;
  Facts.CertificateBound := True;
  Facts.CertificateFound := True;
  Facts.CertificateDaysLeft := 400;
  Facts.FirewallHttpOpen := False;
  Facts.WebPublished := False;
  Facts.CaCertificateAvailable := False;
  Facts.TabletAllowHttp := True;
  Facts.Addresses := ['127.0.0.1', '169.254.1.1'];
  Issues := TDeploymentRules.Issues(Facts);
  Assert.IsTrue(Has('firewall_http_closed') and Has('firewall_https_closed') and Has('web_not_published') and
    Has('ca_certificate_missing') and Has('tablet_http_allowed') and Has('no_network_address'));

  // Só loopback: firewall não importa; firewall não verificado não vira pendência.
  Facts.LoopbackOnly := True;
  Issues := TDeploymentRules.Issues(Facts);
  Assert.IsTrue(Has('loopback_only') and not Has('firewall_http_closed'));
  Facts.LoopbackOnly := False;
  Facts.FirewallChecked := False;
  Issues := TDeploymentRules.Issues(Facts);
  Assert.IsFalse(Has('firewall_http_closed'));
end;

initialization
  TDUnitX.RegisterTestFixture(TTerminalRuleTests);

end.
