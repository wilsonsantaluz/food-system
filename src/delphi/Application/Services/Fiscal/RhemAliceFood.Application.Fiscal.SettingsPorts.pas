unit RhemAliceFood.Application.Fiscal.SettingsPorts;

// Caso de uso: parâmetros fiscais da filial (NFC-e). Mesmo padrão dos cadastros:
// transação curta → autenticação → resolução do escopo → autorização auditada → regra →
// repositório → auditoria → commit. Permissões: fiscal.read (filial) e fiscal.write (empresa).
// O certificado A1 é validado (senha, titular, CNPJ, validade) antes de ser guardado cifrado.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Fiscal.Settings;

type
  // Cifra/decifra segredos em repouso (DPAPI no Windows).
  ISecretVault = interface
    ['{7F3B2E10-55D4-4E6B-8D2C-1A9E0C4B6F31}']
    function Protect(const AData: TBytes): TBytes;
    function Unprotect(const AData: TBytes): TBytes;
  end;

  TCertificateInfo = record
    Subject, Document, ExpiresAt: string;
  end;

  ECertificateInvalid = class(Exception);
  // Alteração de parâmetros existentes sem If-Match (428).
  EFiscalPreconditionRequired = class(Exception);

  // Abre o PFX com a senha e devolve os dados públicos do certificado do titular.
  ICertificateInspector = interface
    ['{2A8C4D61-0E7F-4B3A-9C15-6D2E8F0B7A42}']
    function Inspect(const APfx: TBytes; const APassword: string): TCertificateInfo;
  end;

  // Segredos decifrados só em memória, durante a chamada ao provider.
  TFiscalCredentials = record
    Pfx: TBytes;
    Password, CscToken: string;
  end;

  TFiscalServiceStatus = record
    Code: Integer;           // cStat da SEFAZ (107 = serviço em operação)
    Reason: string;          // xMotivo
    State: string;           // UF consultada
    Production: Boolean;
    ReceivedAt: string;      // dhRecbto
    AverageSeconds: Integer; // tMed
  end;

  // Falha de comunicação/recusa técnica no provider (SEFAZ fora, TLS, tempo esgotado): 502.
  // Detail vai só para o log do servidor; nunca contém certificado, senha ou CSC.
  EFiscalProviderUnavailable = class(Exception)
  private
    FDetail: string;
  public
    constructor Create(const ADetail: string);
    property Detail: string read FDetail;
  end;

  // Erro de montagem ou validação local da NFC-e (dados da nota, XSD): 422 fiscal_build_failed.
  EFiscalBuildFailed = class(Exception);

  // Fase 8: item da NFC-e com a tributação já resolvida (produto → perfil → perfil padrão).
  TNfceItem = record
    Code, Description, Ncm, Cest, Cfop, UnitCode, Origin, IcmsCst, PisCst, CofinsCst: string;
    Quantity: Integer;
    UnitPriceCents, TotalCents, DiscountCents, OtherCents: Int64;
    IcmsRateBps, PisRateBps, CofinsRateBps: Integer;
  end;

  TNfcePayment = record
    FiscalCode, Description: string; // tPag; a descrição vai em xPag quando tPag = 99
    // Grupo card da NFC-e, só para pagamento integrado confirmado pelo provedor.
    Integrated: Boolean;
    AcquirerDocument, Brand, Authorization: string;
    AmountCents: Int64;
  end;

  // Tudo o que a nota precisa, montado pelo serviço; o provider só traduz para o layout.
  TNfceRequest = record
    Cnpj: string;
    Number, Series: Integer;
    IssuedAt: TDateTime;
    // Contingência offline (tpEmis 9): dhCont e xJust.
    Contingency: Boolean;
    ContingencyAt: TDateTime;
    ContingencyReason: string;
    // Entrega em domicílio muda o indicador de presença (indPres 4).
    HomeDelivery: Boolean;
    CustomerDocument, AdditionalInfo: string;
    Items: TArray<TNfceItem>;
    Payments: TArray<TNfcePayment>;
    ProductsCents, DiscountCents, OtherCents, TotalCents, ChangeCents: Int64;
  end;

  // XML assinado (e validado no XSD), pronto para transmitir ou imprimir em contingência.
  TNfceDocument = record
    AccessKey, Xml, QrCode, ConsultUrl: string;
  end;

  // Resposta da SEFAZ (autorização, consulta, evento ou inutilização).
  TFiscalReply = record
    Code: Integer;          // cStat
    Reason: string;         // xMotivo
    Protocol: string;       // nProt
    AccessKey: string;
    ReceivedAt: string;     // dhRecbto (ISO, UTC)
    Xml: string;            // nfeProc autorizado, ou o retorno do evento/inutilização
  end;

  // Emissor de documentos fiscais (ACBr na Infrastructure; simulado nos testes).
  // Métodos de rede levantam EFiscalProviderUnavailable em falha de comunicação.
  IFiscalProvider = interface
    ['{5B9E2D47-0C81-4F3A-9E62-8D1A7C4B3F90}']
    function ServiceStatus(const ASettings: TFiscalSettings; const ACredentials: TFiscalCredentials): TFiscalServiceStatus;
    // Monta, assina e valida a NFC-e (local, sem rede).
    function BuildNfce(const ASettings: TFiscalSettings; const ACredentials: TFiscalCredentials;
      const ARequest: TNfceRequest): TNfceDocument;
    function TransmitNfce(const ASettings: TFiscalSettings; const ACredentials: TFiscalCredentials;
      const AXml: string): TFiscalReply;
    function ConsultNfce(const ASettings: TFiscalSettings; const ACredentials: TFiscalCredentials;
      const AAccessKey: string): TFiscalReply;
    function CancelNfce(const ASettings: TFiscalSettings; const ACredentials: TFiscalCredentials;
      const AAccessKey, AProtocol, AReason: string): TFiscalReply;
    function InvalidateNfce(const ASettings: TFiscalSettings; const ACredentials: TFiscalCredentials;
      const ACnpj: string; const ASeries, AFirst, ALast: Integer; const AReason: string): TFiscalReply;
  end;

  IFiscalSettingsRepository = interface
    ['{C41E6B27-9F08-4D5A-B3E2-7A0D1F6C8E53}']
    function EstablishmentCnpj(const AEstablishmentId: string): string;
    function Find(const AEstablishmentId: string; out ASettings: TFiscalSettings): Boolean;
    procedure Insert(const ASettings: TFiscalSettings);
    function Update(const ASettings: TFiscalSettings; const AExpectedVersion: Integer): Boolean;
    // ACscToken: nil mantém; vazio limpa.
    procedure SaveCscToken(const AEstablishmentId: string; const AProtectedToken: TBytes; const AClear: Boolean);
    procedure SaveCertificate(const AEstablishmentId: string; const AProtectedPfx, AProtectedPassword: TBytes;
      const AInfo: TCertificateInfo);
    // Segredos ainda cifrados (para o provider). False se não houver certificado.
    function ReadSecrets(const AEstablishmentId: string; out AProtectedPfx, AProtectedPassword,
      AProtectedCsc: TBytes): Boolean;
  end;



function UtcNowIso: string;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

function UtcNowIso: string;
begin
  Result := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"."zzz"Z"', TTimeZone.Local.ToUniversalTime(Now));
end;

constructor EFiscalProviderUnavailable.Create(const ADetail: string);
begin
  inherited Create('fiscal_provider_unavailable');
  FDetail := ADetail;
end;

end.
