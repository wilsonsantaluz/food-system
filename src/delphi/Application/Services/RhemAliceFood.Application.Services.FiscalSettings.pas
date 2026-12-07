unit RhemAliceFood.Application.Services.FiscalSettings;

// Caso de uso: parâmetros fiscais da filial (NFC-e). Mesmo padrão dos cadastros:
// transação curta → autenticação → resolução do escopo → autorização auditada → regra →
// repositório → auditoria → commit. Permissões: fiscal.read (filial) e fiscal.write (empresa).
// O certificado A1 é validado (senha, titular, CNPJ, validade) antes de ser guardado cifrado.

interface

uses
  RhemAliceFood.Application.Core.Access,
  System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Services.Security, RhemAliceFood.Application.Services.Records,
  RhemAliceFood.Domain.Entities.FiscalSettings;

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

  TFiscalSettingsService = class
  private
    FWork: IUnitOfWork;
    FRepository: IFiscalSettingsRepository;
    FRecords: IRecordRepository;
    FAuthorizer: IAuthorizer;
    FSecurity: TSecurityService;
    FVault: ISecretVault;
    FInspector: ICertificateInspector;
    FProvider: IFiscalProvider;
    function Start(const AToken, AEstablishmentId: string; const AWrite: Boolean;
      const ARequestId, AOrigin: string): TAccessContext;
    procedure Fail(const E: Exception);
    function Load(const AEstablishmentId: string): TFiscalSettings;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IFiscalSettingsRepository;
      const ARecords: IRecordRepository; const AAuthorizer: IAuthorizer; ASecurity: TSecurityService;
      const AVault: ISecretVault; const AInspector: ICertificateInspector; const AProvider: IFiscalProvider);
    destructor Destroy; override;
    function Read(const AToken, AEstablishmentId, ARequestId, AOrigin: string): TFiscalSettings;
    // AExpectedVersion = 0 cria (só quando ainda não existe). ACscToken: '' mantém o atual.
    function Save(const AToken: string; const ASettings: TFiscalSettings; const ACscToken: string;
      const AClearCsc: Boolean; const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TFiscalSettings;
    function SaveCertificate(const AToken, AEstablishmentId: string; const APfx: TBytes; const APassword: string;
      const ARequestId, AOrigin: string): TFiscalSettings;
    // Consulta o status do serviço da SEFAZ da UF da filial com o certificado dela.
    function ServiceStatus(const AToken, AEstablishmentId, ARequestId, AOrigin: string): TFiscalServiceStatus;
  end;

  IFiscalServiceFactory = interface
    ['{E8D21A53-4C7B-4F90-A6E1-3B5C9D0F2A64}']
    function CreateFiscalSettingsService: TFiscalSettingsService;
  end;

function UtcNowIso: string;

implementation

uses
  RhemAliceFood.Application.Core.Errors,
  System.DateUtils, RhemAliceFood.Domain.Exceptions, RhemAliceFood.Domain.Rules.Resources;

constructor EFiscalProviderUnavailable.Create(const ADetail: string);
begin
  inherited Create('fiscal_provider_unavailable');
  FDetail := ADetail;
end;

function UtcNowIso: string;
begin
  Result := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"."zzz"Z"', TTimeZone.Local.ToUniversalTime(Now));
end;

constructor TFiscalSettingsService.Create(const AWork: IUnitOfWork; const ARepository: IFiscalSettingsRepository;
  const ARecords: IRecordRepository; const AAuthorizer: IAuthorizer; ASecurity: TSecurityService;
  const AVault: ISecretVault; const AInspector: ICertificateInspector; const AProvider: IFiscalProvider);
begin
  inherited Create;
  FProvider := AProvider;
  FWork := AWork;
  FRepository := ARepository;
  FRecords := ARecords;
  FAuthorizer := AAuthorizer;
  FSecurity := ASecurity;
  FVault := AVault;
  FInspector := AInspector;
end;

destructor TFiscalSettingsService.Destroy;
begin
  FSecurity.Free;
  inherited;
end;

procedure TFiscalSettingsService.Fail(const E: Exception);
begin
  if not FWork.IsActive then
    Exit;
  // Negações são auditadas e a auditoria precisa ser gravada.
  if (E is EAccessForbidden) or (E is ESessionDenied) then
    FWork.Commit
  else
    FWork.Rollback;
end;

function TFiscalSettingsService.Start(const AToken, AEstablishmentId: string; const AWrite: Boolean;
  const ARequestId, AOrigin: string): TAccessContext;
var
  Identity: TSessionIdentity;
  Scope: TRecordScope;
  CompanyId, Permission: string;
begin
  Identity := FSecurity.Authenticate(AToken, AOrigin, ARequestId);
  FWork.BeginTransaction;
  try
    if not IsCanonicalId(AEstablishmentId) or not FRecords.ResolveEstablishment(AEstablishmentId, CompanyId) then
      raise ERecordNotFound.Create('not_found');
    Scope.EstablishmentId := AEstablishmentId;
    Scope.CompanyId := CompanyId;
    if AWrite then
      Permission := 'fiscal.write'
    else
      Permission := 'fiscal.read';
    Result := FAuthorizer.Demand(Identity, Permission, Scope, False, ARequestId, AOrigin);
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TFiscalSettingsService.Load(const AEstablishmentId: string): TFiscalSettings;
begin
  if not FRepository.Find(AEstablishmentId, Result) then
    raise ERecordNotFound.Create('not_found');
end;

function TFiscalSettingsService.Read(const AToken, AEstablishmentId, ARequestId, AOrigin: string): TFiscalSettings;
begin
  Start(AToken, LowerCase(AEstablishmentId), False, ARequestId, AOrigin);
  try
    Result := Load(LowerCase(AEstablishmentId));
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TFiscalSettingsService.Save(const AToken: string; const ASettings: TFiscalSettings;
  const ACscToken: string; const AClearCsc: Boolean; const AExpectedVersion: Integer;
  const ARequestId, AOrigin: string): TFiscalSettings;
var
  Context: TAccessContext;
  Current, Target: TFiscalSettings;
  Exists: Boolean;
  C: Char;
begin
  Context := Start(AToken, LowerCase(ASettings.EstablishmentId), True, ARequestId, AOrigin);
  try
    Target := ASettings;
    Target.EstablishmentId := Context.Scope.EstablishmentId;
    Target.CompanyId := Context.Scope.CompanyId;
    Exists := FRepository.Find(Target.EstablishmentId, Current);
    if Exists and (AExpectedVersion = 0) then
      raise EFiscalPreconditionRequired.Create('if_match_required');
    if not Exists and (AExpectedVersion <> 0) then
      raise ERecordNotFound.Create('not_found');
    if Exists and (Current.Version <> AExpectedVersion) then
      raise EVersionConflict.Create('version_conflict');
    if ACscToken <> '' then
    begin
      if (Length(ACscToken) < 16) or (Length(ACscToken) > 36) then
        raise EDomainValidation.Create('invalid_field:csc_token');
      for C in ACscToken do
        if not CharInSet(C, ['0'..'9', 'A'..'Z', 'a'..'z']) then
          raise EDomainValidation.Create('invalid_field:csc_token');
    end;
    // Indicadores de segredos vêm do estado gravado, nunca do cliente.
    Target.CscConfigured := (ACscToken <> '') or (Exists and Current.CscConfigured and not AClearCsc);
    Target.CertificateConfigured := Exists and Current.CertificateConfigured;
    if Exists then
    begin
      Target.CertificateSubject := Current.CertificateSubject;
      Target.CertificateDocument := Current.CertificateDocument;
      Target.CertificateExpiresAt := Current.CertificateExpiresAt;
    end;
    Target.Validate(FRepository.EstablishmentCnpj(Target.EstablishmentId), UtcNowIso);
    if Exists then
    begin
      if not FRepository.Update(Target, AExpectedVersion) then
        raise EVersionConflict.Create('version_conflict');
    end
    else
      FRepository.Insert(Target);
    if ACscToken <> '' then
      FRepository.SaveCscToken(Target.EstablishmentId, FVault.Protect(TEncoding.UTF8.GetBytes(ACscToken)), False)
    else if AClearCsc then
      FRepository.SaveCscToken(Target.EstablishmentId, nil, True);
    FRecords.Audit('fiscal.settings.save', Target.EstablishmentId, Context);
    Result := Load(Target.EstablishmentId);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TFiscalSettingsService.SaveCertificate(const AToken, AEstablishmentId: string; const APfx: TBytes;
  const APassword: string; const ARequestId, AOrigin: string): TFiscalSettings;
var
  Context: TAccessContext;
  Info: TCertificateInfo;
  Cnpj: string;
begin
  // O PFX é aberto antes da transação (operação local, sem bloquear o banco).
  try
    Info := FInspector.Inspect(APfx, APassword);
  except
    on E: ECertificateInvalid do
      raise EDomainValidation.Create(E.Message);
  end;
  Context := Start(AToken, LowerCase(AEstablishmentId), True, ARequestId, AOrigin);
  try
    Load(Context.Scope.EstablishmentId);
    Cnpj := FRepository.EstablishmentCnpj(Context.Scope.EstablishmentId);
    if (Cnpj <> '') and (Info.Document <> Cnpj) then
      raise EDomainValidation.Create('certificate_document_mismatch');
    if Info.ExpiresAt <= UtcNowIso then
      raise EDomainValidation.Create('certificate_expired');
    FRepository.SaveCertificate(Context.Scope.EstablishmentId, FVault.Protect(APfx),
      FVault.Protect(TEncoding.UTF8.GetBytes(APassword)), Info);
    FRecords.Audit('fiscal.certificate.save', Context.Scope.EstablishmentId, Context);
    Result := Load(Context.Scope.EstablishmentId);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TFiscalSettingsService.ServiceStatus(const AToken, AEstablishmentId, ARequestId,
  AOrigin: string): TFiscalServiceStatus;
var
  Settings: TFiscalSettings;
  Pfx, Password, Csc: TBytes;
  Credentials: TFiscalCredentials;
begin
  Start(AToken, LowerCase(AEstablishmentId), False, ARequestId, AOrigin);
  try
    Settings := Load(LowerCase(AEstablishmentId));
    if Settings.State = '' then
      raise EDomainValidation.Create('fiscal_required:state');
    if not FRepository.ReadSecrets(Settings.EstablishmentId, Pfx, Password, Csc) then
      raise EDomainValidation.Create('fiscal_required:certificate');
    // A SEFAZ é chamada fora da transação (ADR-0013): o banco não fica preso à rede.
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
  Credentials.Pfx := FVault.Unprotect(Pfx);
  try
    Credentials.Password := TEncoding.UTF8.GetString(FVault.Unprotect(Password));
    if Length(Csc) > 0 then
      Credentials.CscToken := TEncoding.UTF8.GetString(FVault.Unprotect(Csc));
    Result := FProvider.ServiceStatus(Settings, Credentials);
  finally
    if Length(Credentials.Pfx) > 0 then
      FillChar(Credentials.Pfx[0], Length(Credentials.Pfx), 0);
    Credentials.Password := '';
    Credentials.CscToken := '';
  end;
end;

end.
