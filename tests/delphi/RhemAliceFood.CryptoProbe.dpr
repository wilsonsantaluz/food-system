program RhemAliceFood.CryptoProbe;
{$APPTYPE CONSOLE}
uses
  System.SysUtils, System.IOUtils, System.Diagnostics,
  RhemAliceFood.Application.Persistence in '..\..\src\delphi\application\RhemAliceFood.Application.Persistence.pas',
  RhemAliceFood.Application.Security in '..\..\src\delphi\application\RhemAliceFood.Application.Security.pas',
  RhemAliceFood.Infrastructure.Sodium in '..\..\src\delphi\infrastructure\RhemAliceFood.Infrastructure.Sodium.pas';
var
  Crypto: TSodiumCrypto;
  Watch: TStopwatch;
  Hash: string;
  I: Integer;
begin
  try
    Crypto := TSodiumCrypto.Create(TPath.Combine(ExtractFilePath(ParamStr(0)), 'libsodium.dll'));
    try
      WriteLn('libsodium ', Crypto.Version, ' | Delphi Win32 | Argon2id v19 | m=65536 KiB t=3 p=1');
      for I := 1 to 5 do
      begin
        Watch := TStopwatch.StartNew;
        Hash := Crypto.HashPassword('Public benchmark fixture - never an account');
        Watch.Stop;
        WriteLn('hash_ms=', Watch.ElapsedMilliseconds);
        Watch := TStopwatch.StartNew;
        if not Crypto.VerifyPassword(Hash, 'Public benchmark fixture - never an account') then
          raise Exception.Create('Falha no round-trip criptografico.');
        Watch.Stop;
        WriteLn('verify_ms=', Watch.ElapsedMilliseconds);
      end;
    finally Crypto.Free; end;
  except
    on E: Exception do begin WriteLn(ErrOutput, E.ClassName + ': ' + E.Message); ExitCode := 1; end;
  end;
end.
