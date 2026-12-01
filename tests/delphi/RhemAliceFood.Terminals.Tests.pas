unit RhemAliceFood.Terminals.Tests;

interface

uses
  DUnitX.TestFramework, RhemAliceFood.Domain.Rules.Terminals;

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

initialization
  TDUnitX.RegisterTestFixture(TTerminalRuleTests);

end.
