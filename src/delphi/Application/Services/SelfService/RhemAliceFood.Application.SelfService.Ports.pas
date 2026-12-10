unit RhemAliceFood.Application.SelfService.Ports;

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
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.SelfService.TerminalRules;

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
    AcknowledgedByName, ResolvedByName, TabName: string;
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

  // Uma das comandas abertas da mesa. O tablet mostra só nome e número (sem valores).
  TTableTab = record
    OrderId, Name: string;
    OrderNumber: Integer;
    Current: Boolean;
  end;

  TTableTabs = record
    Tabs: TArray<TTableTab>;
    SelfOpen: Boolean;
    // A filial usa cartão-comanda: o tablet pede o código ao confirmar (e não troca de comanda).
    CodeRequired: Boolean;
  end;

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
    // O chamado de conta é por comanda (AOrderId); os demais continuam um por mesa.
    function FindOpenRequest(const AEstablishmentId, ATableId, AKind, AOrderId: string;
      out ARequest: TServiceRequest): Boolean;
    // Comandas abertas da mesa, na ordem de abertura.
    function ListTableTabs(const AEstablishmentId, ATableId: string): TArray<TTableTab>;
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




function SecretHash(const ASecret: string): string;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.Hash, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

function SecretHash(const ASecret: string): string;
begin
  Result := LowerCase(THashSHA2.GetHashString(ASecret));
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

end.
