unit RhemAliceFood.Setup.Release;

// Manifesto de versões do Setup (publicado por scripts\publish-release.ps1):
//   latest.json      {product, version, published_at, notes, package{file, sha256, size}, setup{...}}
//   latest.json.sig  Base64 da assinatura ECDSA P-256 / SHA-256 (r||s, 64 bytes) dos bytes exatos do json.
// A assinatura é conferida com a chave pública embutida (ReleasePublicKey) pelo CNG do Windows
// (bcrypt.dll), sem DLL extra: um servidor de downloads adulterado não consegue entregar outro
// pacote. Os arquivos baixados só são usados se o SHA-256 e o tamanho baterem com o manifesto.
// Sem VCL nem rede: testado por DUnitX.

interface

uses
  System.SysUtils;

const
  ProductName = 'RhemAlice-Food';
  // BCRYPT_ECCPUBLIC_BLOB (ECS1) da chave de publicação; ver publish-release.ps1 -NewKey.
  ReleasePublicKey = 'RUNTMSAAAAA5GPYUzejNdbNW9nzumRZgrjj3KpIyjArm07j56/N8RAoMU4s0BjJEaHhoE//TtEutl3G5BOWaQ9i+r8wAa5el';
  DefaultReleaseSource = 'https://santaluz.ddns.net/rhemalice-food/';

type
  EReleaseInvalid = class(Exception);

  TReleaseFile = record
    FileName: string;
    Sha256: string;
    Size: Int64;
  end;

  TReleaseManifest = record
    Version: string;
    PublishedAt: string;
    Notes: string;
    Package: TReleaseFile;
    Setup: TReleaseFile;
  end;

  TRelease = class
  public
    // Confere a assinatura (com a chave pública informada) e interpreta o manifesto.
    class function Parse(const AManifest: TBytes; const ASignatureBase64: string;
      const APublicKeyBase64: string = ReleasePublicKey): TReleaseManifest; static;
    class function VerifySignature(const AData: TBytes; const ASignatureBase64, APublicKeyBase64: string): Boolean; static;
    // -1, 0, 1 comparando major.minor.patch numericamente; versão inválida conta como 0.0.0.
    class function CompareVersions(const A, B: string): Integer; static;
    class function IsValidVersion(const AVersion: string): Boolean; static;
    // Nome de arquivo simples (sem pasta, sem "..").
    class function IsSafeFileName(const AName: string): Boolean; static;
    class function Sha256Hex(const AData: TBytes): string; overload; static;
    class function FileSha256Hex(const AFileName: string): string; static;
    // URL do arquivo dentro da origem (pasta http(s) terminada ou não em "/").
    class function FileUrl(const ASource, AFileName: string): string; static;
  end;

implementation

uses
  Winapi.Windows, System.Classes, System.JSON, System.Hash, System.NetEncoding;

type
  BCRYPT_HANDLE = Pointer;

const
  BCrypt = 'bcrypt.dll';

function BCryptOpenAlgorithmProvider(out phAlgorithm: BCRYPT_HANDLE; pszAlgId, pszImplementation: PWideChar;
  dwFlags: ULONG): LongInt; stdcall; external BCrypt;
function BCryptCloseAlgorithmProvider(hAlgorithm: BCRYPT_HANDLE; dwFlags: ULONG): LongInt; stdcall; external BCrypt;
function BCryptImportKeyPair(hAlgorithm, hImportKey: BCRYPT_HANDLE; pszBlobType: PWideChar; out phKey: BCRYPT_HANDLE;
  pbInput: PByte; cbInput, dwFlags: ULONG): LongInt; stdcall; external BCrypt;
function BCryptVerifySignature(hKey: BCRYPT_HANDLE; pPaddingInfo: Pointer; pbHash: PByte; cbHash: ULONG;
  pbSignature: PByte; cbSignature, dwFlags: ULONG): LongInt; stdcall; external BCrypt;
function BCryptDestroyKey(hKey: BCRYPT_HANDLE): LongInt; stdcall; external BCrypt;

function HexOf(const ABytes: TBytes): string;
var
  B: Byte;
begin
  Result := '';
  for B in ABytes do
    Result := Result + LowerCase(IntToHex(B, 2));
end;

class function TRelease.Sha256Hex(const AData: TBytes): string;
var
  Hash: THashSHA2;
begin
  Hash := THashSHA2.Create(THashSHA2.TSHA2Version.SHA256);
  Hash.Update(AData);
  Result := HexOf(Hash.HashAsBytes);
end;

class function TRelease.FileSha256Hex(const AFileName: string): string;
begin
  Result := LowerCase(THashSHA2.GetHashStringFromFile(AFileName, THashSHA2.TSHA2Version.SHA256));
end;

class function TRelease.VerifySignature(const AData: TBytes; const ASignatureBase64, APublicKeyBase64: string): Boolean;
var
  Algorithm, Key: BCRYPT_HANDLE;
  Blob, Signature, Digest: TBytes;
  Hash: THashSHA2;
begin
  Result := False;
  try
    Blob := TNetEncoding.Base64.DecodeStringToBytes(APublicKeyBase64);
    Signature := TNetEncoding.Base64.DecodeStringToBytes(Trim(ASignatureBase64));
  except
    Exit;
  end;
  // ECS1 + tamanho 32 + X + Y; assinatura P-256 em r||s.
  if (Length(Blob) <> 72) or (Length(Signature) <> 64) then
    Exit;
  Hash := THashSHA2.Create(THashSHA2.TSHA2Version.SHA256);
  Hash.Update(AData);
  Digest := Hash.HashAsBytes;
  if BCryptOpenAlgorithmProvider(Algorithm, 'ECDSA_P256', nil, 0) <> 0 then
    raise EReleaseInvalid.Create('ECDSA P-256 indisponível no Windows.');
  try
    if BCryptImportKeyPair(Algorithm, nil, 'ECCPUBLICBLOB', Key, @Blob[0], Length(Blob), 0) <> 0 then
      Exit;
    try
      Result := BCryptVerifySignature(Key, nil, @Digest[0], Length(Digest), @Signature[0], Length(Signature), 0) = 0;
    finally
      BCryptDestroyKey(Key);
    end;
  finally
    BCryptCloseAlgorithmProvider(Algorithm, 0);
  end;
end;

class function TRelease.IsValidVersion(const AVersion: string): Boolean;
var
  Parts: TArray<string>;
  Part: string;
  Value: Integer;
begin
  Parts := AVersion.Split(['.']);
  Result := Length(Parts) = 3;
  for Part in Parts do
    Result := Result and (Part <> '') and TryStrToInt(Part, Value) and (Value >= 0) and (Part = IntToStr(Value));
end;

class function TRelease.CompareVersions(const A, B: string): Integer;

  function Part(const AVersion: string; const AIndex: Integer): Integer;
  begin
    if not IsValidVersion(AVersion) then
      Exit(0);
    Result := StrToInt(AVersion.Split(['.'])[AIndex]);
  end;

var
  I: Integer;
begin
  for I := 0 to 2 do
  begin
    Result := Part(A, I) - Part(B, I);
    if Result <> 0 then
      Exit(Ord(Result > 0) * 2 - 1);
  end;
  Result := 0;
end;

class function TRelease.IsSafeFileName(const AName: string): Boolean;
var
  C: Char;
begin
  Result := (AName <> '') and (AName <> '.') and (Pos('..', AName) = 0) and (Length(AName) <= 120);
  for C in AName do
    Result := Result and CharInSet(C, ['A'..'Z', 'a'..'z', '0'..'9', '.', '-', '_']);
end;

class function TRelease.FileUrl(const ASource, AFileName: string): string;
begin
  Result := ASource;
  if not Result.EndsWith('/') then
    Result := Result + '/';
  Result := Result + AFileName;
end;

class function TRelease.Parse(const AManifest: TBytes; const ASignatureBase64, APublicKeyBase64: string): TReleaseManifest;
var
  Json: TJSONValue;
  Root: TJSONObject;

  function ReadFile(const AName: string): TReleaseFile;
  var
    Item: TJSONObject;
  begin
    if not (Root.GetValue(AName) is TJSONObject) then
      raise EReleaseInvalid.CreateFmt('Manifesto sem "%s".', [AName]);
    Item := TJSONObject(Root.GetValue(AName));
    Result.FileName := Item.GetValue<string>('file', '');
    Result.Sha256 := LowerCase(Item.GetValue<string>('sha256', ''));
    Result.Size := Item.GetValue<Int64>('size', -1);
    if not IsSafeFileName(Result.FileName) or (Length(Result.Sha256) <> 64) or (Result.Size <= 0) then
      raise EReleaseInvalid.CreateFmt('Arquivo "%s" do manifesto inválido.', [AName]);
  end;

begin
  if not VerifySignature(AManifest, ASignatureBase64, APublicKeyBase64) then
    raise EReleaseInvalid.Create('Assinatura do manifesto inválida: a versão não veio do RhemAlice-Food.');
  Json := TJSONObject.ParseJSONValue(AManifest, 0);
  if not (Json is TJSONObject) then
  begin
    Json.Free;
    raise EReleaseInvalid.Create('Manifesto ilegível.');
  end;
  Root := TJSONObject(Json);
  try
    if Root.GetValue<string>('product', '') <> ProductName then
      raise EReleaseInvalid.Create('Manifesto de outro produto.');
    Result.Version := Root.GetValue<string>('version', '');
    if not IsValidVersion(Result.Version) then
      raise EReleaseInvalid.Create('Versão do manifesto inválida.');
    Result.PublishedAt := Root.GetValue<string>('published_at', '');
    Result.Notes := Root.GetValue<string>('notes', '');
    Result.Package := ReadFile('package');
    Result.Setup := ReadFile('setup');
  finally
    Root.Free;
  end;
end;

end.
