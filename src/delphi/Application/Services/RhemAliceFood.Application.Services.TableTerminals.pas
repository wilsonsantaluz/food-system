unit RhemAliceFood.Application.Services.TableTerminals;

// Caso de uso: terminais de autoatendimento (tablet fixo de uma mesa, Fase 9.2).
//
// Três identidades separadas:
//   - administrativa: o funcionário (token Bearer) cadastra o terminal, escolhe a mesa, gera o
//     código de pareamento e revoga (terminals.read / terminals.write, escopo filial);
//   - terminal: credencial persistente do dispositivo (segredo aleatório no cookie HttpOnly;
//     no banco só o SHA-256), revogável individualmente; conferida no banco a cada requisição,
//     então a revogação vale para a próxima operação, sem depender do polling do tablet;
//   - atendimento: a comanda aberta da mesa (Fases 9.4/9.5), resolvida pelo servidor.
//
// O pareamento consome o código (uso único, 10 min) na mesma transação que cria a credencial e
// revoga a anterior. Falhas contam por IP (login_attempts, chave 'tablet.pair'): 10 em 15 min
// bloqueiam o IP por 15 min. Filial, mesa e empresa vêm sempre da credencial, nunca do cliente.
//
// Cardápio digital (Fase 9.3): fachada de leitura sobre as mesmas regras do Desktop — o
// menu-view do canal salão da filial do terminal (preço vigente, disponibilidade, cardápio e
// produto ativos), as perguntas/complementos do produto (order-options) e as imagens. O tablet
// não recebe permissão de catálogo: só vê o que está no cardápio vigente da sua filial.
//
// Chamados da mesa (Fase 9.5): o tablet chama o garçom, pede a conta ou ajuda (um chamado aberto
// por tipo e por mesa; repetir devolve o mesmo); o funcionário vê, confirma e resolve
// (service_requests.read / service_requests.write). Toda escrita do tablet leva o atendimento que
// ele está vendo: se a comanda da mesa mudou, 409 attendance_changed.
//
// Início do atendimento pelo garçom (Fase 9.7): o terminal é um aparelho da filial. O garçom
// informa o PIN individual (hash Argon2id; lookup SHA-256) e o código curto impresso da mesa
// (SHA-256); o servidor abre ou assume a comanda de salão da mesa, registra o funcionário como
// atendente e cria a sessão temporária do terminal. A sessão manda na mesa dos demais fluxos e é
// liberada quando a comanda é encerrada/paga. Sem sessão e sem mesa fixa (terminais antigos),
// as rotas de mesa respondem 409 attendance_required.

interface

uses
  RhemAliceFood.Application.Core.Access,
  System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports, RhemAliceFood.Application.Services.Records,
  RhemAliceFood.Domain.Catalog.Views,
  RhemAliceFood.Application.Services.Orders, RhemAliceFood.Domain.Rules.Options,
  RhemAliceFood.Domain.Rules.Orders, RhemAliceFood.Domain.Rules.Terminals;

type
  TTableTerminal = record
    Id, CompanyId, EstablishmentId, TableId, TableIdentification, RoomId, RoomName, Name: string;
    // Nome administrativo obrigatório. Campos legados de sugestão são preservados para leitura;
    // pareamento só atualiza metadados do aparelho, nunca a identificação administrativa.
    Nickname, DevicePlatform, DeviceModel, Kind: string;
    Active, TableActive, AutoName: Boolean;
    LastSeenAt, PairedAt, CodeExpiresAt, CreatedAt, UpdatedAt: string;
    Version: Integer;
    function State: TTerminalState;
  end;

  TTerminalIdentity = record
    TerminalId, TerminalName, CompanyId, CompanyName, EstablishmentId, EstablishmentName: string;
    // Mesa efetiva: a da sessão de atendimento (Fase 9.7) ou a mesa fixa do terminal (modo legado).
    // '' quando o terminal é da filial e nenhum garçom iniciou o atendimento.
    TableId, TableIdentification, RoomName, LastSeenAt: string;
    FixedTableId: string;
    SessionId, EmployeeId, EmployeeName, AttendanceId: string;
    HasLogo: Boolean;
    // Fase H: validade absoluta da credencial do display ( = legado/sem validade).
    CredentialExpiresAt: string;
  end;

  // Sessão temporária de mesa iniciada pelo garçom (Fase 9.7): terminal + funcionário + comanda.
  TAttendanceSession = record
    Id, CompanyId, EstablishmentId, TerminalId, TableId, TableIdentification, RoomName: string;
    EmployeeId, EmployeeName, OrderId, Status, OpenedAt: string;
    OrderNumber: Integer;
    // Fase 9.9: CPF opcional na abertura; a decisão fica registrada para não repetir a pergunta.
    CustomerIdentified, CustomerSkipped: Boolean;
  end;

  // Estado do tablet perante o atendimento: Required = a mesa precisa ser iniciada por um
  // funcionário (terminal sem mesa fixa e sem sessão ativa).
  TTabletSessionState = record
    Required: Boolean;
    Session: TAttendanceSession;
  end;

  // Código curto da mesa: o valor só aparece nesta resposta (no banco fica o hash).
  TTableCode = record
    Code, TableId, TableIdentification, RoomName, CreatedAt: string;
  end;

  // Cardápio do salão vigente para a mesa: um item por produto (o primeiro cardápio em que
  // aparece), na ordem do menu-view. Item sem preço vigente é exibido, mas não pode ser pedido.
  TTabletMenu = record
    At: string;
    Items: TArray<TMenuViewItem>;
  end;

  TPairingCode = record
    Code, ExpiresAt: string;
    Terminal: TTableTerminal;
  end;

  TTerminalListQuery = record
    Active, Page, PageSize: Integer;
    Search, RoomId, TableId: string;
  end;

  // Chamado da mesa (Fase 9.5). OrderId: comanda aberta quando o chamado foi feito ('' sem comanda).
  TServiceRequest = record
    Id, CompanyId, EstablishmentId, TableId, TableIdentification, RoomName, TerminalId, TerminalName: string;
    OrderId, Kind, Status, CreatedAt, AcknowledgedAt, ResolvedAt, CancelledAt,
    AcknowledgedByName, ResolvedByName: string;
    OrderNumber, Version: Integer;
  end;

  TPairingCodeRow = record
    Id, TerminalId, ExpiresAt, ConsumedAt, CancelledAt: string;
  end;

  // Sem credencial válida (ausente, revogada, terminal/mesa/filial inativos): 401 invalid_terminal.
  // Código recusado: 422 pairing_code_invalid | pairing_code_expired | pairing_code_used |
  // terminal_inactive | table_inactive.
  EPairingRejected = class(Exception);
  // Excesso de falhas de pareamento do IP: 429 pairing_temporarily_limited.
  EPairingThrottled = class(Exception)
  private
    FRetryAfter: Integer;
  public
    constructor Create(const ARetryAfter: Integer);
    property RetryAfter: Integer read FRetryAfter;
  end;
  // Fase 9.7: PIN ou código da mesa recusados (422 invalid_credentials, sem revelar qual).
  EAttendanceRejected = class(Exception);
  // Excesso de tentativas de início de atendimento do IP: 429 attendance_temporarily_limited.
  EAttendanceThrottled = class(Exception)
  private
    FRetryAfter: Integer;
  public
    constructor Create(const ARetryAfter: Integer);
    property RetryAfter: Integer read FRetryAfter;
  end;
  // Conflito de estado (outro terminal ativo na mesa): 409.
  ETerminalConflict = class(Exception);

  ITableTerminalRepository = interface
    ['{7B0E2F4A-61C8-4D3B-9A57-2E8C4F1D6B93}']
    function List(const AEstablishmentId, ANow: string; const AQuery: TTerminalListQuery;
      out ATotal: Int64): TArray<TTableTerminal>;
    function Find(const AEstablishmentId, AId, ANow: string; out ATerminal: TTableTerminal): Boolean;
    function Lock(const AEstablishmentId, AId: string): Boolean;
    // A mesa pertence à filial? AActive: mesa e ambiente ativos.
    function TableInfo(const AEstablishmentId, ATableId: string; out AActive: Boolean): Boolean;
    procedure Insert(const ATerminal: TTableTerminal);
    procedure Update(const ATerminal: TTableTerminal);
    procedure RevokeCredentials(const ATerminalId, ANow, AUserId, AReason: string);
    procedure CancelCodes(const ATerminalId, ANow: string);
    procedure InsertCode(const AId, ATerminalId, AHash, AExpiresAt, AUserId, ANow: string);
    // Trava a linha do código (uso único sob concorrência).
    function FindCode(const AHash: string; out ARow: TPairingCodeRow): Boolean;
    function ConsumeCode(const ACodeId, ANow: string): Boolean;
    procedure InsertCredential(const AId, ATerminalId, AHash, ANow, AExpiresAt: string);
    // Dias de validade configurados para a credencial do display (90 quando não configurado).
    function PanelCredentialDays(const ATerminalId: string): Integer;
    // Credencial válida com terminal, mesa, ambiente, filial e empresa ativos.
    function Identify(const ASecretHash, AKind, ANow: string; out AIdentity: TTerminalIdentity): Boolean;
    // Situação do terminal para o pareamento: '' (pode parear), terminal_inactive, table_inactive.
    function PairingBlocker(const ATerminalId, AKind: string): string;
    procedure Touch(const ATerminalId, ANow: string);
    function ReadAttempt(const AKey, AOrigin: string): TLoginAttempt;
    procedure SaveAttempt(const AKey, AOrigin: string; const AAttempt: TLoginAttempt);
    procedure ClearAttempt(const AKey, AOrigin: string);
    // Auditoria do tablet (sem usuário: actor_id nulo; o terminal vai em resource_id).
    procedure AuditTablet(const AAction, AOutcome, ACompanyId, AEstablishmentId, ATerminalId, ARequestId,
      AOrigin: string; const AAt: Int64);
    function ReadLogo(const ACompanyId: string; out AMediaType: string; out AContent: TBytes): Boolean;
    // Fase 9.5: chamados. ATableId '' = todas as mesas da filial; AOpenOnly = pendentes e vistos.
    function ListRequests(const AEstablishmentId, ATableId: string; const AOpenOnly: Boolean): TArray<TServiceRequest>;
    function FindRequest(const AEstablishmentId, AId: string; out ARequest: TServiceRequest): Boolean;
    // Trava a linha do chamado até o fim da transação; False se não existir na filial.
    function LockRequest(const AEstablishmentId, AId: string): Boolean;
    function FindOpenRequest(const AEstablishmentId, ATableId, AKind: string; out ARequest: TServiceRequest): Boolean;
    procedure InsertRequest(const ARequest: TServiceRequest);
    procedure SaveRequestStatus(const AId, AStatus, AUserId, AAt: string);
    // Autoatendimento (migração 021): o tablet abre a comanda no primeiro envio.
    function ReadSelfOpen(const AEstablishmentId: string): Boolean;
    procedure SaveSelfOpen(const AEstablishmentId: string; const AValue: Boolean);
    // Fase 9.7: sessão temporária de mesa e credenciais do garçom/mesa.
    function FindActiveSession(const ATerminalId: string; out ASession: TAttendanceSession): Boolean;
    procedure EndSession(const AId, ANow, AReason: string);
    // Encerra as sessões do terminal cuja comanda já foi paga/encerrada (nada trava a nova).
    procedure EndStaleSessions(const ATerminalId, ANow: string);
    procedure EndSessionsOfTerminal(const ATerminalId, ANow, AReason: string);
    procedure InsertSession(const ASession: TAttendanceSession);
    // Funcionário ativo com vínculo a esta filial: devolve o hash Argon2id do PIN.
    // Fase 9.9: busca por HMAC (novo) ou pelo lookup SHA-256 legado; ALegacyMatch indica que o
    // PIN veio do formato antigo e deve ser migrado para HMAC após a verificação Argon2id.
    function FindEmployeePin(const ACompanyId, AEstablishmentId, AHmac, ALegacyLookup: string;
      out AUserId, AName, AHash: string; out ALegacyMatch: Boolean): Boolean;
    procedure SavePinHmac(const AUserId, AHmac, ANow: string; const AEpoch: Int64);
    // Metadados do pareamento: só preenche o nome quando ele ainda é automático e não há apelido.
    procedure SaveDeviceMetadata(const ATerminalId, APlatform, AModel: string);
    // CPF do tablet: cliente ativo da empresa, sem expor o cadastro à consulta.
    function FindCustomerByDocument(const ACompanyId, ADocument: string;
      out AContact: TCustomerContact): Boolean;
    procedure SaveCustomerSkipped(const ASessionId, ANow: string);
    // Exclusão de terminal: histórico de negócio bloqueia; credenciais/códigos podem ser apagados.
    function HasHistory(const ATerminalId: string): Boolean;
    procedure PurgeTerminal(const ATerminalId, ANow: string);
    function FindTableByCode(const AEstablishmentId, AHash: string;
      out ATableId, AIdentification, ARoomName: string; out AActive: Boolean): Boolean;
    function TableDetails(const AEstablishmentId, ATableId: string;
      out AIdentification, ARoomName: string; out AActive: Boolean): Boolean;
    procedure SaveTableCode(const ATableId, AHash, ANow: string);
    // Auditoria com o funcionário (actor) e o terminal (resource) da sessão de atendimento.
    procedure AuditAttendance(const AAction, AOutcome, ACompanyId, AEstablishmentId, ATerminalId,
      AEmployeeId, ARequestId, AOrigin: string; const AAt: Int64);
  end;

  TTableTerminalService = class
  private
    FWork: IUnitOfWork;
    FRepository: ITableTerminalRepository;
    FRecords: IRecordRepository;
    FCatalog: ICatalogViews;
    FAuthorizer: IAuthorizer;
    FSecurity: ISessionAuthenticator;
    FTokens: ITokenGenerator;
    FClock: IClock;
    FOrders: IOrderRepository;
    FImages: IImageStore;
    FHasher: IPasswordHasher;
    FPinKey: IPinLookupKey;
    function Start(const AToken, AEstablishmentId, APermission, ARequestId, AOrigin: string): TAccessContext;
    procedure Fail(const E: Exception);
    function Load(const AContext: TAccessContext; const AId: string): TTableTerminal;
    procedure LockOrFail(const AContext: TAccessContext; const AId: string);
    procedure ValidateFields(const AContext: TAccessContext; const AName: string);
    function Identity(const ASecret: string; out AIdentity: TTerminalIdentity): Boolean;
    function IdentityKind(const ASecret, AKind: string; out AIdentity: TTerminalIdentity): Boolean;
    function PairAs(const ACode, APlatform, AModel, ARequestId, AOrigin, AKind: string;
      out ASecret: string): TTerminalIdentity;
    function CurrentAs(const ASecret, ARequestId, AOrigin, AKind: string): TTerminalIdentity;
    function BeginTablet(const ASecret: string): TRecordScope;
    function BeginTabletIdentity(const ASecret: string): TTerminalIdentity;
    function ChangeRequest(const AToken, AEstablishmentId, AId, AAction, ARequestId, AOrigin: string): TServiceRequest;
    function SalonMenu(const AScope: TRecordScope; const AAt: string): TArray<TMenuViewItem>;
    function StartAttendance(const ASecret, APin, ATableCode, ARequestId, AOrigin: string;
      out ACreated: Boolean): TAttendanceSession;
  public
    // AOrders/AImages: só as rotas do cardápio do tablet os usam (Fase 9.3).
    constructor Create(const AWork: IUnitOfWork; const ARepository: ITableTerminalRepository;
      const ARecords: IRecordRepository; const ACatalog: ICatalogViews; const AAuthorizer: IAuthorizer; const ASecurity: ISessionAuthenticator;
      const ATokens: ITokenGenerator; const AClock: IClock; const AOrders: IOrderRepository = nil;
      const AImages: IImageStore = nil; const AHasher: IPasswordHasher = nil;
      const APinKey: IPinLookupKey = nil);
    destructor Destroy; override;
    // Administração (token Bearer do funcionário).
    function List(const AToken, AEstablishmentId: string; const AQuery: TTerminalListQuery;
      const ARequestId, AOrigin: string; out ATotal: Int64): TArray<TTableTerminal>;
    // Fase 9.6: o diagnóstico de implantação (rede, HTTPS, endereço dos tablets) exige terminals.read.
    procedure AuthorizeDeployment(const AToken, AEstablishmentId, ARequestId, AOrigin: string);
    // Backup/restauração: administração da instalação (users.write).
    procedure AuthorizeBackup(const AToken, AEstablishmentId, ARequestId, AOrigin: string);
    function Read(const AToken, AEstablishmentId, AId, ARequestId, AOrigin: string): TTableTerminal;
    // Fase 9.9: o cadastro não escolhe mesa; o nome é um apelido opcional (vazio = sugerido).
    function Add(const AToken, AEstablishmentId, AName: string; const AActive: Boolean;
      const ARequestId, AOrigin: string; const AKind: string = 'tablet'): TTableTerminal;
    function Update(const AToken, AEstablishmentId, AId, AName: string; const AActive: Boolean;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TTableTerminal;
    function GenerateCode(const AToken, AEstablishmentId, AId, ARequestId, AOrigin: string): TPairingCode;
    function Revoke(const AToken, AEstablishmentId, AId, ARequestId, AOrigin: string): TTableTerminal;
    // Exclusão definitiva: somente terminal sem histórico de atendimento/comandas/chamados.
    procedure DeleteTerminal(const AToken, AEstablishmentId, AId: string;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string);
    // Fase 9.7: créditos do garçom/mesa (floor.write gera o código da mesa; users.write define o PIN).
    function GenerateTableCode(const AToken, AEstablishmentId, ATableId, ARequestId, AOrigin: string): TTableCode;
    // Tablet (credencial do dispositivo). ASecret volta preenchido só no pareamento.
    // APlatform/AModel são metadados opcionais informados pelo navegador (não são credenciais).
    function Pair(const ACode, APlatform, AModel, ARequestId, AOrigin: string;
      out ASecret: string): TTerminalIdentity;
    // Painel público: mesmo código/credencial, tipo display; nunca aceita rotas do tablet.
    function PairDisplay(const ACode, APlatform, AModel, ARequestId, AOrigin: string;
      out ASecret: string): TTerminalIdentity;
    function CurrentDisplay(const ASecret, ARequestId, AOrigin: string): TTerminalIdentity;
    function LogoDisplay(const ASecret, ARequestId, AOrigin: string; out AMediaType: string): TBytes;
    // Fase 9.9: CPF opcional na abertura. Resultado mínimo (sem nome, saldo ou endereço);
    // CPF desconhecido devolve False e o consumidor segue sem identificação.
    function IdentifyCustomer(const ASecret, ACpf, ARequestId, AOrigin: string): Boolean;
    procedure SkipCustomer(const ASecret, ARequestId, AOrigin: string);
    function Current(const ASecret, ARequestId, AOrigin: string): TTerminalIdentity;
    // Sessão temporária de mesa (Fase 9.7): iniciar com PIN + código da mesa; consultar.
    function StartSession(const ASecret, APin, ATableCode, ARequestId, AOrigin: string;
      out ACreated: Boolean): TAttendanceSession;
    function ReadSession(const ASecret, ARequestId, AOrigin: string): TTabletSessionState;
    function Logo(const ASecret, ARequestId, AOrigin: string; out AMediaType: string): TBytes;
    // Cardápio digital (Fase 9.3), sempre da filial da credencial.
    function Menu(const ASecret, ARequestId, AOrigin: string): TTabletMenu;
    // Perguntas e complementos de um produto com preço no cardápio vigente (senão 404).
    function ProductOptions(const ASecret, AProductId, ARequestId, AOrigin: string): TArray<TOptionGroup>;
    // Só a imagem exibida de um produto do cardápio vigente (senão 404). Fase 9.4: ETag pelo SHA-256 do
    // arquivo; com If-None-Match igual, ANotModified (304) sem ler o arquivo. A credencial e o cardápio
    // são conferidos antes, inclusive para o 304.
    function ProductImage(const ASecret, AImageId, AIfNoneMatch, ARequestId, AOrigin: string;
      out AMediaType, AETag: string; out ANotModified: Boolean): TBytes;
    // Fase 9.5 (tablet): chamados abertos da mesa no atendimento atual (ou sem comanda).
    function TabletRequests(const ASecret, ARequestId, AOrigin: string): TArray<TServiceRequest>;
    // Cria o chamado ou devolve o aberto do mesmo tipo (ACreated=False). AAttendanceId: o que o
    // tablet está vendo ('' sem comanda); a conta exige comanda (409 attendance_required).
    function CreateRequest(const ASecret, AKind, AAttendanceId, ARequestId, AOrigin: string;
      out ACreated: Boolean): TServiceRequest;
    function CancelRequest(const ASecret, AId, ARequestId, AOrigin: string): TServiceRequest;
    // Fase 9.5 (funcionário).
    function ListServiceRequests(const AToken, AEstablishmentId: string; const AOpenOnly: Boolean;
      const ARequestId, AOrigin: string): TArray<TServiceRequest>;
    function AcknowledgeRequest(const AToken, AEstablishmentId, AId, ARequestId, AOrigin: string): TServiceRequest;
    function ResolveRequest(const AToken, AEstablishmentId, AId, ARequestId, AOrigin: string): TServiceRequest;
    // Configuração dos tablets da filial (terminals.read / terminals.write).
    function ReadTabletSettings(const AToken, AEstablishmentId, ARequestId, AOrigin: string): Boolean;
    function SaveTabletSettings(const AToken, AEstablishmentId: string; const ASelfOpen: Boolean;
      const ARequestId, AOrigin: string): Boolean;
  end;

  // Fase 9.4: credencial do tablet conferida na transação do pedido (TOrderService), sobre o
  // mesmo repositório e a mesma conexão; auditoria sem usuário (o terminal vai em resource_id).
  TTabletAuthenticator = class(TInterfacedObject, ITabletAuthenticator)
  private
    FRepository: ITableTerminalRepository;
    FClock: IClock;
  public
    constructor Create(const ARepository: ITableTerminalRepository; const AClock: IClock);
    function Identify(const ASecret: string; out AActor: TTabletActor): Boolean;
    procedure Audit(const AAction, AOutcome: string; const AActor: TTabletActor; const ARequestId, AOrigin: string);
  end;

  ITableTerminalServiceFactory = interface
    ['{C3A91E58-7D24-4B6F-8E10-5F2B9D7A4C36}']
    function CreateTableTerminalService: TTableTerminalService;
  end;

function SecretHash(const ASecret: string): string;

implementation

uses
  RhemAliceFood.Application.Core.Errors,
  System.Hash, System.DateUtils, RhemAliceFood.Domain.Exceptions, RhemAliceFood.Domain.Rules.Resources;

const
  PairingKey = 'tablet.pair';
  AttendanceKey = 'tablet.attendance';

function SecretHash(const ASecret: string): string;
begin
  Result := LowerCase(THashSHA2.GetHashString(ASecret));
end;

function NewId: string;
begin
  Result := LowerCase(TGUID.NewGuid.ToString.Substring(1, 36));
end;

{ TTabletAuthenticator }

constructor TTabletAuthenticator.Create(const ARepository: ITableTerminalRepository; const AClock: IClock);
begin
  inherited Create;
  FRepository := ARepository;
  FClock := AClock;
end;

function TTabletAuthenticator.Identify(const ASecret: string; out AActor: TTabletActor): Boolean;
var
  Identity: TTerminalIdentity;
begin
  AActor := Default(TTabletActor);
  Result := TTerminalRules.ValidSecret(ASecret) and
    FRepository.Identify(SecretHash(ASecret), 'tablet', UtcNowText, Identity);
  if Result then
  begin
    AActor.TerminalId := Identity.TerminalId;
    AActor.CompanyId := Identity.CompanyId;
    AActor.EstablishmentId := Identity.EstablishmentId;
    AActor.TableId := Identity.TableId;
  end;end;

procedure TTabletAuthenticator.Audit(const AAction, AOutcome: string; const AActor: TTabletActor;
  const ARequestId, AOrigin: string);
begin
  FRepository.AuditTablet(AAction, AOutcome, AActor.CompanyId, AActor.EstablishmentId, AActor.TerminalId, ARequestId,
    AOrigin, FClock.UnixSeconds);
end;

{ TTableTerminal }

function TTableTerminal.State: TTerminalState;
begin
  Result := TTerminalRules.State(Active, PairedAt <> '', CodeExpiresAt <> '');
end;

{ EPairingThrottled }

constructor EPairingThrottled.Create(const ARetryAfter: Integer);
begin
  inherited Create('pairing_temporarily_limited');
  FRetryAfter := ARetryAfter;
end;

{ EAttendanceThrottled }

constructor EAttendanceThrottled.Create(const ARetryAfter: Integer);
begin
  inherited Create('attendance_temporarily_limited');
  FRetryAfter := ARetryAfter;
end;

{ TTableTerminalService }

constructor TTableTerminalService.Create(const AWork: IUnitOfWork; const ARepository: ITableTerminalRepository;
  const ARecords: IRecordRepository; const ACatalog: ICatalogViews; const AAuthorizer: IAuthorizer; const ASecurity: ISessionAuthenticator;
  const ATokens: ITokenGenerator; const AClock: IClock; const AOrders: IOrderRepository;
  const AImages: IImageStore; const AHasher: IPasswordHasher; const APinKey: IPinLookupKey);
begin
  inherited Create;
  FOrders := AOrders;
  FImages := AImages;
  FHasher := AHasher;
  FPinKey := APinKey;
  FWork := AWork;
  FRepository := ARepository;
  FRecords := ARecords;
  FCatalog := ACatalog;
  FAuthorizer := AAuthorizer;
  FSecurity := ASecurity;
  FTokens := ATokens;
  FClock := AClock;
end;

destructor TTableTerminalService.Destroy;
begin
  inherited;
end;

procedure TTableTerminalService.Fail(const E: Exception);
begin
  if not FWork.IsActive then
    Exit;
  // Negações são auditadas: a transação é confirmada para manter o registro.
  if (E is EAccessForbidden) or (E is ESessionDenied) or (E is EPairingRejected) or (E is EPairingThrottled) or
    (E is EAttendanceRejected) or (E is EAttendanceThrottled) then
    FWork.Commit
  else
    FWork.Rollback;
end;

function TTableTerminalService.Start(const AToken, AEstablishmentId, APermission, ARequestId,
  AOrigin: string): TAccessContext;
var
  Identity_: TSessionIdentity;
  Scope: TRecordScope;
  CompanyId, Establishment: string;
begin
  Identity_ := FSecurity.Authenticate(AToken, AOrigin, ARequestId);
  FWork.BeginTransaction;
  try
    Establishment := LowerCase(AEstablishmentId);
    if not IsCanonicalId(Establishment) or not FRecords.ResolveEstablishment(Establishment, CompanyId) then
      raise ERecordNotFound.Create('not_found');
    Scope.EstablishmentId := Establishment;
    Scope.CompanyId := CompanyId;
    Result := FAuthorizer.Demand(Identity_, APermission, Scope, False, ARequestId, AOrigin);
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TTableTerminalService.Load(const AContext: TAccessContext; const AId: string): TTableTerminal;
begin
  if not IsCanonicalId(LowerCase(AId)) or
    not FRepository.Find(AContext.Scope.EstablishmentId, LowerCase(AId), UtcNowText, Result) then
    raise ERecordNotFound.Create('not_found');
end;

procedure TTableTerminalService.LockOrFail(const AContext: TAccessContext; const AId: string);
begin
  if not IsCanonicalId(LowerCase(AId)) or not FRepository.Lock(AContext.Scope.EstablishmentId, LowerCase(AId)) then
    raise ERecordNotFound.Create('not_found');
end;

procedure TTableTerminalService.ValidateFields(const AContext: TAccessContext; const AName: string);
begin
  if Trim(AName) = '' then
    raise EDomainValidation.Create('required_field:name');
  if Length(Trim(AName)) > 60 then
    raise EDomainValidation.Create('invalid_field:name');
end;

function TTableTerminalService.List(const AToken, AEstablishmentId: string; const AQuery: TTerminalListQuery;
  const ARequestId, AOrigin: string; out ATotal: Int64): TArray<TTableTerminal>;
var
  Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'terminals.read', ARequestId, AOrigin);
  try
    if (AQuery.Page < 1) or (AQuery.PageSize < 1) or (AQuery.PageSize > 100) then
      raise EDomainValidation.Create('invalid_field:page_size');
    if ((AQuery.RoomId <> '') and not IsCanonicalId(AQuery.RoomId)) then
      raise EDomainValidation.Create('invalid_field:room_id');
    if ((AQuery.TableId <> '') and not IsCanonicalId(AQuery.TableId)) then
      raise EDomainValidation.Create('invalid_field:table_id');
    Result := FRepository.List(Context.Scope.EstablishmentId, UtcNowText, AQuery, ATotal);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TTableTerminalService.ReadTabletSettings(const AToken, AEstablishmentId, ARequestId,
  AOrigin: string): Boolean;
var
  Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'terminals.read', ARequestId, AOrigin);
  try
    Result := FRepository.ReadSelfOpen(Context.Scope.EstablishmentId);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TTableTerminalService.SaveTabletSettings(const AToken, AEstablishmentId: string;
  const ASelfOpen: Boolean; const ARequestId, AOrigin: string): Boolean;
var
  Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'terminals.write', ARequestId, AOrigin);
  try
    FRepository.SaveSelfOpen(Context.Scope.EstablishmentId, ASelfOpen);
    FRecords.Audit('terminals.settings', Context.Scope.EstablishmentId, Context);
    Result := FRepository.ReadSelfOpen(Context.Scope.EstablishmentId);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

procedure TTableTerminalService.AuthorizeDeployment(const AToken, AEstablishmentId, ARequestId, AOrigin: string);
begin
  Start(AToken, AEstablishmentId, 'terminals.read', ARequestId, AOrigin);
  try
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

procedure TTableTerminalService.AuthorizeBackup(const AToken, AEstablishmentId, ARequestId, AOrigin: string);
begin
  Start(AToken, AEstablishmentId, 'users.write', ARequestId, AOrigin);
  try
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TTableTerminalService.Read(const AToken, AEstablishmentId, AId, ARequestId,
  AOrigin: string): TTableTerminal;
var
  Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'terminals.read', ARequestId, AOrigin);
  try
    Result := Load(Context, AId);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TTableTerminalService.Add(const AToken, AEstablishmentId, AName: string;
  const AActive: Boolean; const ARequestId, AOrigin, AKind: string): TTableTerminal;
var
  Context: TAccessContext;
  Terminal: TTableTerminal;
begin
  Context := Start(AToken, AEstablishmentId, 'terminals.write', ARequestId, AOrigin);
  try
    if (AKind <> 'tablet') and (AKind <> 'display') then
      raise EDomainValidation.Create('invalid_field:kind');
    ValidateFields(Context, AName);
    Terminal := Default(TTableTerminal);
    Terminal.Id := NewId;
    Terminal.CompanyId := Context.Scope.CompanyId;
    Terminal.EstablishmentId := Context.Scope.EstablishmentId;
    // A mesa não faz parte do cadastro (Fase 9.9): vem sempre da sessão iniciada pelo garçom.
    Terminal.TableId := '';
    Terminal.Nickname := Trim(AName);
    Terminal.AutoName := False;
    Terminal.Name := Terminal.Nickname;
    Terminal.Kind := AKind;
    Terminal.Active := AActive;
    Terminal.Version := 1;
    Terminal.UpdatedAt := UtcNowText;
    FRepository.Insert(Terminal);
    FRecords.Audit('terminals.create', Terminal.Id, Context);
    Result := Load(Context, Terminal.Id);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TTableTerminalService.Update(const AToken, AEstablishmentId, AId, AName: string;
  const AActive: Boolean; const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TTableTerminal;
var
  Context: TAccessContext;
  Terminal: TTableTerminal;
  Reason: string;
begin
  Context := Start(AToken, AEstablishmentId, 'terminals.write', ARequestId, AOrigin);
  try
    LockOrFail(Context, AId);
    Terminal := Load(Context, AId);
    if Terminal.Version <> AExpectedVersion then
      raise EVersionConflict.Create('version_conflict');
    ValidateFields(Context, AName);
    // Inativar encerra a credencial do dispositivo e os códigos pendentes: o tablet volta ao
    // pareamento na próxima requisição. O cadastro não altera a mesa (derivada da sessão).
    Reason := '';
    if Terminal.Active and not AActive then
      Reason := 'inactivated';
    Terminal.Nickname := Trim(AName);
    Terminal.AutoName := False;
    Terminal.Name := Terminal.Nickname;
    Terminal.Active := AActive;
    Terminal.Version := Terminal.Version + 1;
    Terminal.UpdatedAt := UtcNowText;
    FRepository.Update(Terminal);
    if Reason <> '' then
    begin
      FRepository.RevokeCredentials(Terminal.Id, UtcNowText, Context.Identity.UserId, Reason);
      FRepository.CancelCodes(Terminal.Id, UtcNowText);
    end;
    if not AActive then
      FRepository.EndSessionsOfTerminal(Terminal.Id, UtcNowText, 'inactivated');
    FRecords.Audit('terminals.update', Terminal.Id, Context);
    Result := Load(Context, Terminal.Id);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TTableTerminalService.GenerateCode(const AToken, AEstablishmentId, AId, ARequestId,
  AOrigin: string): TPairingCode;
var
  Context: TAccessContext;
  Terminal: TTableTerminal;
  Now: string;
begin
  Context := Start(AToken, AEstablishmentId, 'terminals.write', ARequestId, AOrigin);
  try
    LockOrFail(Context, AId);
    Terminal := Load(Context, AId);
    if not Terminal.Active then
      raise ETerminalConflict.Create('terminal_inactive');
    if not Terminal.TableActive then
      raise ETerminalConflict.Create('table_inactive');
    Now := UtcNowText;
    // Um código válido por terminal: o novo substitui os anteriores. A credencial atual continua
    // valendo até o código ser usado (reparear não derruba o tablet antes da troca).
    FRepository.CancelCodes(Terminal.Id, Now);
    Result.Code := TTerminalRules.CodeFromRandom(FTokens.NewToken);
    Result.ExpiresAt := TTerminalRules.AddSeconds(Now, PairingCodeSeconds);
    FRepository.InsertCode(NewId, Terminal.Id, SecretHash(Result.Code), Result.ExpiresAt, Context.Identity.UserId, Now);
    FRecords.Audit('terminals.pairing_code', Terminal.Id, Context);
    Result.Terminal := Load(Context, Terminal.Id);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TTableTerminalService.Revoke(const AToken, AEstablishmentId, AId, ARequestId,
  AOrigin: string): TTableTerminal;
var
  Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'terminals.write', ARequestId, AOrigin);
  try
    LockOrFail(Context, AId);
    FRepository.RevokeCredentials(LowerCase(AId), UtcNowText, Context.Identity.UserId, 'revoked');
    FRepository.CancelCodes(LowerCase(AId), UtcNowText);
    FRepository.EndSessionsOfTerminal(LowerCase(AId), UtcNowText, 'revoked');
    FRecords.Audit('terminals.revoke', LowerCase(AId), Context);
    Result := Load(Context, AId);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TTableTerminalService.GenerateTableCode(const AToken, AEstablishmentId, ATableId, ARequestId,
  AOrigin: string): TTableCode;
var
  Context: TAccessContext;
  TableId: string;
  TableActive: Boolean;
begin
  Context := Start(AToken, AEstablishmentId, 'floor.write', ARequestId, AOrigin);
  try
    TableId := LowerCase(ATableId);
    Result := Default(TTableCode);
    if not IsCanonicalId(TableId) or
      not FRepository.TableDetails(Context.Scope.EstablishmentId, TableId, Result.TableIdentification,
        Result.RoomName, TableActive) then
      raise ERecordNotFound.Create('not_found');
    if not TableActive then
      raise ETerminalConflict.Create('table_inactive');
    // O código é o identificador já cadastrado da mesa; não há geração nem alteração.
    Result.Code := Result.TableIdentification;
    Result.TableId := TableId;
    Result.CreatedAt := UtcNowText;
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TTableTerminalService.StartSession(const ASecret, APin, ATableCode, ARequestId,
  AOrigin: string; out ACreated: Boolean): TAttendanceSession;
begin
  Result := StartAttendance(ASecret, APin, ATableCode, ARequestId, AOrigin, ACreated);
end;

function TTableTerminalService.ReadSession(const ASecret, ARequestId, AOrigin: string): TTabletSessionState;
var
  Identity_: TTerminalIdentity;
  Now: string;
begin
  Identity_ := BeginTabletIdentity(ASecret);
  try
    Result := Default(TTabletSessionState);
    Now := UtcNowText;
    // Comanda paga/encerrada libera o aparelho; a sessão ativa é a única que vale.
    FRepository.EndStaleSessions(Identity_.TerminalId, Now);
    if not FRepository.FindActiveSession(Identity_.TerminalId, Result.Session) then
    begin
      Result.Session := Default(TAttendanceSession);
      // Fase 9.9: sem sessão válida nenhuma operação de consumidor é liberada; terminais
      // legados com mesa fixa também precisam do PIN do garçom e do código da mesa.
      Result.Required := True;
    end;
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TTableTerminalService.StartAttendance(const ASecret, APin, ATableCode, ARequestId, AOrigin: string;
  out ACreated: Boolean): TAttendanceSession;
var
  Identity_: TTerminalIdentity;
  Code, TableId, TableIdentification, RoomName, PinHmac, LegacyLookup, EmployeeId, EmployeeName, PinHash: string;
  OrderId, Now, AttemptKey: string;
  Unix: Int64;
  Attempt: TLoginAttempt;
  TableActive, TableFound, EmployeeFound, LegacyMatch: Boolean;
  Session: TAttendanceSession;
  Order: TOrder;
begin
  ACreated := False;
  Result := Default(TAttendanceSession);
  // Formato antes da transação: PIN de 6 dígitos e o identificador da mesa.
  if not TTerminalRules.ValidPin(APin) then
    raise EDomainValidation.Create('invalid_field:pin');
  Code := TTerminalRules.NormalizeTableCode(ATableCode);
  if Code = '' then
    raise EDomainValidation.Create('invalid_field:table_code');
  FWork.BeginTransaction;
  try
    Unix := FClock.UnixSeconds;
    Now := UtcNowText;
    if not Identity(ASecret, Identity_) then
      raise ETerminalDenied.Create('invalid_terminal');
    // Fase 9.9: o limite é por terminal E IP; um aparelho não bloqueia os demais da filial.
    AttemptKey := AttendanceKey + ':' + Identity_.TerminalId;
    Attempt := FRepository.ReadAttempt(AttemptKey, AOrigin);
    if Attempt.BlockedUntil > Unix then
    begin
      FRepository.AuditAttendance('tablet.attendance.start', 'limited', Identity_.CompanyId,
        Identity_.EstablishmentId, Identity_.TerminalId, '', ARequestId, AOrigin, Unix);
      raise EAttendanceThrottled.Create(Attempt.BlockedUntil - Unix);
    end;
    if (Attempt.WindowStart = 0) or (Unix - Attempt.WindowStart >= PairingWindowSeconds) then
    begin
      Attempt.WindowStart := Unix;
      Attempt.Failures := 0;
      Attempt.BlockedUntil := 0;
    end;
    // O terminal fica travado: dois toques simultâneos não abrem duas sessões/comandas.
    if not FRepository.Lock(Identity_.EstablishmentId, Identity_.TerminalId) then
      raise ETerminalDenied.Create('invalid_terminal');
    TableFound := FRepository.FindTableByCode(Identity_.EstablishmentId, Code, TableId,
      TableIdentification, RoomName, TableActive);
    // HMAC (Fase 9.9) primeiro; o lookup SHA-256 legado continua aceito e é migrado na mesma
    // transação após a verificação Argon2id, sem invalidar PINs silenciosamente.
    PinHmac := '';
    if (FPinKey <> nil) and FPinKey.Available then
      PinHmac := FPinKey.Hmac(APin);
    LegacyLookup := SecretHash(APin);
    EmployeeFound := FRepository.FindEmployeePin(Identity_.CompanyId, Identity_.EstablishmentId, PinHmac,
      LegacyLookup, EmployeeId, EmployeeName, PinHash, LegacyMatch) and (FHasher <> nil) and
      FHasher.VerifyPassword(PinHash, APin);
    if not TableFound or not TableActive or not EmployeeFound then
    begin
      Inc(Attempt.Failures);
      if Attempt.Failures >= PairingMaxFailures then
        Attempt.BlockedUntil := Unix + PairingBlockSeconds;
      FRepository.SaveAttempt(AttemptKey, AOrigin, Attempt);
      FRepository.AuditAttendance('tablet.attendance.start', 'denied', Identity_.CompanyId,
        Identity_.EstablishmentId, Identity_.TerminalId, '', ARequestId, AOrigin, Unix);
      // Resposta única: não revela se o funcionário, o PIN ou a mesa existem.
      if TableFound and not TableActive then
        raise EAttendanceRejected.Create('table_inactive');
      raise EAttendanceRejected.Create('invalid_credentials');
    end;
    FRepository.ClearAttempt(AttemptKey, AOrigin);
    // Migração autenticada: o PIN antigo só é convertido depois de o Argon2id confirmar o valor.
    if LegacyMatch and (PinHmac <> '') then
      FRepository.SavePinHmac(EmployeeId, PinHmac, Now, Unix);
    FRepository.EndStaleSessions(Identity_.TerminalId, Now);
    if FRepository.FindActiveSession(Identity_.TerminalId, Session) then
    begin
      if Session.TableId = TableId then
      begin
        if Session.EmployeeId <> EmployeeId then
          // Outro funcionário assume a mesma mesa: a sessão anterior termina e a nova nasce.
          FRepository.EndSession(Session.Id, Now, 'assumed')
        else
        begin
          // Reenvio idempotente do mesmo garçom na mesma mesa.
          FRepository.AuditAttendance('tablet.attendance.start', 'success', Identity_.CompanyId,
            Identity_.EstablishmentId, Identity_.TerminalId, EmployeeId, ARequestId, AOrigin, Unix);
          Result := Session;
          FWork.Commit;
          Exit;
        end;
      end
      else
      begin
        FRepository.EndSession(Session.Id, Now, 'switched');
        FRepository.AuditAttendance('tablet.attendance.switch', 'success', Identity_.CompanyId,
          Identity_.EstablishmentId, Identity_.TerminalId, Session.EmployeeId, ARequestId, AOrigin, Unix);
      end;
    end;
    // A comanda de salão da mesa: a aberta continua (o garçom assume) ou uma nova é aberta.
    OrderId := FOrders.CurrentTableOrder(Identity_.EstablishmentId, TableId);
    if OrderId = '' then
    begin
      Order := Default(TOrder);
      Order.Id := NewId;
      Order.CompanyId := Identity_.CompanyId;
      Order.EstablishmentId := Identity_.EstablishmentId;
      Order.Channel := 'salon';
      Order.TableId := TableId;
      Order.ServiceFeeBps := FOrders.ServiceFeeBps(Identity_.EstablishmentId);
      Order.Status := osOpen;
      Order.EstimatedMinutes := -1;
      Order.BusinessDate := LocalBusinessDate;
      Order.Number := FOrders.NextNumber(Identity_.EstablishmentId, Order.BusinessDate);
      Order.OpenedBy := EmployeeId;
      Order.AttendantId := EmployeeId;
      Order.OpenedAt := Now;
      Order.Version := 1;
      try
        FOrders.Insert(Order);
        OrderId := Order.Id;
      except
        on E: EOrderConflict do
        begin
          // Outro garçom/terminal abriu a mesa ao mesmo tempo: usa a comanda dele.
          if E.Message <> 'table_occupied' then
            raise;
          OrderId := FOrders.CurrentTableOrder(Identity_.EstablishmentId, TableId);
          if OrderId = '' then
            raise EOrderConflict.Create('attendance_changed');
        end;
      end;
    end;
    if not FOrders.Lock(Identity_.EstablishmentId, OrderId) or
      not FOrders.Find(Identity_.EstablishmentId, OrderId, True, Order) then
      raise EOrderConflict.Create('attendance_changed');
    if (Order.Channel <> 'salon') or (Order.TableId <> TableId) then
      raise EOrderConflict.Create('attendance_changed');
    if Order.Status <> osOpen then
      raise EOrderConflict.Create('attendance_closed');
    if Order.AttendantId <> EmployeeId then
    begin
      // Comanda existente: registra o funcionário responsável (rastreabilidade da gorjeta).
      Order.AttendantId := EmployeeId;
      Inc(Order.Version);
      FOrders.Update(Order);
    end;
    Result.Id := NewId;
    Result.CompanyId := Identity_.CompanyId;
    Result.EstablishmentId := Identity_.EstablishmentId;
    Result.TerminalId := Identity_.TerminalId;
    Result.TableId := TableId;
    Result.TableIdentification := TableIdentification;
    Result.RoomName := RoomName;
    Result.EmployeeId := EmployeeId;
    Result.EmployeeName := EmployeeName;
    Result.OrderId := Order.Id;
    Result.OrderNumber := Order.Number;
    Result.Status := TOrderRules.StatusText(Order.Status);
    Result.OpenedAt := Now;
    FRepository.InsertSession(Result);
    FRepository.AuditAttendance('tablet.attendance.start', 'success', Identity_.CompanyId,
      Identity_.EstablishmentId, Identity_.TerminalId, EmployeeId, ARequestId, AOrigin, Unix);
    ACreated := True;
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TTableTerminalService.Pair(const ACode, APlatform, AModel, ARequestId, AOrigin: string;
  out ASecret: string): TTerminalIdentity;
begin
  Result := PairAs(ACode, APlatform, AModel, ARequestId, AOrigin, 'tablet', ASecret);
end;

function TTableTerminalService.PairDisplay(const ACode, APlatform, AModel, ARequestId, AOrigin: string;
  out ASecret: string): TTerminalIdentity;
begin
  Result := PairAs(ACode, APlatform, AModel, ARequestId, AOrigin, 'display', ASecret);
end;

function AddDaysText(const AAt: string; const ADays: Integer): string;
var Value: TDateTime;
begin
  Result := AAt;
  if (ADays > 0) and TryISO8601ToDate(AAt, Value, True) then
    Result := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"', IncDay(Value, ADays));
end;

function TTableTerminalService.PairAs(const ACode, APlatform, AModel, ARequestId, AOrigin, AKind: string;
  out ASecret: string): TTerminalIdentity;
var
  Code, Now, Rejection, Blocker, CleanPlatform, CleanModel, ExpiresAt: string;
  Unix: Int64;
  Attempt: TLoginAttempt;
  Row: TPairingCodeRow;

  function Sanitized(const AText: string; const AMax: Integer): string;
  var
    C: Char;
  begin
    Result := '';
    for C in Trim(AText) do
      if (Ord(C) >= 32) and (Result.Length < AMax) then
        Result := Result + C;
  end;

begin
  ASecret := '';
  Row := Default(TPairingCodeRow);
  Code := TTerminalRules.NormalizeCode(ACode);
  FWork.BeginTransaction;
  try
    Unix := FClock.UnixSeconds;
    Now := UtcNowText;
    Attempt := FRepository.ReadAttempt(PairingKey, AOrigin);
    if Attempt.BlockedUntil > Unix then
    begin
      FRepository.AuditTablet('tablet.pair', 'limited', '', '', '', ARequestId, AOrigin, Unix);
      raise EPairingThrottled.Create(Attempt.BlockedUntil - Unix);
    end;
    if (Attempt.WindowStart = 0) or (Unix - Attempt.WindowStart >= PairingWindowSeconds) then
    begin
      Attempt.WindowStart := Unix;
      Attempt.Failures := 0;
      Attempt.BlockedUntil := 0;
    end;
    // A linha do código fica travada: dois tablets com o mesmo código não pareiam juntos.
    Rejection := '';
    if (Code = '') or not FRepository.FindCode(SecretHash(Code), Row) or (Row.CancelledAt <> '') then
      Rejection := 'pairing_code_invalid'
    else if Row.ConsumedAt <> '' then
      Rejection := 'pairing_code_used'
    else if Row.ExpiresAt <= Now then
      Rejection := 'pairing_code_expired';
    if Rejection <> '' then
    begin
      Inc(Attempt.Failures);
      if Attempt.Failures >= PairingMaxFailures then
        Attempt.BlockedUntil := Unix + PairingBlockSeconds;
      FRepository.SaveAttempt(PairingKey, AOrigin, Attempt);
      FRepository.AuditTablet('tablet.pair', 'denied', '', '', Row.TerminalId, ARequestId, AOrigin, Unix);
      raise EPairingRejected.Create(Rejection);
    end;
    // Código correto, mas o terminal ou a mesa foram inativados depois de gerá-lo.
    Blocker := FRepository.PairingBlocker(Row.TerminalId, AKind);
    if Blocker <> '' then
    begin
      FRepository.AuditTablet('tablet.pair', 'denied', '', '', Row.TerminalId, ARequestId, AOrigin, Unix);
      raise EPairingRejected.Create(Blocker);
    end;
    if not FRepository.ConsumeCode(Row.Id, Now) then
      raise EPairingRejected.Create('pairing_code_used');
    // Reparear: a credencial anterior (outro aparelho ou reinstalação) deixa de valer.
    FRepository.RevokeCredentials(Row.TerminalId, Now, '', 'repaired');
    ASecret := FTokens.NewToken;
    ExpiresAt := '';
    if AKind = 'display' then
      ExpiresAt := AddDaysText(Now, FRepository.PanelCredentialDays(Row.TerminalId));
    FRepository.InsertCredential(NewId, Row.TerminalId, SecretHash(ASecret), Now, ExpiresAt);
    FRepository.Touch(Row.TerminalId, Now);
    // O pareamento não altera o nome escolhido no gerenciamento, inclusive em cadastros legados.
    CleanPlatform := Sanitized(APlatform, 40);
    CleanModel := Sanitized(AModel, 80);
    FRepository.SaveDeviceMetadata(Row.TerminalId, CleanPlatform, CleanModel);
    FRepository.ClearAttempt(PairingKey, AOrigin);
    if not FRepository.Identify(SecretHash(ASecret), AKind, UtcNowText, Result) then
      raise EPairingRejected.Create('terminal_inactive');
    FRepository.AuditTablet('tablet.pair', 'success', Result.CompanyId, Result.EstablishmentId, Result.TerminalId,
      ARequestId, AOrigin, Unix);
    FWork.Commit;
  except
    on E: Exception do
    begin
      ASecret := '';
      Fail(E);
      raise;
    end;
  end;
end;

function TTableTerminalService.IdentifyCustomer(const ASecret, ACpf, ARequestId, AOrigin: string): Boolean;
const
  CustomerKey = 'tablet.cpf';
var
  Identity_: TTerminalIdentity;
  Session: TAttendanceSession;
  Order: TOrder;
  Contact: TCustomerContact;
  Digits, Now, AttemptKey: string;
  C: Char;
  Unix: Int64;
  Attempt: TLoginAttempt;
begin
  Result := False;
  FWork.BeginTransaction;
  try
    Unix := FClock.UnixSeconds;
    Now := UtcNowText;
    if not Identity(ASecret, Identity_) then
      raise ETerminalDenied.Create('invalid_terminal');
    if not FRepository.FindActiveSession(Identity_.TerminalId, Session) then
      raise ETerminalConflict.Create('attendance_required');
    // Limite por terminal e IP: o CPF não vira oráculo de cadastro.
    AttemptKey := CustomerKey + ':' + Identity_.TerminalId;
    Attempt := FRepository.ReadAttempt(AttemptKey, AOrigin);
    if Attempt.BlockedUntil > Unix then
    begin
      FRepository.AuditTablet('tablet.customer', 'limited', Identity_.CompanyId,
        Identity_.EstablishmentId, Identity_.TerminalId, ARequestId, AOrigin, Unix);
      raise EAttendanceThrottled.Create(Attempt.BlockedUntil - Unix);
    end;
    if (Attempt.WindowStart = 0) or (Unix - Attempt.WindowStart >= PairingWindowSeconds) then
    begin
      Attempt.WindowStart := Unix;
      Attempt.Failures := 0;
      Attempt.BlockedUntil := 0;
    end;
    Digits := '';
    for C in ACpf do
      if CharInSet(C, ['0'..'9']) then
        Digits := Digits + C;
    if (Length(Digits) <> 11) or not TOrderRules.ValidCustomerDocument(Digits) then
    begin
      Inc(Attempt.Failures);
      if Attempt.Failures >= PairingMaxFailures then
        Attempt.BlockedUntil := Unix + PairingBlockSeconds;
      FRepository.SaveAttempt(AttemptKey, AOrigin, Attempt);
      FRepository.AuditTablet('tablet.customer', 'denied', Identity_.CompanyId,
        Identity_.EstablishmentId, Identity_.TerminalId, ARequestId, AOrigin, Unix);
      FWork.Commit;
      raise EDomainValidation.Create('invalid_field:cpf');
    end;
    if not FRepository.FindCustomerByDocument(Identity_.CompanyId, Digits, Contact) then
    begin
      // CPF desconhecido: segue sem identificação, sem criar cadastro fictício.
      Inc(Attempt.Failures);
      if Attempt.Failures >= PairingMaxFailures then
        Attempt.BlockedUntil := Unix + PairingBlockSeconds;
      FRepository.SaveAttempt(AttemptKey, AOrigin, Attempt);
      // outcome aceito pelo CHECK da auditoria; o código do CPF desconhecido não é registrado.
      FRepository.AuditTablet('tablet.customer', 'denied', Identity_.CompanyId,
        Identity_.EstablishmentId, Identity_.TerminalId, ARequestId, AOrigin, Unix);
      FWork.Commit;
      Exit;
    end;
    FRepository.ClearAttempt(AttemptKey, AOrigin);
    if (FOrders = nil) or not FOrders.Lock(Identity_.EstablishmentId, Session.OrderId) or
      not FOrders.Find(Identity_.EstablishmentId, Session.OrderId, False, Order) then
      raise EOrderConflict.Create('attendance_changed');
    if (Order.TableId <> Session.TableId) or (Order.Status <> osOpen) then
      raise EOrderConflict.Create('attendance_changed');
    if Order.CustomerId <> '' then
    begin
      if not SameText(Order.CustomerId, Contact.Id) then
        raise ETerminalConflict.Create('customer_locked');
    end
    else
    begin
      // CRM: o CPF do cliente não altera o CPF da nota fiscal (customer_document).
      Order.CustomerId := Contact.Id;
      Order.CustomerName := Contact.Name;
      Order.CustomerPhone := Contact.Phone;
      Inc(Order.Version);
      FOrders.Update(Order);
    end;
    Result := True;
    FRepository.AuditTablet('tablet.customer', 'success', Identity_.CompanyId,
      Identity_.EstablishmentId, Identity_.TerminalId, ARequestId, AOrigin, Unix);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

procedure TTableTerminalService.SkipCustomer(const ASecret, ARequestId, AOrigin: string);
var
  Identity_: TTerminalIdentity;
  Session: TAttendanceSession;
begin
  FWork.BeginTransaction;
  try
    if not Identity(ASecret, Identity_) then
      raise ETerminalDenied.Create('invalid_terminal');
    if not FRepository.FindActiveSession(Identity_.TerminalId, Session) then
      raise ETerminalConflict.Create('attendance_required');
    FRepository.SaveCustomerSkipped(Session.Id, UtcNowText);
    FRepository.AuditTablet('tablet.customer', 'success', Identity_.CompanyId,
      Identity_.EstablishmentId, Identity_.TerminalId, ARequestId, AOrigin, FClock.UnixSeconds);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

procedure TTableTerminalService.DeleteTerminal(const AToken, AEstablishmentId, AId: string;
  const AExpectedVersion: Integer; const ARequestId, AOrigin: string);
var
  Context: TAccessContext;
  Terminal: TTableTerminal;
  Session: TAttendanceSession;
begin
  Context := Start(AToken, AEstablishmentId, 'terminals.write', ARequestId, AOrigin);
  try
    LockOrFail(Context, AId);
    Terminal := Load(Context, AId);
    if (AExpectedVersion > 0) and (Terminal.Version <> AExpectedVersion) then
      raise EVersionConflict.Create('version_conflict');
    if FRepository.FindActiveSession(Terminal.Id, Session) then
      raise ETerminalConflict.Create('active_attendance');
    if FRepository.HasHistory(Terminal.Id) then
      raise ETerminalConflict.Create('record_in_use');
    FRepository.PurgeTerminal(Terminal.Id, UtcNowText);
    FRecords.Audit('terminals.delete', Terminal.Id, Context);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TTableTerminalService.IdentityKind(const ASecret, AKind: string;
  out AIdentity: TTerminalIdentity): Boolean;
begin
  Result := TTerminalRules.ValidSecret(ASecret) and
    FRepository.Identify(SecretHash(ASecret), AKind, UtcNowText, AIdentity);
end;

function TTableTerminalService.Identity(const ASecret: string; out AIdentity: TTerminalIdentity): Boolean;
begin
  Result := IdentityKind(ASecret, 'tablet', AIdentity);
end;

function TTableTerminalService.CurrentAs(const ASecret, ARequestId, AOrigin, AKind: string): TTerminalIdentity;
var
  Now: string;
begin
  FWork.BeginTransaction;
  try
    if not IdentityKind(ASecret, AKind, Result) then
      raise ETerminalDenied.Create('invalid_terminal');
    Now := UtcNowText;
    if TTerminalRules.TouchDue(Result.LastSeenAt, Now) then
    begin
      FRepository.Touch(Result.TerminalId, Now);
      Result.LastSeenAt := Now;
    end;
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TTableTerminalService.Current(const ASecret, ARequestId, AOrigin: string): TTerminalIdentity;
begin
  Result := CurrentAs(ASecret, ARequestId, AOrigin, 'tablet');
end;

function TTableTerminalService.CurrentDisplay(const ASecret, ARequestId, AOrigin: string): TTerminalIdentity;
begin
  Result := CurrentAs(ASecret, ARequestId, AOrigin, 'display');
end;

function TTableTerminalService.LogoDisplay(const ASecret, ARequestId, AOrigin: string;
  out AMediaType: string): TBytes;
var
  Identity_: TTerminalIdentity;
begin
  FWork.BeginTransaction;
  try
    if not IdentityKind(ASecret, 'display', Identity_) then
      raise ETerminalDenied.Create('invalid_terminal');
    if not FRepository.ReadLogo(Identity_.CompanyId, AMediaType, Result) then
      raise ERecordNotFound.Create('not_found');
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TTableTerminalService.Logo(const ASecret, ARequestId, AOrigin: string; out AMediaType: string): TBytes;
var
  Identity_: TTerminalIdentity;
begin
  FWork.BeginTransaction;
  try
    if not Identity(ASecret, Identity_) then
      raise ETerminalDenied.Create('invalid_terminal');
    if not FRepository.ReadLogo(Identity_.CompanyId, AMediaType, Result) then
      raise ERecordNotFound.Create('not_found');
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

// Abre a transação e devolve a filial/empresa da credencial (401 se não vale mais).
function TTableTerminalService.BeginTablet(const ASecret: string): TRecordScope;
var
  Identity_: TTerminalIdentity;
begin
  Identity_ := BeginTabletIdentity(ASecret);
  Result.CompanyId := Identity_.CompanyId;
  Result.EstablishmentId := Identity_.EstablishmentId;
end;

function TTableTerminalService.BeginTabletIdentity(const ASecret: string): TTerminalIdentity;
begin
  FWork.BeginTransaction;
  try
    if not Identity(ASecret, Result) then
      raise ETerminalDenied.Create('invalid_terminal');
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TTableTerminalService.SalonMenu(const AScope: TRecordScope; const AAt: string): TArray<TMenuViewItem>;
var
  Rows: TArray<TMenuViewItem>;
  Keys: TArray<string>;
  I: Integer;
begin
  Rows := FCatalog.MenuView(AScope.CompanyId, AScope.EstablishmentId, 'salon', AAt);
  SetLength(Keys, Length(Rows));
  for I := 0 to High(Rows) do
    Keys[I] := Rows[I].ProductId;
  Result := nil;
  for I in TTerminalRules.FirstOccurrences(Keys) do
    Result := Result + [Rows[I]];
end;

function TTableTerminalService.Menu(const ASecret, ARequestId, AOrigin: string): TTabletMenu;
var
  Scope: TRecordScope;
begin
  Scope := BeginTablet(ASecret);
  try
    Result.At := UtcNowText;
    Result.Items := SalonMenu(Scope, Result.At);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TTableTerminalService.ProductOptions(const ASecret, AProductId, ARequestId,
  AOrigin: string): TArray<TOptionGroup>;
var
  Scope: TRecordScope;
  Item: TMenuViewItem;
  Menu: TArray<TMenuViewItem>;
  Found: Boolean;
  G, O: Integer;
begin
  if FOrders = nil then
    raise ENotSupportedException.Create('tablet_options_not_configured');
  Scope := BeginTablet(ASecret);
  try
    Found := False;
    Menu := SalonMenu(Scope, UtcNowText);
    if IsCanonicalId(LowerCase(AProductId)) then
      for Item in Menu do
        if (Item.ProductId = LowerCase(AProductId)) and Item.HasPrice then
        begin
          Found := True;
          Break;
        end;
    if not Found then
      raise ERecordNotFound.Create('not_found');
    Result := FOrders.OptionGroups(Scope.CompanyId, LowerCase(AProductId));
    // Fase 9.4: sabores de grupo 'average' levam o preço vigente do produto no salão (o preço do
    // item é a média; o envio recalcula com as mesmas regras do Desktop).
    for G := 0 to High(Result) do
      if Result[G].Pricing = 'average' then
        for O := 0 to High(Result[G].Options) do
          for Item in Menu do
            if (Item.ProductId = Result[G].Options[O].ProductId) and Item.HasPrice then
            begin
              Result[G].Options[O].HasPrice := True;
              Result[G].Options[O].PriceCents := Item.AmountCents;
              Break;
            end;
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TTableTerminalService.ProductImage(const ASecret, AImageId, AIfNoneMatch, ARequestId, AOrigin: string;
  out AMediaType, AETag: string; out ANotModified: Boolean): TBytes;
var
  Scope: TRecordScope;
  Item: TMenuViewItem;
  Image: TProductImage;
  Found: Boolean;
begin
  if FImages = nil then
    raise ENotSupportedException.Create('tablet_images_not_configured');
  Scope := BeginTablet(ASecret);
  try
    Found := False;
    if IsCanonicalId(LowerCase(AImageId)) then
      for Item in SalonMenu(Scope, UtcNowText) do
        if Item.ImageId = LowerCase(AImageId) then
        begin
          Found := True;
          Break;
        end;
    if not Found or not FCatalog.FindImage(Scope.CompanyId, LowerCase(AImageId), Image) then
      raise ERecordNotFound.Create('not_found');
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
  AMediaType := Image.MediaType;
  AETag := '"' + Image.Sha256 + '"';
  ANotModified := TTerminalRules.ETagMatches(AIfNoneMatch, AETag);
  if ANotModified then
    Result := nil
  else
    Result := FImages.Load(Image.Id);
end;


{ Fase 9.5: chamados da mesa }

function TTableTerminalService.TabletRequests(const ASecret, ARequestId, AOrigin: string): TArray<TServiceRequest>;
var
  Identity_: TTerminalIdentity;
  Request: TServiceRequest;
  Current: string;
begin
  if FOrders = nil then
    raise ENotSupportedException.Create('tablet_requests_not_configured');
  Identity_ := BeginTabletIdentity(ASecret);
  try
    // Fase 9.7: sem sessão de mesa não há chamado; a tela de início cuida do garçom.
    if Identity_.TableId = '' then
    begin
      FWork.Commit;
      Exit;
    end;
    // Só os do atendimento atual (ou feitos sem comanda): o chamado de um atendimento encerrado não
    // aparece para a próxima pessoa da mesa, mas continua na lista do funcionário até ser resolvido.
    Current := FOrders.CurrentTableOrder(Identity_.EstablishmentId, Identity_.TableId);
    Result := nil;
    for Request in FRepository.ListRequests(Identity_.EstablishmentId, Identity_.TableId, True) do
      if (Request.OrderId = '') or (Request.OrderId = Current) then
        Result := Result + [Request];
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TTableTerminalService.CreateRequest(const ASecret, AKind, AAttendanceId, ARequestId, AOrigin: string;
  out ACreated: Boolean): TServiceRequest;
var
  Identity_: TTerminalIdentity;
  Request: TServiceRequest;
  Attendance, Current: string;
begin
  ACreated := False;
  if FOrders = nil then
    raise ENotSupportedException.Create('tablet_requests_not_configured');
  if not TTerminalRules.ValidRequestKind(AKind) then
    raise EDomainValidation.Create('invalid_field:kind');
  Attendance := LowerCase(AAttendanceId);
  if (Attendance <> '') and not IsCanonicalId(Attendance) then
    raise EDomainValidation.Create('invalid_field:attendance_id');
  Identity_ := BeginTabletIdentity(ASecret);
  try
    if Identity_.TableId = '' then
      raise ETerminalConflict.Create('attendance_required');
    // O terminal fica travado: dois toques simultâneos não criam dois chamados.
    if not FRepository.Lock(Identity_.EstablishmentId, Identity_.TerminalId) then
      raise ETerminalDenied.Create('invalid_terminal');
    Current := FOrders.CurrentTableOrder(Identity_.EstablishmentId, Identity_.TableId);
    if Attendance <> Current then
      raise ETerminalConflict.Create('attendance_changed');
    if (AKind = 'bill') and (Current = '') then
      raise ETerminalConflict.Create('attendance_required');
    if FRepository.FindOpenRequest(Identity_.EstablishmentId, Identity_.TableId, AKind, Result) then
    begin
      FWork.Commit;
      Exit;
    end;
    Request := Default(TServiceRequest);
    Request.Id := NewId;
    Request.CompanyId := Identity_.CompanyId;
    Request.EstablishmentId := Identity_.EstablishmentId;
    Request.TableId := Identity_.TableId;
    Request.TerminalId := Identity_.TerminalId;
    Request.OrderId := Current;
    Request.Kind := AKind;
    Request.Status := 'pending';
    Request.CreatedAt := UtcNowText;
    FRepository.InsertRequest(Request);
    FRepository.AuditTablet('tablet.service_requests.' + AKind, 'success', Identity_.CompanyId,
      Identity_.EstablishmentId, Identity_.TerminalId, ARequestId, AOrigin, FClock.UnixSeconds);
    if not FRepository.FindRequest(Identity_.EstablishmentId, Request.Id, Result) then
      raise ERecordNotFound.Create('not_found');
    ACreated := True;
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TTableTerminalService.CancelRequest(const ASecret, AId, ARequestId, AOrigin: string): TServiceRequest;
var
  Identity_: TTerminalIdentity;
  Request: TServiceRequest;
  Next: string;
begin
  Identity_ := BeginTabletIdentity(ASecret);
  try
    // Chamado de outra mesa (ou filial) não existe para este tablet.
    if not IsCanonicalId(LowerCase(AId)) or not FRepository.LockRequest(Identity_.EstablishmentId, LowerCase(AId)) or
      not FRepository.FindRequest(Identity_.EstablishmentId, LowerCase(AId), Request) or
      (Request.TableId <> Identity_.TableId) then
      raise ERecordNotFound.Create('not_found');
    Next := TTerminalRules.RequestTransition(Request.Status, 'cancel');
    if Next = '' then
      raise ETerminalConflict.Create('service_request_not_pending');
    FRepository.SaveRequestStatus(Request.Id, Next, '', UtcNowText);
    FRepository.AuditTablet('tablet.service_requests.cancel', 'success', Identity_.CompanyId,
      Identity_.EstablishmentId, Identity_.TerminalId, ARequestId, AOrigin, FClock.UnixSeconds);
    if not FRepository.FindRequest(Identity_.EstablishmentId, Request.Id, Result) then
      raise ERecordNotFound.Create('not_found');
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TTableTerminalService.ListServiceRequests(const AToken, AEstablishmentId: string; const AOpenOnly: Boolean;
  const ARequestId, AOrigin: string): TArray<TServiceRequest>;
var
  Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'service_requests.read', ARequestId, AOrigin);
  try
    Result := FRepository.ListRequests(Context.Scope.EstablishmentId, '', AOpenOnly);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

// Confirmar (visto) ou resolver: a linha fica travada; outro funcionário que agiu antes vence
// (409 service_request_closed para quem chegou depois).
function TTableTerminalService.ChangeRequest(const AToken, AEstablishmentId, AId, AAction, ARequestId,
  AOrigin: string): TServiceRequest;
var
  Context: TAccessContext;
  Request: TServiceRequest;
  Next: string;
begin
  Context := Start(AToken, AEstablishmentId, 'service_requests.write', ARequestId, AOrigin);
  try
    if not IsCanonicalId(LowerCase(AId)) or not FRepository.LockRequest(Context.Scope.EstablishmentId, LowerCase(AId)) or
      not FRepository.FindRequest(Context.Scope.EstablishmentId, LowerCase(AId), Request) then
      raise ERecordNotFound.Create('not_found');
    Next := TTerminalRules.RequestTransition(Request.Status, AAction);
    if Next = '' then
      raise ETerminalConflict.Create('service_request_closed');
    FRepository.SaveRequestStatus(Request.Id, Next, Context.Identity.UserId, UtcNowText);
    FRecords.Audit('service_requests.' + AAction, Request.Id, Context);
    if not FRepository.FindRequest(Context.Scope.EstablishmentId, Request.Id, Result) then
      raise ERecordNotFound.Create('not_found');
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

function TTableTerminalService.AcknowledgeRequest(const AToken, AEstablishmentId, AId, ARequestId,
  AOrigin: string): TServiceRequest;
begin
  Result := ChangeRequest(AToken, AEstablishmentId, AId, 'acknowledge', ARequestId, AOrigin);
end;

function TTableTerminalService.ResolveRequest(const AToken, AEstablishmentId, AId, ARequestId,
  AOrigin: string): TServiceRequest;
begin
  Result := ChangeRequest(AToken, AEstablishmentId, AId, 'resolve', ARequestId, AOrigin);
end;

end.
