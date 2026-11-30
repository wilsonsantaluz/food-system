unit RhemAliceFood.Infrastructure.Security.Dpapi;

// Segredos fiscais em repouso cifrados com DPAPI no escopo da MÁQUINA (CryptProtectData,
// CRYPTPROTECT_LOCAL_MACHINE): o serviço (LocalSystem) e o console decifram na mesma máquina.
// Consequência operacional: um banco copiado para outra máquina exige reenviar o certificado
// e o CSC. A entropia fixa separa estes blobs de outros usos de DPAPI.

interface

uses
  System.SysUtils, RhemAliceFood.Application.Services.FiscalSettings;

type
  TDpapiVault = class(TInterfacedObject, ISecretVault)
  public
    function Protect(const AData: TBytes): TBytes;
    function Unprotect(const AData: TBytes): TBytes;
  end;

implementation

uses
  Winapi.Windows;

type
  TDataBlob = record
    cbData: DWORD;
    pbData: PByte;
  end;
  PDataBlob = ^TDataBlob;

const
  CRYPTPROTECT_UI_FORBIDDEN = $1;
  CRYPTPROTECT_LOCAL_MACHINE = $4;
  Entropy: AnsiString = 'RhemAliceFood.Fiscal.v1';

function CryptProtectData(pDataIn: PDataBlob; szDataDescr: PWideChar; pOptionalEntropy: PDataBlob;
  pvReserved, pPromptStruct: Pointer; dwFlags: DWORD; pDataOut: PDataBlob): BOOL; stdcall;
  external 'crypt32.dll';
function CryptUnprotectData(pDataIn: PDataBlob; ppszDataDescr: PPWideChar; pOptionalEntropy: PDataBlob;
  pvReserved, pPromptStruct: Pointer; dwFlags: DWORD; pDataOut: PDataBlob): BOOL; stdcall;
  external 'crypt32.dll';

function Run(const AData: TBytes; const AProtect: Boolean): TBytes;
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

function TDpapiVault.Protect(const AData: TBytes): TBytes;
begin
  Result := Run(AData, True);
end;

function TDpapiVault.Unprotect(const AData: TBytes): TBytes;
begin
  Result := Run(AData, False);
end;

end.
