unit RhemAliceFood.Application.Services.Records;

// Casos de uso dos cadastros descritos em RhemAliceFood.Domain.Rules.Resources.
// Fluxo de cada operação: autenticar sessão -> abrir transação -> resolver escopo
// (empresa/estabelecimento) no servidor -> autorizar permissão nesse escopo ->
// validar -> conferir referências ativas -> gravar -> auditar -> commit.
// O escopo vem da rota e é conferido no banco; nunca é aceito do corpo.

interface

uses
  RhemAliceFood.Application.Core.Access,
  System.SysUtils, RhemAliceFood.Domain.Rules.Resources,
  RhemAliceFood.Application.Core.UnitOfWork;

type

  TRecordRow = record
    Id: string;
    Scope: TRecordScope;
    Values: TResourceValues;
    Active: Boolean;
    Version: Integer;
    CreatedAt, UpdatedAt: string;
  end;

  TRecordQuery = record
    Page, PageSize, Active: Integer; // Active -1: todos, 0: inativos, 1: ativos.
    Search: string;
    Filters: TResourceValues;
    // Ordenação opcional por um campo do recurso (lista branca do TResourceRule) ou "active".
    SortField: string;
    SortDescending: Boolean;
    class function Default: TRecordQuery; static;
  end;

  TRecordPage = record
    Items: TArray<TRecordRow>;
    Page, PageSize: Integer;
    Total: Int64;
  end;

  IRecordRepository = interface
    ['{2B7F3A18-77C4-4F0B-A5C4-6E1F5C3B9A20}']
    function ResolveEstablishment(const AEstablishmentId: string; out ACompanyId: string): Boolean;
    function CompanyExists(const ACompanyId: string): Boolean;
    function Find(const ARule: TResourceRule; const AScope: TRecordScope; const AId: string;
      out ARow: TRecordRow): Boolean;
    function List(const ARule: TResourceRule; const AScope: TRecordScope;
      const AQuery: TRecordQuery): TRecordPage;
    procedure CheckReferences(const ARule: TResourceRule; const AScope: TRecordScope;
      const AValues, APrevious: TResourceValues);
    procedure Insert(const ARule: TResourceRule; const ARow: TRecordRow);
    function Update(const ARule: TResourceRule; const ARow: TRecordRow;
      const AExpectedVersion: Integer): Boolean;
    // Exclusão física; False se o registro não existir no escopo. Dependências viram ERecordInUse.
    function Delete(const ARule: TResourceRule; const AScope: TRecordScope;
      const AId: string): Boolean;
    procedure Audit(const AAction, AResourceId: string; const AContext: TAccessContext);
  end;

  TRecordService = class
  private
    FWork: IUnitOfWork;
    FRepository: IRecordRepository;
    FAuthorizer: IAuthorizer;
    FSecurity: ISessionAuthenticator;
    function Start(const AToken: string; const ARule: TResourceRule; const AScope: TRecordScope;
      const AWrite: Boolean; const ARequestId, AOrigin: string): TAccessContext;
    function StartFor(const AToken, APermission: string; const AScope: TRecordScope;
      const ABranchRead: Boolean; const ARequestId, AOrigin: string): TAccessContext;
    procedure Fail(const E: Exception);
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IRecordRepository;
      const AAuthorizer: IAuthorizer; const ASecurity: ISessionAuthenticator);
    destructor Destroy; override;
    function List(const AToken: string; const ARule: TResourceRule; const AScope: TRecordScope;
      const AQuery: TRecordQuery; const ARequestId, AOrigin: string): TRecordPage;
    function Read(const AToken: string; const ARule: TResourceRule; const AScope: TRecordScope;
      const AId, ARequestId, AOrigin: string): TRecordRow;
    function CreateRow(const AToken: string; const ARule: TResourceRule; const AScope: TRecordScope;
      const AInput: TArray<TRawValue>; const ARequestId, AOrigin: string): TRecordRow;
    function UpdateRow(const AToken: string; const ARule: TResourceRule; const AScope: TRecordScope;
      const AId: string; const AInput: TArray<TRawValue>; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string): TRecordRow;
    // Remove definitivamente um registro sem dependências; 409 record_in_use caso contrário.
    procedure DeleteRow(const AToken: string; const ARule: TResourceRule; const AScope: TRecordScope;
      const AId: string; const AExpectedVersion: Integer; const ARequestId, AOrigin: string);
  end;

  IRecordServiceFactory = interface
    ['{0B3F7E52-9A61-4D2E-8C7B-41E0F1A9D3B4}']
    // O chamador é dono do serviço devolvido (escopo de uma requisição).
    function CreateRecordService: TRecordService;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors;

class function TRecordQuery.Default: TRecordQuery;
begin
  Result.Page := 1; Result.PageSize := 25; Result.Active := -1;
  Result.Search := ''; Result.Filters := nil;
  Result.SortField := ''; Result.SortDescending := False;
end;

constructor TRecordService.Create(const AWork: IUnitOfWork; const ARepository: IRecordRepository;
  const AAuthorizer: IAuthorizer; const ASecurity: ISessionAuthenticator);
begin
  inherited Create;
  FWork := AWork; FRepository := ARepository; FAuthorizer := AAuthorizer; FSecurity := ASecurity;
end;

destructor TRecordService.Destroy;
begin
  inherited;
end;

procedure TRecordService.Fail(const E: Exception);
begin
  if not FWork.IsActive then Exit;
  // Negações são auditadas e a auditoria precisa ser gravada.
  if (E is EAccessForbidden) or (E is ESessionDenied) then FWork.Commit
  else FWork.Rollback;
end;

function TRecordService.StartFor(const AToken, APermission: string; const AScope: TRecordScope;
  const ABranchRead: Boolean; const ARequestId, AOrigin: string): TAccessContext;
var Identity: TSessionIdentity; Scope: TRecordScope; CompanyId: string;
begin
  Identity := FSecurity.Authenticate(AToken, AOrigin, ARequestId);
  FWork.BeginTransaction;
  try
    Scope := AScope;
    if Scope.EstablishmentId <> '' then
    begin
      if not IsCanonicalId(Scope.EstablishmentId) or
        not FRepository.ResolveEstablishment(Scope.EstablishmentId, CompanyId) then
        raise ERecordNotFound.Create('scope_not_found');
      Scope.CompanyId := CompanyId;
    end
    else if not IsCanonicalId(Scope.CompanyId) or not FRepository.CompanyExists(Scope.CompanyId) then
      raise ERecordNotFound.Create('scope_not_found');
    Result := FAuthorizer.Demand(Identity, APermission, Scope, ABranchRead, ARequestId, AOrigin);
  except
    on E: Exception do begin Fail(E); raise; end;
  end;
end;

function TRecordService.Start(const AToken: string; const ARule: TResourceRule;
  const AScope: TRecordScope; const AWrite: Boolean; const ARequestId, AOrigin: string): TAccessContext;
var Permission: string;
begin
  if (ARule.Scope = rsEstablishment) and (AScope.EstablishmentId = '') then
    raise ERecordNotFound.Create('scope_not_found');
  if (ARule.Scope = rsCompany) and (AScope.EstablishmentId <> '') then
    raise ERecordNotFound.Create('scope_not_found');
  if AWrite then Permission := ARule.Permission + '.write'
  else Permission := ARule.Permission + '.read';
  // Usuários vinculados a uma filial podem consultar (nunca alterar) o catálogo da empresa.
  Result := StartFor(AToken, Permission, AScope, not AWrite, ARequestId, AOrigin);
end;

function TRecordService.List(const AToken: string; const ARule: TResourceRule;
  const AScope: TRecordScope; const AQuery: TRecordQuery; const ARequestId, AOrigin: string): TRecordPage;
var Context: TAccessContext;
begin
  if (AQuery.Page < 1) or (AQuery.Page > 100000) or (AQuery.PageSize < 1) or (AQuery.PageSize > 100) or
    (AQuery.Active < -1) or (AQuery.Active > 1) or (Length(AQuery.Search) > 120) then
    raise EResourceValidation.Create('invalid_filter');
  if (AQuery.SortField <> '') and (AQuery.SortField <> 'active') and (ARule.FieldIndex(AQuery.SortField) < 0) then
    raise EResourceValidation.Create('invalid_sort');
  Context := Start(AToken, ARule, AScope, False, ARequestId, AOrigin);
  try
    Result := FRepository.List(ARule, Context.Scope, AQuery);
    FWork.Commit;
  except
    on E: Exception do begin Fail(E); raise; end;
  end;
end;

function TRecordService.Read(const AToken: string; const ARule: TResourceRule;
  const AScope: TRecordScope; const AId, ARequestId, AOrigin: string): TRecordRow;
var Context: TAccessContext;
begin
  Context := Start(AToken, ARule, AScope, False, ARequestId, AOrigin);
  try
    // ID de outra empresa/filial responde como inexistente (sem revelar existência).
    if not IsCanonicalId(LowerCase(AId)) or
      not FRepository.Find(ARule, Context.Scope, LowerCase(AId), Result) then
      raise ERecordNotFound.Create('not_found');
    FWork.Commit;
  except
    on E: Exception do begin Fail(E); raise; end;
  end;
end;

function TRecordService.CreateRow(const AToken: string; const ARule: TResourceRule;
  const AScope: TRecordScope; const AInput: TArray<TRawValue>; const ARequestId, AOrigin: string): TRecordRow;
var Context: TAccessContext; Row: TRecordRow;
begin
  Context := Start(AToken, ARule, AScope, True, ARequestId, AOrigin);
  try
    Row := Default(TRecordRow);
    Row.Values := TResourceValidator.Normalize(ARule, AInput, Row.Active, False);
    Row.Id := LowerCase(Copy(GUIDToString(TGUID.NewGuid), 2, 36));
    Row.Scope := Context.Scope;
    Row.Version := 1;
    FRepository.CheckReferences(ARule, Context.Scope, Row.Values, nil);
    FRepository.Insert(ARule, Row);
    FRepository.Audit(ARule.Route + '.create', Row.Id, Context);
    if not FRepository.Find(ARule, Context.Scope, Row.Id, Result) then
      raise ERecordNotFound.Create('created_row_not_readable');
    FWork.Commit;
  except
    on E: Exception do begin Fail(E); raise; end;
  end;
end;

function TRecordService.UpdateRow(const AToken: string; const ARule: TResourceRule;
  const AScope: TRecordScope; const AId: string; const AInput: TArray<TRawValue>;
  const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TRecordRow;
var Context: TAccessContext; Previous, Row: TRecordRow;
begin
  Context := Start(AToken, ARule, AScope, True, ARequestId, AOrigin);
  try
    if not IsCanonicalId(LowerCase(AId)) or
      not FRepository.Find(ARule, Context.Scope, LowerCase(AId), Previous) then
      raise ERecordNotFound.Create('not_found');
    if AExpectedVersion <> Previous.Version then raise ERecordConflict.Create('version_conflict');
    Row := Previous;
    // Alteração substitui todos os campos (PUT): os ausentes voltam ao padrão.
    Row.Values := TResourceValidator.Normalize(ARule, AInput, Row.Active, True);
    Row.Version := Previous.Version + 1;
    FRepository.CheckReferences(ARule, Context.Scope, Row.Values, Previous.Values);
    if not FRepository.Update(ARule, Row, AExpectedVersion) then
      raise ERecordConflict.Create('version_conflict');
    FRepository.Audit(ARule.Route + '.update', Row.Id, Context);
    if not FRepository.Find(ARule, Context.Scope, Row.Id, Result) then
      raise ERecordNotFound.Create('updated_row_not_readable');
    FWork.Commit;
  except
    on E: Exception do begin Fail(E); raise; end;
  end;
end;

procedure TRecordService.DeleteRow(const AToken: string; const ARule: TResourceRule; const AScope: TRecordScope;
  const AId: string; const AExpectedVersion: Integer; const ARequestId, AOrigin: string);
var Context: TAccessContext; Row: TRecordRow;
begin
  Context := Start(AToken, ARule, AScope, True, ARequestId, AOrigin);
  try
    if not IsCanonicalId(LowerCase(AId)) or
      not FRepository.Find(ARule, Context.Scope, LowerCase(AId), Row) then
      raise ERecordNotFound.Create('not_found');
    if (AExpectedVersion > 0) and (AExpectedVersion <> Row.Version) then
      raise ERecordConflict.Create('version_conflict');
    // O Firebird recusa a exclusão referenciada (FK); o repositório traduz para 409.
    if not FRepository.Delete(ARule, Context.Scope, Row.Id) then
      raise ERecordNotFound.Create('not_found');
    FRepository.Audit(ARule.Route + '.delete', Row.Id, Context);
    FWork.Commit;
  except
    on E: Exception do begin Fail(E); raise; end;
  end;
end;

end.
