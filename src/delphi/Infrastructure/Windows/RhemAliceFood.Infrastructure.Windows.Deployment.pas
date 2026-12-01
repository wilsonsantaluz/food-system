unit RhemAliceFood.Infrastructure.Windows.Deployment;

// Fatos do Windows para o diagnóstico de implantação (Fase 9.6, ADR-0018). Somente leitura:
//  - serviço do Windows (SCM);
//  - associação do certificado TLS à porta HTTPS no HTTP.sys (netsh http show sslcert) e o
//    certificado correspondente em LocalMachine\<repositório> (assunto, emissor, validade, nomes);
//  - regras de entrada do Firewall do Windows (HNetCfg.FwPolicy2) que liberam as portas;
//  - nome do computador e IPv4 da rede local.
// Nenhuma função altera o sistema; quem instala/remove é scripts\install-server.ps1.
// Falha ao consultar um item vira "não verificado", nunca exceção para o cliente.

interface

uses
  System.SysUtils;

type
  TServiceProbe = record
    Installed: Boolean;
    State: string; // running | stopped | start_pending | stop_pending | paused | not_installed | unknown
  end;

  TCertificateProbe = record
    Bound: Boolean;
    Found: Boolean;
    Thumbprint: string;
    StoreName: string;
    Subject: string;
    Issuer: string;
    NotAfter: TDateTime; // UTC
    DnsNames: TArray<string>;
  end;

  TFirewallProbe = record
    Checked: Boolean;
    HttpOpen: Boolean;
    HttpsOpen: Boolean;
  end;

  TWindowsDeploymentProbe = class
  public
    class function Service(const AName: string): TServiceProbe; static;
    class function Certificate(const AHttpsPort: Word): TCertificateProbe; static;
    class function Firewall(const AHttpPort, AHttpsPort: Word): TFirewallProbe; static;
    class function HostName: string; static;
    class function Addresses: TArray<string>; static;
  end;

implementation

uses
  Winapi.Windows, Winapi.WinSvc, Winapi.Winsock2, Winapi.ActiveX, System.Win.ComObj, System.Variants;

{ ---- HTTP.sys: configuração SSL ---------------------------------------------------------- }

type
  THttpApiVersion = packed record
    Major, Minor: Word;
  end;

  THttpServiceConfigSslKey = record
    pIpPort: PSockAddr;
  end;

  THttpServiceConfigSslQuery = record
    QueryDesc: Integer;
    KeyDesc: THttpServiceConfigSslKey;
    dwToken: DWORD;
  end;

  THttpServiceConfigSslParam = record
    SslHashLength: ULONG;
    pSslHash: PByte;
    AppId: TGUID;
    pSslCertStoreName: PWideChar;
    DefaultCertCheckMode: DWORD;
    DefaultRevocationFreshnessTime: DWORD;
    DefaultRevocationUrlRetrievalTimeout: DWORD;
    pDefaultSslCtlIdentifier: PWideChar;
    pDefaultSslCtlStoreName: PWideChar;
    DefaultFlags: DWORD;
  end;

  PHttpServiceConfigSslSet = ^THttpServiceConfigSslSet;
  THttpServiceConfigSslSet = record
    KeyDesc: THttpServiceConfigSslKey;
    ParamDesc: THttpServiceConfigSslParam;
  end;

const
  HttpApi = 'httpapi.dll';
  HTTP_INITIALIZE_CONFIG = 2;
  HttpServiceConfigSSLCertInfo = 1;
  HttpServiceConfigQueryExact = 0;

function HttpInitializeConfig(Version: THttpApiVersion; Flags: ULONG; Reserved: Pointer): ULONG; stdcall;
  external HttpApi name 'HttpInitialize';
function HttpTerminateConfig(Flags: ULONG; Reserved: Pointer): ULONG; stdcall;
  external HttpApi name 'HttpTerminate';
function HttpQueryServiceConfiguration(ServiceHandle: THandle; ConfigId: Integer; pInput: Pointer;
  InputLength: ULONG; pOutput: Pointer; OutputLength: ULONG; var ReturnLength: ULONG;
  pOverlapped: POverlapped): ULONG; stdcall; external HttpApi;

{ ---- CryptoAPI (crypt32) ------------------------------------------------------------------ }

type
  TCryptBlob = record
    cbData: DWORD;
    pbData: PByte;
  end;

  TCryptAlgorithmIdentifier = record
    pszObjId: PAnsiChar;
    Parameters: TCryptBlob;
  end;

  PCertInfoHead = ^TCertInfoHead;
  TCertInfoHead = record // início de CERT_INFO: só os campos usados
    dwVersion: DWORD;
    SerialNumber: TCryptBlob;
    SignatureAlgorithm: TCryptAlgorithmIdentifier;
    Issuer: TCryptBlob;
    NotBefore: TFileTime;
    NotAfter: TFileTime;
  end;

  PCertContext = ^TCertContext;
  TCertContext = record
    dwCertEncodingType: DWORD;
    pbCertEncoded: PByte;
    cbCertEncoded: DWORD;
    pCertInfo: PCertInfoHead;
    hCertStore: Pointer;
  end;

const
  Crypt32 = 'crypt32.dll';
  CERT_STORE_PROV_SYSTEM_W = PAnsiChar(10);
  CERT_SYSTEM_STORE_LOCAL_MACHINE = $00020000;
  CERT_STORE_READONLY_FLAG = $00008000;
  CERT_STORE_OPEN_EXISTING_FLAG = $00004000;
  X509_ASN_ENCODING = $00000001;
  PKCS_7_ASN_ENCODING = $00010000;
  CERT_FIND_SHA1_HASH = $00010000;
  CERT_NAME_SIMPLE_DISPLAY_TYPE = 4;
  CERT_NAME_DNS_TYPE = 6;
  CERT_NAME_ISSUER_FLAG = 1;
  CERT_NAME_SEARCH_ALL_NAMES_FLAG = 2;

function CertOpenStore(lpszStoreProvider: PAnsiChar; dwEncodingType: DWORD; hCryptProv: THandle;
  dwFlags: DWORD; pvPara: Pointer): Pointer; stdcall; external Crypt32;
function CertCloseStore(hCertStore: Pointer; dwFlags: DWORD): BOOL; stdcall; external Crypt32;
function CertFindCertificateInStore(hCertStore: Pointer; dwCertEncodingType, dwFindFlags, dwFindType: DWORD;
  pvFindPara: Pointer; pPrevCertContext: PCertContext): PCertContext; stdcall; external Crypt32;
function CertFreeCertificateContext(pCertContext: PCertContext): BOOL; stdcall; external Crypt32;
function CertGetNameStringW(pCertContext: PCertContext; dwType, dwFlags: DWORD; pvTypePara: Pointer;
  pszNameString: PWideChar; cchNameString: DWORD): DWORD; stdcall; external Crypt32;

function HexText(const AData: PByte; const ALength: Integer): string;
var
  I: Integer;
begin
  Result := '';
  for I := 0 to ALength - 1 do
    Result := Result + IntToHex(PByte(NativeUInt(AData) + NativeUInt(I))^, 2);
end;

function CertName(const AContext: PCertContext; const AType, AFlags: DWORD): TArray<string>;
var
  Size: DWORD;
  Buffer: TArray<WideChar>;
  Start, I: Integer;
  Name: string;
begin
  Result := nil;
  Size := CertGetNameStringW(AContext, AType, AFlags, nil, nil, 0);
  if Size <= 1 then
    Exit;
  SetLength(Buffer, Size);
  CertGetNameStringW(AContext, AType, AFlags, nil, @Buffer[0], Size);
  // Lista separada por #0 (com CERT_NAME_SEARCH_ALL_NAMES_FLAG) terminada por #0#0.
  Start := 0;
  for I := 0 to Integer(Size) - 1 do
    if Buffer[I] = #0 then
    begin
      if I > Start then
      begin
        SetString(Name, PWideChar(@Buffer[Start]), I - Start);
        Result := Result + [Name];
      end;
      Start := I + 1;
    end;
end;

function FileTimeToUtc(const ATime: TFileTime): TDateTime;
var
  System_: TSystemTime;
begin
  if FileTimeToSystemTime(ATime, System_) then
    Result := SystemTimeToDateTime(System_)
  else
    Result := 0;
end;

procedure ReadCertificate(var AProbe: TCertificateProbe; const AHash: PByte; const AHashLength: Integer);
var
  Store: Pointer;
  Blob: TCryptBlob;
  Context: PCertContext;
  Names: TArray<string>;
begin
  Store := CertOpenStore(CERT_STORE_PROV_SYSTEM_W, 0, 0,
    CERT_SYSTEM_STORE_LOCAL_MACHINE or CERT_STORE_READONLY_FLAG or CERT_STORE_OPEN_EXISTING_FLAG,
    PWideChar(AProbe.StoreName));
  if Store = nil then
    Exit;
  try
    Blob.cbData := AHashLength;
    Blob.pbData := AHash;
    Context := CertFindCertificateInStore(Store, X509_ASN_ENCODING or PKCS_7_ASN_ENCODING, 0, CERT_FIND_SHA1_HASH,
      @Blob, nil);
    if Context = nil then
      Exit;
    try
      AProbe.Found := True;
      Names := CertName(Context, CERT_NAME_SIMPLE_DISPLAY_TYPE, 0);
      if Length(Names) > 0 then
        AProbe.Subject := Names[0];
      Names := CertName(Context, CERT_NAME_SIMPLE_DISPLAY_TYPE, CERT_NAME_ISSUER_FLAG);
      if Length(Names) > 0 then
        AProbe.Issuer := Names[0];
      AProbe.DnsNames := CertName(Context, CERT_NAME_DNS_TYPE, CERT_NAME_SEARCH_ALL_NAMES_FLAG);
      AProbe.NotAfter := FileTimeToUtc(Context.pCertInfo.NotAfter);
    finally
      CertFreeCertificateContext(Context);
    end;
  finally
    CertCloseStore(Store, 0);
  end;
end;

class function TWindowsDeploymentProbe.Certificate(const AHttpsPort: Word): TCertificateProbe;
var
  Version: THttpApiVersion;
  Address: TSockAddrIn;
  Query: THttpServiceConfigSslQuery;
  Buffer: TBytes;
  Needed: ULONG;
  Status: ULONG;
  SslSet: PHttpServiceConfigSslSet;
begin
  Result := Default(TCertificateProbe);
  if AHttpsPort = 0 then
    Exit;
  Version.Major := 1;
  Version.Minor := 0;
  if HttpInitializeConfig(Version, HTTP_INITIALIZE_CONFIG, nil) <> NO_ERROR then
    Exit;
  try
    FillChar(Address, SizeOf(Address), 0);
    Address.sin_family := AF_INET;
    Address.sin_port := htons(AHttpsPort);
    FillChar(Query, SizeOf(Query), 0);
    Query.QueryDesc := HttpServiceConfigQueryExact;
    Query.KeyDesc.pIpPort := @Address;
    SetLength(Buffer, 4096);
    Needed := 0;
    Status := HttpQueryServiceConfiguration(0, HttpServiceConfigSSLCertInfo, @Query, SizeOf(Query),
      @Buffer[0], Length(Buffer), Needed, nil);
    if Status = ERROR_INSUFFICIENT_BUFFER then
    begin
      SetLength(Buffer, Needed);
      Status := HttpQueryServiceConfiguration(0, HttpServiceConfigSSLCertInfo, @Query, SizeOf(Query),
        @Buffer[0], Length(Buffer), Needed, nil);
    end;
    if Status <> NO_ERROR then
      Exit;
    SslSet := PHttpServiceConfigSslSet(@Buffer[0]);
    Result.Bound := SslSet.ParamDesc.SslHashLength > 0;
    Result.Thumbprint := HexText(SslSet.ParamDesc.pSslHash, SslSet.ParamDesc.SslHashLength);
    if SslSet.ParamDesc.pSslCertStoreName <> nil then
      Result.StoreName := SslSet.ParamDesc.pSslCertStoreName;
    if Result.StoreName = '' then
      Result.StoreName := 'MY';
    if Result.Bound then
      ReadCertificate(Result, SslSet.ParamDesc.pSslHash, SslSet.ParamDesc.SslHashLength);
  finally
    HttpTerminateConfig(HTTP_INITIALIZE_CONFIG, nil);
  end;
end;

{ ---- Serviço ------------------------------------------------------------------------------ }

class function TWindowsDeploymentProbe.Service(const AName: string): TServiceProbe;
var
  Manager, Handle: SC_HANDLE;
  Status: TServiceStatus;
begin
  Result.Installed := False;
  Result.State := 'unknown';
  Manager := OpenSCManager(nil, nil, SC_MANAGER_CONNECT);
  if Manager = 0 then
    Exit;
  try
    Handle := OpenService(Manager, PChar(AName), SERVICE_QUERY_STATUS);
    if Handle = 0 then
    begin
      if GetLastError = ERROR_SERVICE_DOES_NOT_EXIST then
        Result.State := 'not_installed';
      Exit;
    end;
    try
      Result.Installed := True;
      if QueryServiceStatus(Handle, Status) then
        case Status.dwCurrentState of
          SERVICE_RUNNING: Result.State := 'running';
          SERVICE_STOPPED: Result.State := 'stopped';
          SERVICE_START_PENDING: Result.State := 'start_pending';
          SERVICE_STOP_PENDING: Result.State := 'stop_pending';
          SERVICE_PAUSED: Result.State := 'paused';
        end;
    finally
      CloseServiceHandle(Handle);
    end;
  finally
    CloseServiceHandle(Manager);
  end;
end;

{ ---- Firewall ----------------------------------------------------------------------------- }

function PortListed(const AList: string; const APort: Word): Boolean;
var
  Item, Low_, High_: string;
  Separator, First, Last: Integer;
begin
  Result := False;
  for Item in AList.Split([',']) do
  begin
    if Trim(Item) = '*' then
      Exit(True);
    Separator := Pos('-', Item);
    if Separator > 0 then
    begin
      Low_ := Trim(Copy(Item, 1, Separator - 1));
      High_ := Trim(Copy(Item, Separator + 1, MaxInt));
      if TryStrToInt(Low_, First) and TryStrToInt(High_, Last) and (APort >= First) and (APort <= Last) then
        Exit(True);
    end
    else if Trim(Item) = IntToStr(APort) then
      Exit(True);
  end;
end;

class function TWindowsDeploymentProbe.Firewall(const AHttpPort, AHttpsPort: Word): TFirewallProbe;
const
  NET_FW_RULE_DIR_IN = 1;
  NET_FW_ACTION_ALLOW = 1;
  NET_FW_IP_PROTOCOL_TCP = 6;
  NET_FW_IP_PROTOCOL_ANY = 256;
var
  Initialized: HRESULT;
  Policy, Rule: OleVariant;
  Enum: IEnumVARIANT;
  Item: OleVariant;
  Fetched: Cardinal;
  Profiles, Protocol: Integer;
  Ports, Application: string;
begin
  Result := Default(TFirewallProbe);
  Initialized := CoInitializeEx(nil, COINIT_MULTITHREADED);
  try
    try
      Policy := CreateOleObject('HNetCfg.FwPolicy2');
      Profiles := Policy.CurrentProfileTypes;
      Enum := IUnknown(Policy.Rules._NewEnum) as IEnumVARIANT;
      while Enum.Next(1, Item, Fetched) = S_OK do
      begin
        Rule := Item;
        Item := Unassigned;
        if not Rule.Enabled or (Integer(Rule.Direction) <> NET_FW_RULE_DIR_IN) or
          (Integer(Rule.Action) <> NET_FW_ACTION_ALLOW) or ((Integer(Rule.Profiles) and Profiles) = 0) then
          Continue;
        // Contam: regra do próprio RhemAliceFood.Server.exe (qualquer porta) ou regra TCP que cita a
        // porta. Regras de outros programas, serviços ou apps empacotados (Teams, Store: protocolo
        // "qualquer", escopo por pacote) não liberam o servidor e são ignoradas.
        Application := VarToStr(Rule.ApplicationName);
        Protocol := Rule.Protocol;
        if Application <> '' then
        begin
          if not SameText(ExtractFileName(Application), 'RhemAliceFood.Server.exe') or
            ((Protocol <> NET_FW_IP_PROTOCOL_TCP) and (Protocol <> NET_FW_IP_PROTOCOL_ANY)) then
            Continue;
          Ports := '*';
          if Protocol = NET_FW_IP_PROTOCOL_TCP then
            Ports := VarToStr(Rule.LocalPorts);
        end
        else
        begin
          if (Protocol <> NET_FW_IP_PROTOCOL_TCP) or (VarToStr(Rule.ServiceName) <> '') then
            Continue;
          Ports := VarToStr(Rule.LocalPorts);
          if Trim(Ports) = '*' then
            Continue;
        end;
        if PortListed(Ports, AHttpPort) then
          Result.HttpOpen := True;
        if (AHttpsPort <> 0) and PortListed(Ports, AHttpsPort) then
          Result.HttpsOpen := True;
      end;
      Result.Checked := True;
    except
      Result := Default(TFirewallProbe);
    end;
  finally
    Policy := Unassigned;
    Rule := Unassigned;
    if Succeeded(Initialized) then
      CoUninitialize;
  end;
end;

{ ---- Rede --------------------------------------------------------------------------------- }

class function TWindowsDeploymentProbe.HostName: string;
var
  Size: DWORD;
begin
  Size := 0;
  GetComputerNameEx(ComputerNameDnsHostname, nil, Size);
  SetLength(Result, Size);
  if (Size = 0) or not GetComputerNameEx(ComputerNameDnsHostname, PChar(Result), Size) then
    Exit('');
  SetLength(Result, Size);
  Result := LowerCase(Result);
end;

class function TWindowsDeploymentProbe.Addresses: TArray<string>;
type
  PInAddrArray = ^TInAddrArray;
  TInAddrArray = array[0..63] of PInAddr;
var
  Data: TWSAData;
  Name: array[0..255] of AnsiChar;
  Host: PHostEnt;
  List: PInAddrArray;
  I: Integer;
  Address: string;
begin
  Result := nil;
  if WSAStartup($0202, Data) <> 0 then
    Exit;
  try
    if gethostname(@Name[0], SizeOf(Name)) <> 0 then
      Exit;
    Host := gethostbyname(@Name[0]);
    if (Host = nil) or (Host.h_addrtype <> AF_INET) then
      Exit;
    List := PInAddrArray(Host.h_addr_list);
    I := 0;
    while (I <= High(TInAddrArray)) and (List[I] <> nil) do
    begin
      Address := string(AnsiString(inet_ntoa(List[I]^)));
      if not Address.StartsWith('127.') then
        Result := Result + [Address];
      Inc(I);
    end;
  finally
    WSACleanup;
  end;
end;

end.
