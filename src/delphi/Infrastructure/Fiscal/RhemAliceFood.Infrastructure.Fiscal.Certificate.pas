unit RhemAliceFood.Infrastructure.Fiscal.Certificate;

// Leitura do certificado A1 (PFX) com a API nativa do Windows (crypt32), sem gravar a chave
// em nenhum repositório do sistema (PKCS12_NO_PERSIST_KEY). Confere a senha e devolve o titular,
// o CNPJ (padrão ICP-Brasil "NOME:CNPJ" no CN) e a validade em UTC.

interface

uses
  System.SysUtils, RhemAliceFood.Application.Services.FiscalSettings;

type
  TWindowsCertificateInspector = class(TInterfacedObject, ICertificateInspector)
  public
    function Inspect(const APfx: TBytes; const APassword: string): TCertificateInfo;
  end;

implementation

uses
  Winapi.Windows, System.RegularExpressions, System.DateUtils;

type
  TCryptBlob = record
    cbData: DWORD;
    pbData: PByte;
  end;
  PCryptBlob = ^TCryptBlob;

  TCertInfo = record
    dwVersion: DWORD;
    SerialNumber: TCryptBlob;
    SignatureAlgorithmOid: PAnsiChar;
    SignatureAlgorithmParameters: TCryptBlob;
    Issuer: TCryptBlob;
    NotBefore: TFileTime;
    NotAfter: TFileTime;
  end;
  PCertInfo = ^TCertInfo;

  TCertContext = record
    dwCertEncodingType: DWORD;
    pbCertEncoded: PByte;
    cbCertEncoded: DWORD;
    pCertInfo: PCertInfo;
    hCertStore: THandle;
  end;
  PCertContext = ^TCertContext;

const
  PKCS12_NO_PERSIST_KEY = $00008000;
  CERT_NAME_SIMPLE_DISPLAY_TYPE = 4;

function PFXImportCertStore(pPFX: PCryptBlob; szPassword: PWideChar; dwFlags: DWORD): THandle; stdcall;
  external 'crypt32.dll';
function CertEnumCertificatesInStore(hCertStore: THandle; pPrevCertContext: PCertContext): PCertContext; stdcall;
  external 'crypt32.dll';
function CertGetNameStringW(pCertContext: PCertContext; dwType, dwFlags: DWORD; pvTypePara: Pointer;
  pszNameString: PWideChar; cchNameString: DWORD): DWORD; stdcall; external 'crypt32.dll';
function CertFreeCertificateContext(pCertContext: PCertContext): BOOL; stdcall; external 'crypt32.dll';
function CertCloseStore(hCertStore: THandle; dwFlags: DWORD): BOOL; stdcall; external 'crypt32.dll';

function DisplayName(const AContext: PCertContext): string;
var
  Buffer: array[0..511] of WideChar;
begin
  CertGetNameStringW(AContext, CERT_NAME_SIMPLE_DISPLAY_TYPE, 0, nil, @Buffer[0], Length(Buffer));
  Result := Buffer;
end;

function TWindowsCertificateInspector.Inspect(const APfx: TBytes; const APassword: string): TCertificateInfo;
var
  Blob: TCryptBlob;
  Store: THandle;
  Context: PCertContext;
  Name: string;
  Match: TMatch;
  Expires: TSystemTime;
begin
  if Length(APfx) = 0 then
    raise ECertificateInvalid.Create('invalid_certificate');
  Blob.cbData := Length(APfx);
  Blob.pbData := @APfx[0];
  Store := PFXImportCertStore(@Blob, PWideChar(APassword), PKCS12_NO_PERSIST_KEY);
  if Store = 0 then
  begin
    if GetLastError = ERROR_INVALID_PASSWORD then
      raise ECertificateInvalid.Create('invalid_certificate_password');
    raise ECertificateInvalid.Create('invalid_certificate');
  end;
  try
    Result := Default(TCertificateInfo);
    Context := CertEnumCertificatesInStore(Store, nil);
    while Context <> nil do
    begin
      Name := DisplayName(Context);
      Match := TRegEx.Match(Name, ':(\d{14})$');
      // Certificado do titular (e-CNPJ); a cadeia (AC) não tem CNPJ no nome.
      if Match.Success or (Result.Subject = '') then
      begin
        Result.Subject := Name;
        if Match.Success then
          Result.Document := Match.Groups[1].Value;
        FileTimeToSystemTime(Context.pCertInfo.NotAfter, Expires);
        Result.ExpiresAt := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss".000Z"', SystemTimeToDateTime(Expires));
        if Match.Success then
        begin
          CertFreeCertificateContext(Context);
          Break;
        end;
      end;
      Context := CertEnumCertificatesInStore(Store, Context);
    end;
  finally
    CertCloseStore(Store, 0);
  end;
  if Result.Subject = '' then
    raise ECertificateInvalid.Create('invalid_certificate');
  if Result.Document = '' then
    raise ECertificateInvalid.Create('certificate_without_cnpj');
end;

end.
