unit RhemAliceFood.Application.Core.RecordService;

// Serviço genérico de cadastro (listar, ler, incluir, alterar, excluir) sobre TScopedService e
// IScopedRepository<T>. Um cadastro concreto só declara a política (permissões, auditoria,
// escopo, ordenações) e, se precisar, regras extras em BeforeSave/BeforeRemove. Substitui os
// cinco casos de uso por entidade do ADR-0026.
// Fluxo da gravação: validação no domínio -> referências (ausente: invalid_reference; inativa
// em campo novo/alterado: inactive_reference) -> repositório -> auditoria. Tudo na transação.

interface

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Service,
  RhemAliceFood.Application.Core.Dto, RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Core.Entity;

type
  TRecordPolicy = record
    ReadPermission, WritePermission: string;
    // Prefixo das ações auditadas: '<Audit>.create', '.update', '.delete'.
    Audit: string;
    // Quem está vinculado a uma filial alcança o cadastro da empresa (leitura/gravação).
    BranchRead, BranchWrite: Boolean;
    // Escopo da rota: filial (True) ou empresa.
    ByEstablishment: Boolean;
    SortFields: TArray<string>;
  end;

  TRecordService<TData: record; TEntity: TScopedEntity> = class(TScopedService)
  strict private
    FRepository: IScopedRepository<TEntity>;
    FPolicy: TRecordPolicy;
    procedure Run(const ACaller: TCaller; const AScopeId, APermission: string; const ABranch: Boolean;
      const AAction: TProc<TAccessContext>);
    function Load(const AContext: TAccessContext; const AId: string): TEntity;
    function ScopeOf(const AContext: TAccessContext): string;
    procedure CheckReferences(const AEntity: TEntity; const APrevious: TData; const AIsNew: Boolean);
  strict protected
    // Regras além da validação do record (unicidade de negócio, efeitos em outro cadastro).
    procedure BeforeSave(const AContext: TAccessContext; const AEntity: TEntity; const AIsNew: Boolean); virtual;
    procedure BeforeRemove(const AContext: TAccessContext; const AEntity: TEntity); virtual;
    class function ToDto(const AEntity: TEntity): TRecordDto<TData>; static;
    property Repository: IScopedRepository<TEntity> read FRepository;
  public
    constructor Create(const AWork: IUnitOfWork; const ARepository: IScopedRepository<TEntity>;
      const APolicy: TRecordPolicy; const ADirectory: IScopeDirectory; const AAuthorizer: IAuthorizer;
      const ASessions: ISessionAuthenticator);
    destructor Destroy; override;
    function List(const ACaller: TCaller; const AScopeId: string;
      const AQuery: TListQuery): TListResult<TRecordDto<TData>>;
    function Get(const ACaller: TCaller; const AScopeId, AId: string): TRecordDto<TData>;
    function Add(const ACaller: TCaller; const AScopeId: string; const AInput: TRecordInput<TData>): TRecordDto<TData>;
    function Change(const ACaller: TCaller; const AScopeId, AId: string; const AInput: TRecordInput<TData>;
      const AExpectedVersion: Integer): TRecordDto<TData>;
    procedure Remove(const ACaller: TCaller; const AScopeId, AId: string; const AExpectedVersion: Integer);
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, RhemAliceFood.Domain.Core.Exceptions;

constructor TRecordService<TData, TEntity>.Create(const AWork: IUnitOfWork;
  const ARepository: IScopedRepository<TEntity>; const APolicy: TRecordPolicy; const ADirectory: IScopeDirectory;
  const AAuthorizer: IAuthorizer; const ASessions: ISessionAuthenticator);
begin
  inherited Create(AWork, ADirectory, AAuthorizer, ASessions);
  FRepository := ARepository;
  FPolicy := APolicy;
end;

destructor TRecordService<TData, TEntity>.Destroy;
begin
  FRepository := nil;
  inherited;
end;

procedure TRecordService<TData, TEntity>.Run(const ACaller: TCaller; const AScopeId, APermission: string;
  const ABranch: Boolean; const AAction: TProc<TAccessContext>);
begin
  if FPolicy.ByEstablishment then
    RunEstablishment(ACaller, AScopeId, APermission, ABranch, AAction)
  else
    RunCompany(ACaller, AScopeId, APermission, ABranch, AAction);
end;

function TRecordService<TData, TEntity>.ScopeOf(const AContext: TAccessContext): string;
begin
  if FPolicy.ByEstablishment then
    Result := AContext.Scope.EstablishmentId
  else
    Result := AContext.Scope.CompanyId;
end;

function TRecordService<TData, TEntity>.Load(const AContext: TAccessContext; const AId: string): TEntity;
begin
  Result := FRepository.Find(ScopeOf(AContext), RecordId(AId));
  if Result = nil then
    raise ERecordNotFound.Create('not_found');
end;

class function TRecordService<TData, TEntity>.ToDto(const AEntity: TEntity): TRecordDto<TData>;
begin
  Result.Id := AEntity.Id;
  Result.CompanyId := AEntity.CompanyId;
  Result.EstablishmentId := AEntity.EstablishmentId;
  Result.Data := TRecordEntity<TData>(TObject(AEntity)).Data;
  Result.Active := AEntity.Active;
  Result.Version := AEntity.Version;
  Result.CreatedAt := AEntity.CreatedAt;
  Result.UpdatedAt := AEntity.UpdatedAt;
end;

procedure TRecordService<TData, TEntity>.CheckReferences(const AEntity: TEntity; const APrevious: TData;
  const AIsNew: Boolean);
var
  Field, Target, Before: string;
  Previous: TRecordEntity<TData>;
begin
  for Field in FRepository.References do
  begin
    Target := TRecordEntity<TData>(TObject(AEntity)).FieldText(Field);
    if Target = '' then
      Continue;
    Before := '';
    if not AIsNew then
    begin
      // Valor anterior lido de uma cópia, sem tocar a entidade do contexto.
      Previous := TRecordEntity<TData>.Create;
      try
        Previous.Restore(APrevious);
        Before := Previous.FieldText(Field);
      finally
        Previous.Free;
      end;
    end;
    CheckTarget(FRepository.ReferenceState(Field, AEntity.CompanyId, AEntity.EstablishmentId, Target), Field,
      AIsNew or (Target <> Before));
  end;
end;

procedure TRecordService<TData, TEntity>.BeforeSave(const AContext: TAccessContext; const AEntity: TEntity;
  const AIsNew: Boolean);
begin
end;

procedure TRecordService<TData, TEntity>.BeforeRemove(const AContext: TAccessContext; const AEntity: TEntity);
begin
end;

function TRecordService<TData, TEntity>.List(const ACaller: TCaller; const AScopeId: string;
  const AQuery: TListQuery): TListResult<TRecordDto<TData>>;
var
  Found: TListResult<TRecordDto<TData>>;
  Query: TListQuery;
begin
  Query := AQuery;
  CheckQuery(Query, FPolicy.SortFields);
  Run(ACaller, AScopeId, FPolicy.ReadPermission, FPolicy.BranchRead,
    procedure(AContext: TAccessContext)
    var
      Page: TListResult<TEntity>;
      I: Integer;
    begin
      Page := FRepository.Page(ScopeOf(AContext), Query);
      Found.Total := Page.Total;
      SetLength(Found.Items, Length(Page.Items));
      for I := 0 to High(Page.Items) do
        Found.Items[I] := ToDto(Page.Items[I]);
    end);
  Result := Found;
end;

function TRecordService<TData, TEntity>.Get(const ACaller: TCaller; const AScopeId, AId: string): TRecordDto<TData>;
var
  Found: TRecordDto<TData>;
begin
  Run(ACaller, AScopeId, FPolicy.ReadPermission, FPolicy.BranchRead,
    procedure(AContext: TAccessContext)
    begin
      Found := ToDto(Load(AContext, AId));
    end);
  Result := Found;
end;

function TRecordService<TData, TEntity>.Add(const ACaller: TCaller; const AScopeId: string;
  const AInput: TRecordInput<TData>): TRecordDto<TData>;
var
  Saved: TRecordDto<TData>;
  Input: TRecordInput<TData>;
begin
  Input := AInput;
  Run(ACaller, AScopeId, FPolicy.WritePermission, FPolicy.BranchWrite,
    procedure(AContext: TAccessContext)
    var
      Entity: TEntity;
      Establishment: string;
    begin
      Establishment := '';
      if FPolicy.ByEstablishment then
        Establishment := AContext.Scope.EstablishmentId;
      Entity := FRepository.New;
      TRecordEntity<TData>(TObject(Entity)).Define(AContext.Scope.CompanyId, Establishment, Input.Data, Input.Active);
      CheckReferences(Entity, Default(TData), True);
      BeforeSave(AContext, Entity, True);
      FRepository.Add(Entity);
      Audit(FPolicy.Audit + '.create', Entity.Id, AContext);
      Saved := ToDto(Entity);
    end);
  Result := Saved;
end;

function TRecordService<TData, TEntity>.Change(const ACaller: TCaller; const AScopeId, AId: string;
  const AInput: TRecordInput<TData>; const AExpectedVersion: Integer): TRecordDto<TData>;
var
  Saved: TRecordDto<TData>;
  Input: TRecordInput<TData>;
begin
  Input := AInput;
  Run(ACaller, AScopeId, FPolicy.WritePermission, FPolicy.BranchWrite,
    procedure(AContext: TAccessContext)
    var
      Entity: TEntity;
      Previous: TData;
    begin
      Entity := Load(AContext, AId);
      Previous := TRecordEntity<TData>(TObject(Entity)).Data;
      TRecordEntity<TData>(TObject(Entity)).Change(Input.Data, Input.Active, AExpectedVersion);
      CheckReferences(Entity, Previous, False);
      BeforeSave(AContext, Entity, False);
      FRepository.Update(Entity);
      Audit(FPolicy.Audit + '.update', Entity.Id, AContext);
      Saved := ToDto(Entity);
    end);
  Result := Saved;
end;

procedure TRecordService<TData, TEntity>.Remove(const ACaller: TCaller; const AScopeId, AId: string;
  const AExpectedVersion: Integer);
begin
  Run(ACaller, AScopeId, FPolicy.WritePermission, FPolicy.BranchWrite,
    procedure(AContext: TAccessContext)
    var
      Entity: TEntity;
    begin
      Entity := Load(AContext, AId);
      Entity.CheckVersion(AExpectedVersion, True);
      BeforeRemove(AContext, Entity);
      FRepository.Remove(Entity);
      Audit(FPolicy.Audit + '.delete', Entity.Id, AContext);
    end);
end;

end.
