program RhemAliceFood.CryptoProbe;
{$APPTYPE CONSOLE}
uses
  System.SysUtils, System.IOUtils, System.Diagnostics,
  RhemAliceFood.Application.Core.UnitOfWork in '..\..\src\delphi\Application\Core\RhemAliceFood.Application.Core.UnitOfWork.pas',
  RhemAliceFood.Application.Core.Errors in '..\..\src\delphi\Application\Core\RhemAliceFood.Application.Core.Errors.pas',
  RhemAliceFood.Application.Core.Access in '..\..\src\delphi\Application\Core\RhemAliceFood.Application.Core.Access.pas',
  RhemAliceFood.Application.Core.Random in '..\..\src\delphi\Application\Core\RhemAliceFood.Application.Core.Random.pas',
  RhemAliceFood.Application.Identity.AuthenticateSession in '..\..\src\delphi\Application\Identity\RhemAliceFood.Application.Identity.AuthenticateSession.pas',
  RhemAliceFood.Application.Identity.BootstrapAdministrator in '..\..\src\delphi\Application\Identity\RhemAliceFood.Application.Identity.BootstrapAdministrator.pas',
  RhemAliceFood.Application.Identity.Credentials in '..\..\src\delphi\Application\Identity\RhemAliceFood.Application.Identity.Credentials.pas',
  RhemAliceFood.Application.Identity.Ports in '..\..\src\delphi\Application\Identity\RhemAliceFood.Application.Identity.Ports.pas',
  RhemAliceFood.Application.Identity.RecoverAdministrator in '..\..\src\delphi\Application\Identity\RhemAliceFood.Application.Identity.RecoverAdministrator.pas',
  RhemAliceFood.Application.Identity.SignIn in '..\..\src\delphi\Application\Identity\RhemAliceFood.Application.Identity.SignIn.pas',
  RhemAliceFood.Application.Identity.SignOut in '..\..\src\delphi\Application\Identity\RhemAliceFood.Application.Identity.SignOut.pas',
  RhemAliceFood.Application.Identity.Types in '..\..\src\delphi\Application\Identity\RhemAliceFood.Application.Identity.Types.pas',
  RhemAliceFood.Infrastructure.Security.Sodium in '..\..\src\delphi\Infrastructure\Security\RhemAliceFood.Infrastructure.Security.Sodium.pas';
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
