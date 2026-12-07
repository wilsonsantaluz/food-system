unit RhemAliceFood.Infrastructure.Security.Sodium;

interface

uses
  System.SysUtils, System.SyncObjs, Winapi.Windows, RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports;

type
  ENativeCryptoUnavailable = class(Exception);

  TSodiumCrypto = class(TInterfacedObject, IPasswordHasher, ITokenGenerator)
  private type
    TInit = function: Integer; cdecl;
    TVersion = function: PAnsiChar; cdecl;
    THash = function(AOut: PAnsiChar; const APassword: PAnsiChar; ALength,
      AOperations: UInt64; AMemory: NativeUInt; AAlgorithm: Integer): Integer; cdecl;
    TVerify = function(const AHash, APassword: PAnsiChar; ALength: UInt64): Integer; cdecl;
    TRandom = procedure(AOut: Pointer; ALength: NativeUInt); cdecl;
    TZero = procedure(AOut: Pointer; ALength: NativeUInt); cdecl;
  private
    FModule: HMODULE;
    FHash: THash;
    FVerify: TVerify;
    FRandom: TRandom;
    FZero: TZero;
    FVersion: string;
    FGate: TSemaphore;
    function LoadFunction(const AName: AnsiString): Pointer;
  public
    const MemoryBytes = 64 * 1024 * 1024;
    const Operations = 3;
    constructor Create(const AAbsoluteLibraryPath: string);
    destructor Destroy; override;
    function HashPassword(const APassword: string): string;
    function VerifyPassword(const AHash, APassword: string): Boolean;
    function NewToken: string;
    property Version: string read FVersion;
  end;

implementation

uses
  System.IOUtils;

function TSodiumCrypto.LoadFunction(const AName: AnsiString): Pointer;
begin
  Result := GetProcAddress(FModule, PAnsiChar(AName));
  if Result = nil then raise ENativeCryptoUnavailable.Create('Export libsodium indisponivel: ' + string(AName));
end;

constructor TSodiumCrypto.Create(const AAbsoluteLibraryPath: string);
const
  SearchLibraryDirectory = $00000100;
  SearchSystemDirectory = $00000800;
var
  Init: TInit;
  VersionFunction: TVersion;
begin
  inherited Create;
  if not TPath.IsPathRooted(AAbsoluteLibraryPath) or
    (ExtractFileDrive(AAbsoluteLibraryPath) = '') or
    (Length(AAbsoluteLibraryPath) <= Length(ExtractFileDrive(AAbsoluteLibraryPath))) or
    not CharInSet(AAbsoluteLibraryPath[Length(ExtractFileDrive(AAbsoluteLibraryPath)) + 1], ['\', '/']) then
    raise ENativeCryptoUnavailable.Create('libsodium exige caminho absoluto.');
  FModule := LoadLibraryEx(PChar(AAbsoluteLibraryPath), 0,
    SearchLibraryDirectory or SearchSystemDirectory);
  if FModule = 0 then raise ENativeCryptoUnavailable.Create('libsodium Win32 indisponivel; autenticacao bloqueada.');
  Init := TInit(LoadFunction('sodium_init'));
  VersionFunction := TVersion(LoadFunction('sodium_version_string'));
  if Init() < 0 then raise ENativeCryptoUnavailable.Create('Inicializacao criptografica falhou.');
  FVersion := string(AnsiString(VersionFunction()));
  if FVersion <> '1.0.22' then raise ENativeCryptoUnavailable.Create('Versao libsodium nao qualificada: ' + FVersion);
  FHash := THash(LoadFunction('crypto_pwhash_str_alg'));
  FVerify := TVerify(LoadFunction('crypto_pwhash_str_verify'));
  FRandom := TRandom(LoadFunction('randombytes_buf'));
  FZero := TZero(LoadFunction('sodium_memzero'));
  FGate := TSemaphore.Create(nil, 2, 2, '');
end;

destructor TSodiumCrypto.Destroy;
begin
  FGate.Free;
  if FModule <> 0 then FreeLibrary(FModule);
  inherited;
end;

function TSodiumCrypto.HashPassword(const APassword: string): string;
var
  Password: TBytes;
  Buffer: array[0..127] of AnsiChar;
begin
  if FGate.WaitFor(0) <> wrSignaled then raise ESecurityBusy.Create('argon2_capacity_reached');
  try
  Password := TEncoding.UTF8.GetBytes(APassword + #0);
  FillChar(Buffer, SizeOf(Buffer), 0);
  try
    // Explicit Argon2id v1.3 (algorithm 2), not the changeable library default.
    if FHash(@Buffer[0], PAnsiChar(@Password[0]), Length(Password) - 1, Operations, MemoryBytes, 2) <> 0 then
      raise ENativeCryptoUnavailable.Create('Argon2id nao concluiu; nenhuma credencial foi gerada.');
    Result := string(AnsiString(PAnsiChar(@Buffer[0])));
  finally
    FZero(@Password[0], Length(Password));
    FZero(@Buffer[0], SizeOf(Buffer));
  end;
  finally FGate.Release; end;
end;

function TSodiumCrypto.VerifyPassword(const AHash, APassword: string): Boolean;
var
  Hash: AnsiString;
  Password: TBytes;
begin
  // Only the currently measured parameter set is accepted. A policy change
  // must deliberately support and test legacy parameters, not silently weaken them.
  if not AHash.StartsWith('$argon2id$v=19$m=65536,t=3,p=1$') or
    (Length(AHash) >= 128) or (Pos(#0, AHash) > 0) then Exit(False);
  if FGate.WaitFor(0) <> wrSignaled then raise ESecurityBusy.Create('argon2_capacity_reached');
  try
  Hash := AnsiString(AHash);
  Password := TEncoding.UTF8.GetBytes(APassword + #0);
  try
    Result := FVerify(PAnsiChar(Hash), PAnsiChar(@Password[0]), Length(Password) - 1) = 0;
  finally
    FZero(@Password[0], Length(Password));
  end;
  finally FGate.Release; end;
end;

function TSodiumCrypto.NewToken: string;
const Hex: array[0..15] of Char = '0123456789abcdef';
var
  Bytes: array[0..31] of Byte;
  I: Integer;
begin
  try
    FRandom(@Bytes[0], SizeOf(Bytes));
    SetLength(Result, 64);
    for I := 0 to High(Bytes) do
    begin
      Result[I * 2 + 1] := Hex[Bytes[I] shr 4];
      Result[I * 2 + 2] := Hex[Bytes[I] and 15];
    end;
  finally FZero(@Bytes[0], SizeOf(Bytes)); end;
end;

end.
