unit RhemAliceFood.Setup.Tests;

interface

uses
  DUnitX.TestFramework, RhemAliceFood.Setup.Release;

type
  {$M+}
  [TestFixture]
  TSetupReleaseTests = class
  published
    [Test] procedure ComparesSemanticVersions;
    [Test] procedure AcceptsOnlySafeFileNames;
    [Test] procedure VerifiesEcdsaSignatureFromPowerShell;
    [Test] procedure RejectsUnsignedOrForeignManifests;
    [Test] procedure BuildsFileUrls;
    [Test] procedure TabletUrlsUseConfiguredHostAndPort;
    [Test] procedure TabletUrlsExcludeLocalOnlyAndDuplicateAddresses;
    [Test] procedure TabletUrlsFallBackToComputerName;
  end;

  [TestFixture]
  TSetupTerminalTests = class
  published
    [Test] procedure NormalizesServerAddresses;
    [Test] procedure RejectsInvalidServerAddresses;
    [Test] procedure StationFileUsesDesktopFormatAndKeepsOtherKeys;
    [Test] procedure StationFileIgnoresInvalidContent;
  end;
  {$M-}

implementation

uses
  System.SysUtils, System.Classes, System.IOUtils, RhemAliceFood.Setup.Completion, RhemAliceFood.Setup.Terminal;

const
  // Vetor gerado pelo .NET (ECDsaCng P-256/SHA-256, o mesmo de publish-release.ps1) com chave descartável.
  VectorKey = 'RUNTMSAAAACRFDKDR7pV3NBnZLq8XGRVmagOfnYKnl3XGr7LqSVYnf5sN6TY2QeVXzwtQY+n5fkY8L/S0WHcK+pjW7wbhh1r';
  VectorSignature = 'duzqxJaOqVh7qCvc+27F70wkVEgqmQSqh+3qMxZd/AtRmxIgmz0YrfszwE62UVQBLqBBIMv5pDTpzk6jStnFUg==';
  VectorMessage = '{"product":"RhemAlice-Food","version":"1.2.3"}';

procedure TSetupReleaseTests.ComparesSemanticVersions;
begin
  Assert.AreEqual(1, TRelease.CompareVersions('0.10.0', '0.9.6'));
  Assert.AreEqual(-1, TRelease.CompareVersions('0.9.6', '1.0.0'));
  Assert.AreEqual(0, TRelease.CompareVersions('1.2.3', '1.2.3'));
  Assert.AreEqual(1, TRelease.CompareVersions('1.2.3', 'lixo'));
  Assert.IsTrue(TRelease.IsValidVersion('0.9.6'));
  Assert.IsFalse(TRelease.IsValidVersion('0.9'));
  Assert.IsFalse(TRelease.IsValidVersion('0.09.6'));
  Assert.IsFalse(TRelease.IsValidVersion('1.2.3-beta'));
end;

procedure TSetupReleaseTests.AcceptsOnlySafeFileNames;
begin
  Assert.IsTrue(TRelease.IsSafeFileName('rhemalice-food-0.9.6.zip'));
  Assert.IsTrue(TRelease.IsSafeFileName('RhemAliceFood.Setup-0.9.6.exe'));
  Assert.IsFalse(TRelease.IsSafeFileName('../rhemalice.zip'));
  Assert.IsFalse(TRelease.IsSafeFileName('sub/rhemalice.zip'));
  Assert.IsFalse(TRelease.IsSafeFileName('c:rhemalice.zip'));
  Assert.IsFalse(TRelease.IsSafeFileName(''));
end;

procedure TSetupReleaseTests.VerifiesEcdsaSignatureFromPowerShell;
var
  Data: TBytes;
begin
  Data := TEncoding.UTF8.GetBytes(VectorMessage);
  Assert.IsTrue(TRelease.VerifySignature(Data, VectorSignature, VectorKey));
  Data[Length(Data) - 3] := Ord('4'); // 1.2.4: um byte diferente invalida
  Assert.IsFalse(TRelease.VerifySignature(Data, VectorSignature, VectorKey));
  Assert.IsFalse(TRelease.VerifySignature(TEncoding.UTF8.GetBytes(VectorMessage), VectorSignature, ReleasePublicKey),
    'outra chave pública não aceita');
  Assert.IsFalse(TRelease.VerifySignature(TEncoding.UTF8.GetBytes(VectorMessage), 'não-é-base64', VectorKey));
  Assert.AreEqual('e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855', TRelease.Sha256Hex(nil));
end;

procedure TSetupReleaseTests.RejectsUnsignedOrForeignManifests;
begin
  Assert.WillRaise(
    procedure
    begin
      TRelease.Parse(TEncoding.UTF8.GetBytes(VectorMessage), VectorSignature, ReleasePublicKey);
    end, EReleaseInvalid);
  // Assinado corretamente, mas sem os arquivos do pacote: recusado na leitura.
  Assert.WillRaise(
    procedure
    begin
      TRelease.Parse(TEncoding.UTF8.GetBytes(VectorMessage), VectorSignature, VectorKey);
    end, EReleaseInvalid);
end;

procedure TSetupReleaseTests.BuildsFileUrls;
begin
  Assert.AreEqual('https://santaluz.ddns.net/rhemalice-food/latest.json',
    TRelease.FileUrl('https://santaluz.ddns.net/rhemalice-food/', 'latest.json'));
  Assert.AreEqual('http://x/r/latest.json', TRelease.FileUrl('http://x/r', 'latest.json'));
end;

procedure TSetupReleaseTests.TabletUrlsUseConfiguredHostAndPort;
var Urls: TArray<string>;
begin
  Urls := TSetupCompletion.TabletUrls('pdv.restaurante.local', 9443, ['192.168.1.10'], 'caixa');
  Assert.AreEqual(1, Length(Urls));
  Assert.AreEqual('https://pdv.restaurante.local:9443/tablet', Urls[0]);
end;

procedure TSetupReleaseTests.TabletUrlsExcludeLocalOnlyAndDuplicateAddresses;
var Urls: TArray<string>;
begin
  Urls := TSetupCompletion.TabletUrls('', 8443,
    ['127.0.0.1', '169.254.1.2', '192.168.1.10', '192.168.1.10', '10.0.0.2'], 'caixa');
  Assert.AreEqual(2, Length(Urls));
  Assert.AreEqual('https://192.168.1.10:8443/tablet', Urls[0]);
  Assert.AreEqual('https://10.0.0.2:8443/tablet', Urls[1]);
end;

procedure TSetupReleaseTests.TabletUrlsFallBackToComputerName;
var Urls: TArray<string>;
begin
  Urls := TSetupCompletion.TabletUrls('', 8443, [], 'caixa01');
  Assert.AreEqual('https://caixa01:8443/tablet', Urls[0]);
  Urls := TSetupCompletion.TabletUrls('', 8443, ['127.0.0.1'], 'caixa01');
  Assert.AreEqual('https://caixa01:8443/tablet', Urls[0]);
  Assert.AreEqual(0, Length(TSetupCompletion.TabletUrls('', 8443, [], '')));
end;

procedure TSetupTerminalTests.NormalizesServerAddresses;

  function Normal(const AText: string): string;
  begin
    Assert.IsTrue(TSetupTerminal.TryNormalizeUrl(AText, Result), AText);
  end;

begin
  Assert.AreEqual('http://192.168.10.113:8090', Normal('192.168.10.113'));
  Assert.AreEqual('http://192.168.10.113:8090', Normal(' 192.168.10.113:8090 '));
  Assert.AreEqual('http://servidor:9000', Normal('servidor:9000'));
  Assert.AreEqual('http://servidor:8090', Normal('http://servidor/'));
  Assert.AreEqual('https://pdv.local:8443', Normal('https://pdv.local'));
  Assert.AreEqual('https://host:8443', Normal('https://host:8443/health'));
end;

procedure TSetupTerminalTests.RejectsInvalidServerAddresses;
var
  Url: string;
begin
  Assert.IsFalse(TSetupTerminal.TryNormalizeUrl('', Url));
  Assert.IsFalse(TSetupTerminal.TryNormalizeUrl('   ', Url));
  Assert.IsFalse(TSetupTerminal.TryNormalizeUrl('dois enderecos', Url));
  Assert.IsFalse(TSetupTerminal.TryNormalizeUrl('ftp://servidor', Url));
  Assert.IsFalse(TSetupTerminal.TryNormalizeUrl('servidor:0', Url));
  Assert.IsFalse(TSetupTerminal.TryNormalizeUrl('servidor:70000', Url));
  Assert.IsFalse(TSetupTerminal.TryNormalizeUrl('servidor:abc', Url));
  Assert.IsFalse(TSetupTerminal.TryNormalizeUrl(':8090', Url));
  Assert.IsFalse(TSetupTerminal.TryNormalizeUrl('http://', Url));
end;

procedure TSetupTerminalTests.StationFileUsesDesktopFormatAndKeepsOtherKeys;
var
  Folder, FileName: string;
  Lines: TStringList;
begin
  Folder := TPath.Combine(TPath.GetTempPath, 'rhemalice-setup-terminal-' + TGuid.NewGuid.ToString);
  FileName := TPath.Combine(Folder, 'station.ini');
  try
    Assert.AreEqual('', TSetupTerminal.ReadStationUrl(FileName), 'arquivo ausente');
    TSetupTerminal.WriteStationUrl(FileName, 'http://192.168.10.113:8090');
    Assert.AreEqual('http://192.168.10.113:8090', TSetupTerminal.ReadStationUrl(FileName));
    Lines := TStringList.Create;
    try
      Lines.LoadFromFile(FileName, TEncoding.UTF8);
      Assert.AreEqual('[Station]', Lines[0]);
      Lines.Values['CashPrinter'] := 'Caixa';
      Lines.SaveToFile(FileName, TEncoding.UTF8);
    finally
      Lines.Free;
    end;
    TSetupTerminal.WriteStationUrl(FileName, 'https://pdv.local:8443');
    Assert.AreEqual('https://pdv.local:8443', TSetupTerminal.ReadStationUrl(FileName));
    Lines := TStringList.Create;
    try
      Lines.LoadFromFile(FileName, TEncoding.UTF8);
      Assert.AreEqual('Caixa', Lines.Values['CashPrinter'], 'outras chaves preservadas');
      Assert.AreEqual(1, Lines.IndexOf('[Station]') + 1, 'cabeçalho único');
    finally
      Lines.Free;
    end;
  finally
    if TDirectory.Exists(Folder) then
      TDirectory.Delete(Folder, True);
  end;
end;

procedure TSetupTerminalTests.StationFileIgnoresInvalidContent;
var
  Folder, FileName: string;
begin
  Folder := TPath.Combine(TPath.GetTempPath, 'rhemalice-setup-terminal-' + TGuid.NewGuid.ToString);
  FileName := TPath.Combine(Folder, 'station.ini');
  try
    ForceDirectories(Folder);
    TFile.WriteAllText(FileName, '[Station]' + sLineBreak + 'ServerUrl=servidor-sem-esquema', TEncoding.UTF8);
    Assert.AreEqual('', TSetupTerminal.ReadStationUrl(FileName));
  finally
    if TDirectory.Exists(Folder) then
      TDirectory.Delete(Folder, True);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TSetupReleaseTests);
  TDUnitX.RegisterTestFixture(TSetupTerminalTests);

end.
