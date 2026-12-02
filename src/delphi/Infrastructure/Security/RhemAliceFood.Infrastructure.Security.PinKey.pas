unit RhemAliceFood.Infrastructure.Security.PinKey;

// Fase 9.9: segredo local do HMAC usado para localizar o PIN do garçom sem guardar um hash
// diretamente enumerável do PIN. O arquivo fica ao lado do banco (dados\secrets\pin_hmac.key),
// protegido com DPAPI no escopo da máquina. Backup do diretório de dados preserva o segredo;
// a restauração em OUTRA máquina exige redefinir os PINs (limitação documentada).

interface

uses
  System.SysUtils, System.IOUtils, RhemAliceFood.Application.Services.Security;

type
  TPinLookupKey = class(TInterfacedObject, IPinLookupKey)
  private
    FKey: TBytes;
    FAvailable: Boolean;
    function Protect(const AData: TBytes): TBytes;
    function Unprotect(const AData: TBytes): TBytes;
  public
    constructor Create(const ADataDirectory: string);
    function Hmac(const APin: string): string;
    function Available: Boolean;
  end;

implementation

uses
  Winapi.Windows, System.Hash, RhemAliceFood.Infrastructure.Security.Random;

type
  TDataBlob = record
    cbData: DWORD;
    pbData: PByte;
  end;
  PDataBlob = ^TDataBlob;

const
  CRYPTPROTECT_UI_FORBIDDEN = $1;
  CRYPTPROTECT_LOCAL_MACHINE = $4;
  Entropy: AnsiString = 'RhemAliceFood.PinLookup.v1';
  KeyFileName = 'pin_hmac.key';

function CryptProtectData(pDataIn: PDataBlob; szDataDescr: PWideChar; pOptionalEntropy: PDataBlob;
  pvReserved, pPromptStruct: Pointer; dwFlags: DWORD; pDataOut: PDataBlob): BOOL; stdcall;
  external 'crypt32.dll';
function CryptUnprotectData(pDataIn: PDataBlob; ppszDataDescr: PPWideChar; pOptionalEntropy: PDataBlob;
  pvReserved, pPromptStruct: Pointer; dwFlags: DWORD; pDataOut: PDataBlob): BOOL; stdcall;
  external 'crypt32.dll';

function RunDpapi(const AData: TBytes; const AProtect: Boolean): TBytes;
var
  Input, Output, Extra: TDataBlob;
  Ok: BOOL;
begin
  if Length(AData) = 0 then
    Exit(nil);
  Input.cbData := Length(AData);
  Input.pbData := @AData[0];
  Extra.cbData := Length(Entropy);
  Extra.pbData := PByte(PAnsiChar(Entropy));
  Output := Default(TDataBlob);
  if AProtect then
    Ok := CryptProtectData(@Input, nil, @Extra, nil, nil,
      CRYPTPROTECT_UI_FORBIDDEN or CRYPTPROTECT_LOCAL_MACHINE, @Output)
  else
    Ok := CryptUnprotectData(@Input, nil, @Extra, nil, nil, CRYPTPROTECT_UI_FORBIDDEN, @Output);
  if not Ok then
    RaiseLastOSError;
  try
    SetLength(Result, Output.cbData);
    if Output.cbData > 0 then
      Move(Output.pbData^, Result[0], Output.cbData);
  finally
    LocalFree(HLOCAL(Output.pbData));
  end;
end;

function KeyPath(const ADataDirectory: string): string;
begin
  Result := TPath.Combine(TPath.Combine(ADataDirectory, 'secrets'), KeyFileName);
end;

constructor TPinLookupKey.Create(const ADataDirectory: string);
var
  Path: string;
  Raw: TBytes;
begin
  inherited Create;
  FAvailable := False;
  try
    Path := KeyPath(ADataDirectory);
    if TFile.Exists(Path) then
      FKey := RunDpapi(TFile.ReadAllBytes(Path), False)
    else
    begin
      FKey := TSecureRandom.Bytes(32);
      TDirectory.CreateDirectory(ExtractFileDir(Path));
      TFile.WriteAllBytes(Path, RunDpapi(FKey, True));
    end;
    FAvailable := Length(FKey) >= 16;
  except
    // Sem acesso ao diretório/DPAPI o PIN legado continua válido; os novos PINs exigem a chave.
    FKey := nil;
    FAvailable := False;
  end;
end;

function TPinLookupKey.Available: Boolean;
begin
  Result := FAvailable;
end;

function TPinLookupKey.Hmac(const APin: string): string;
var
  Digest: TBytes;
  I: Integer;
begin
  if not FAvailable then
    Exit('');
  Digest := THashSHA2.GetHMACAsBytes(APin, FKey);
  Result := '';
  for I := 0 to High(Digest) do
    Result := Result + IntToHex(Digest[I], 2);
  Result := LowerCase(Result);
end;

function TPinLookupKey.Protect(const AData: TBytes): TBytes;
begin
  Result := RunDpapi(AData, True);
end;

function TPinLookupKey.Unprotect(const AData: TBytes): TBytes;
begin
  Result := RunDpapi(AData, False);
end;

end.
