unit RhemAliceFood.Crypto.Tests;

interface

uses
  DUnitX.TestFramework, RhemAliceFood.Infrastructure.Security.Sodium;

type
  {$M+}
  [TestFixture]
  TCryptoTests = class
  private
    FCrypto: TSodiumCrypto;
  public
    [Setup] procedure Setup;
    [TearDown] procedure TearDown;
  published
    [Test] procedure Argon2idRoundTripUsesUniqueSalts;
    [Test] procedure PublicKnownAnswerIsVerified;
    [Test] procedure WrongPasswordAndMalformedHashFail;
    [Test] procedure UnicodePasswordIsNotTrimmed;
    [Test] procedure TokensAreIndependent256BitValues;
    [Test] procedure MissingLibraryDoesNotFallback;
  end;
  {$M-}

implementation

uses
  System.SysUtils, System.IOUtils;

procedure TCryptoTests.Setup;
begin
  FCrypto := TSodiumCrypto.Create(TPath.Combine(ExtractFilePath(ParamStr(0)), 'libsodium.dll'));
end;

procedure TCryptoTests.TearDown;
begin
  FCrypto.Free;
end;

procedure TCryptoTests.Argon2idRoundTripUsesUniqueSalts;
var First, Second: string;
begin
  First := FCrypto.HashPassword('Public fixture - not a default credential');
  Second := FCrypto.HashPassword('Public fixture - not a default credential');
  Assert.IsTrue(First.StartsWith('$argon2id$v=19$m=65536,t=3,p=1$'));
  Assert.IsTrue(First <> Second);
  Assert.IsTrue(FCrypto.VerifyPassword(First, 'Public fixture - not a default credential'));
end;

procedure TCryptoTests.PublicKnownAnswerIsVerified;
begin
  // Filled with an independently calculated public test vector, not user data.
  Assert.IsTrue(FCrypto.VerifyPassword(
    '$argon2id$v=19$m=65536,t=3,p=1$Rm9vZFN5c3RlbVZlY3Rvcg$JFaQiqgcXeitMv8MYNIRAaRBBb0tzZ0o1gmW/8f+rTQ',
    // Texto fixo do vetor (pré-renomeação): o hash acima foi calculado com ele; não alterar.
    'FoodSystem public test vector'));
end;

procedure TCryptoTests.WrongPasswordAndMalformedHashFail;
var Hash: string;
begin
  Hash := FCrypto.HashPassword('Public fixture');
  Assert.IsFalse(FCrypto.VerifyPassword(Hash, 'Wrong fixture'));
  Assert.IsFalse(FCrypto.VerifyPassword('sha256:unsupported', 'Public fixture'));
  Assert.IsFalse(FCrypto.VerifyPassword('$argon2id$v=19$m=65536,t=3,p=1$invalid', 'Public fixture'));
end;

procedure TCryptoTests.UnicodePasswordIsNotTrimmed;
var Password, Hash: string;
begin
  Password := ' ' + Char($00E7) + Char($00E3) + 'o fixture ';
  Hash := FCrypto.HashPassword(Password);
  Assert.IsTrue(FCrypto.VerifyPassword(Hash, Password));
  Assert.IsFalse(FCrypto.VerifyPassword(Hash, Trim(Password)));
end;

procedure TCryptoTests.TokensAreIndependent256BitValues;
var First, Second: string; C: Char;
begin
  First := FCrypto.NewToken; Second := FCrypto.NewToken;
  Assert.AreEqual(64, Length(First));
  Assert.IsTrue(First <> Second);
  for C in First do Assert.IsTrue(CharInSet(C, ['0'..'9', 'a'..'f']));
end;

procedure TCryptoTests.MissingLibraryDoesNotFallback;
begin
  Assert.WillRaise(procedure
    var Crypto: TSodiumCrypto;
    begin Crypto := TSodiumCrypto.Create('relative.dll'); Crypto.Free; end, ENativeCryptoUnavailable);
  Assert.WillRaise(procedure
    var Crypto: TSodiumCrypto;
    begin
      Crypto := TSodiumCrypto.Create(TPath.Combine(TPath.GetTempPath, GUIDToString(TGUID.NewGuid) + '.dll'));
      Crypto.Free;
    end, ENativeCryptoUnavailable);
end;

initialization
  TDUnitX.RegisterTestFixture(TCryptoTests);
end.
