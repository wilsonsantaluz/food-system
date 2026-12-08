unit RhemAliceFood.Application.Core.Service;

// Base dos serviços de aplicação no escopo empresa/filial. Fluxo comum de cada operação:
// autenticar -> transação -> escopo resolvido no servidor -> autorizar -> executar -> commit.
// Negação de acesso confirma a transação (a auditoria da negação é gravada); o resto é desfeito.
// Um serviço vive uma requisição e é dono do contexto de persistência (IUnitOfWork); os
// repositórios da subclasse precisam ser soltos antes dele (destrutor).

interface

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Domain.Core.Listing;

type
  // Quem chama: token da sessão e rastreio da requisição.
  TCaller = record
    Token, RequestId, Origin: string;
    class function Create(const AToken, ARequestId, AOrigin: string): TCaller; static;
  end;

  TScopedService = class
  strict private
    FWork: IUnitOfWork;
    FDirectory: IScopeDirectory;
    FAuthorizer: IAuthorizer;
    FSessions: ISessionAuthenticator;
    procedure Run(const ACaller: TCaller; const ACompanyId, AEstablishmentId, APermission: string;
      const ABranchRead: Boolean; const AAction: TProc<TAccessContext>);
  protected
    // ABranchRead: quem está vinculado a uma filial alcança o que é da empresa.
    procedure RunCompany(const ACaller: TCaller; const ACompanyId, APermission: string; const ABranchRead: Boolean;
      const AAction: TProc<TAccessContext>);
    procedure RunEstablishment(const ACaller: TCaller; const AEstablishmentId, APermission: string;
      const ABranchRead: Boolean; const AAction: TProc<TAccessContext>);
    procedure Audit(const AAction, AId: string; const AContext: TAccessContext);
    // Passo de um fluxo em várias transações (ex.: gravar antes e depois de chamar a SEFAZ), sem
    // nova autenticação: o contexto já foi autorizado por Run. Falha desfaz só este passo.
    procedure InTransaction(const AAction: TProc);
    // Id normalizado; ERecordNotFound quando não é um UUID.
    class function RecordId(const AId: string): string; static;
    class function NewId: string; static;
    // Instante UTC (ISO 8601, segundos) e data comercial local (AAAA-MM-DD, dia de operação).
    class function UtcNow: string; static;
    class function BusinessDate: string; static;
    class procedure CheckQuery(const AQuery: TListQuery; const ASortFields: array of string); static;
    // Referência mantida em uma alteração pode estar inativa (permite inativar o pai).
    class procedure CheckTarget(const AState: TReferenceState; const AField: string;
      const AChanged: Boolean); static;
  public
    constructor Create(const AWork: IUnitOfWork; const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer;
      const ASessions: ISessionAuthenticator);
    destructor Destroy; override;
  end;

implementation

uses
  System.StrUtils, System.DateUtils, RhemAliceFood.Application.Core.Errors, RhemAliceFood.Application.Core.Transactions,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Core.Formats;

class function TCaller.Create(const AToken, ARequestId, AOrigin: string): TCaller;
begin
  Result.Token := AToken;
  Result.RequestId := ARequestId;
  Result.Origin := AOrigin;
end;

constructor TScopedService.Create(const AWork: IUnitOfWork; const ADirectory: IScopeDirectory;
  const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create;
  FWork := AWork;
  FDirectory := ADirectory;
  FAuthorizer := AAuthorizer;
  FSessions := ASessions;
end;

destructor TScopedService.Destroy;
begin
  // Quem usa a conexão do contexto sai antes dele.
  FSessions := nil;
  FAuthorizer := nil;
  FDirectory := nil;
  FWork := nil;
  inherited;
end;

procedure TScopedService.Run(const ACaller: TCaller; const ACompanyId, AEstablishmentId, APermission: string;
  const ABranchRead: Boolean; const AAction: TProc<TAccessContext>);
var
  Identity: TSessionIdentity;
  Scope: TRecordScope;
begin
  Identity := FSessions.Authenticate(ACaller.Token, ACaller.Origin, ACaller.RequestId);
  FWork.BeginTransaction;
  try
    Scope.CompanyId := LowerCase(ACompanyId);
    Scope.EstablishmentId := LowerCase(AEstablishmentId);
    if Scope.EstablishmentId <> '' then
    begin
      if not IsCanonicalId(Scope.EstablishmentId) or
        not FDirectory.ResolveEstablishment(Scope.EstablishmentId, Scope.CompanyId) then
        raise ERecordNotFound.Create('scope_not_found');
    end
    else if not IsCanonicalId(Scope.CompanyId) or not FDirectory.CompanyExists(Scope.CompanyId) then
      raise ERecordNotFound.Create('scope_not_found');
    AAction(FAuthorizer.Demand(Identity, APermission, Scope, ABranchRead, ACaller.RequestId, ACaller.Origin));
    FWork.Commit;
  except
    on E: Exception do
    begin
      EndFailedTransaction(FWork, E);
      raise;
    end;
  end;
end;

procedure TScopedService.RunCompany(const ACaller: TCaller; const ACompanyId, APermission: string;
  const ABranchRead: Boolean; const AAction: TProc<TAccessContext>);
begin
  Run(ACaller, ACompanyId, '', APermission, ABranchRead, AAction);
end;

procedure TScopedService.RunEstablishment(const ACaller: TCaller; const AEstablishmentId, APermission: string;
  const ABranchRead: Boolean; const AAction: TProc<TAccessContext>);
begin
  if AEstablishmentId = '' then
    raise ERecordNotFound.Create('scope_not_found');
  Run(ACaller, '', AEstablishmentId, APermission, ABranchRead, AAction);
end;

procedure TScopedService.InTransaction(const AAction: TProc);
begin
  FWork.BeginTransaction;
  try
    AAction;
    FWork.Commit;
  except
    on E: Exception do
    begin
      EndFailedTransaction(FWork, E);
      raise;
    end;
  end;
end;

procedure TScopedService.Audit(const AAction, AId: string; const AContext: TAccessContext);
begin
  FDirectory.Audit(AAction, AId, AContext);
end;

class function TScopedService.RecordId(const AId: string): string;
begin
  Result := LowerCase(AId);
  if not IsCanonicalId(Result) then
    raise ERecordNotFound.Create('not_found');
end;

class function TScopedService.NewId: string;
begin
  Result := LowerCase(Copy(GUIDToString(TGUID.NewGuid), 2, 36));
end;

class function TScopedService.UtcNow: string;
begin
  Result := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"', TTimeZone.Local.ToUniversalTime(Now));
end;

class function TScopedService.BusinessDate: string;
begin
  Result := FormatDateTime('yyyy"-"mm"-"dd', Now);
end;

class procedure TScopedService.CheckQuery(const AQuery: TListQuery; const ASortFields: array of string);
begin
  if (AQuery.Page < 1) or (AQuery.Page > 100000) or (AQuery.PageSize < 1) or (AQuery.PageSize > 100) or
    (AQuery.Active < -1) or (AQuery.Active > 1) or (Length(AQuery.Search) > 120) then
    raise EDomainValidation.Create('invalid_filter');
  if (AQuery.SortField <> '') and (AQuery.SortField <> 'active') and
    not MatchStr(AQuery.SortField, ASortFields) then
    raise EDomainValidation.Create('invalid_sort');
end;

class procedure TScopedService.CheckTarget(const AState: TReferenceState; const AField: string;
  const AChanged: Boolean);
begin
  if AState = rfMissing then
    raise EDomainValidation.Create('invalid_reference:' + AField);
  if AChanged and (AState = rfInactive) then
    raise EDomainValidation.Create('inactive_reference:' + AField);
end;

end.
