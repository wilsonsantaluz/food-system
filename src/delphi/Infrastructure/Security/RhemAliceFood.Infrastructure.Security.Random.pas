unit RhemAliceFood.Infrastructure.Security.Random;

// Aleatoriedade criptográfica para credenciais emitidas pelo servidor (PIN do garçom e segredo
// local do HMAC). Usa o gerador do sistema (BCryptGenRandom); nunca Random/RandomRange.

interface

uses
  System.SysUtils, RhemAliceFood.Application.Core.Random;

type
  TSecureRandom = class
  public
    class function Bytes(const ACount: Integer): TBytes; static;
    // Dígitos decimais com rejeição de amostras para não introduzir viés de módulo.
    class function Digits(const ACount: Integer): string; static;
  end;

  TSystemSecureRandom = class(TInterfacedObject, ISecureRandom)
  public
    function Digits(const ACount: Integer): string;
  end;

implementation

uses
  Winapi.Windows;

const
  BCRYPT_USE_SYSTEM_PREFERRED_RNG = $00000002;

function BCryptGenRandom(hAlgorithm: THandle; pbBuffer: PByte; cbBuffer: ULONG; dwFlags: ULONG): NTSTATUS;
  stdcall; external 'bcrypt.dll' name 'BCryptGenRandom';

class function TSecureRandom.Bytes(const ACount: Integer): TBytes;
begin
  if ACount <= 0 then
    Exit(nil);
  SetLength(Result, ACount);
  if BCryptGenRandom(0, @Result[0], ACount, BCRYPT_USE_SYSTEM_PREFERRED_RNG) <> 0 then
    raise EOSError.Create('secure_random_unavailable');
end;

class function TSecureRandom.Digits(const ACount: Integer): string;
var
  Buffer: TBytes;
  Value: Cardinal;
  I: Integer;
begin
  Result := '';
  while Length(Result) < ACount do
  begin
    Buffer := Bytes(4);
    Value := (Cardinal(Buffer[0]) shl 24) or (Cardinal(Buffer[1]) shl 16) or
      (Cardinal(Buffer[2]) shl 8) or Cardinal(Buffer[3]);
    // 4.294.967.295 / 1.000.000 = 4294 amostras completas; o resto é descartado.
    if Value >= 4294000000 then
      Continue;
    I := Value mod 1000000;
    Result := Result + Format('%.6d', [I]);
  end;
  Result := Copy(Result, 1, ACount);
end;

function TSystemSecureRandom.Digits(const ACount: Integer): string;
begin
  Result := TSecureRandom.Digits(ACount);
end;

end.
