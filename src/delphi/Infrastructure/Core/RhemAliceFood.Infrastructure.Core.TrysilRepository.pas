unit RhemAliceFood.Infrastructure.Core.TrysilRepository;

// Repositório genérico sobre o Trysil (equivalente a um Repository<T> com Entity Framework).
// - Sem SQL escrito à mão: o Trysil gera SELECT/INSERT/UPDATE/DELETE; filtros são parametrizados.
// - Busca pela chave de negócio (coluna "id", UUID); o rowid é só a chave técnica do ORM.
// - Concorrência otimista: UPDATE ... WHERE version = versão carregada (EVersionConflict).
// - As entidades pertencem ao TAppDbContext da requisição; nada aqui as libera.
// - Listagem (Page): escopo, situação, busca literal sem distinção de maiúsculas, filtros exatos
//   e ordenação só com os nomes que o repositório especializado declara em ListSpec.

interface

uses
  System.SysUtils, Trysil.Types, Trysil.Attributes,
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Core.Entity,
  RhemAliceFood.Domain.Core.Repositories,
  RhemAliceFood.Infrastructure.Core.AppDbContext;

type
  // O que a listagem aceita. Nomes são colunas da tabela.
  TListSpec = record
    ScopeColumn: string;              // 'company_id' ou 'establishment_id'; '' = sem escopo
    SearchColumns: TArray<string>;    // ?q= (basta uma conter o texto)
    SortColumns: TArray<string>;      // ?sort= (além de "active")
    NumericColumns: TArray<string>;   // ordenadas sem LOWER
    FilterColumns: TArray<string>;    // filtros exatos
    DefaultOrder: string;
  end;

  // TRow é a linha mapeada pelo Trysil; TEntity é a entidade do domínio, sem ORM.
  TRepository<TRow: class; TEntity: class, constructor> = class(TInterfacedObject)
  strict private
    FDb: TAppDbContext;
    FDbRef: IInterface; // mantém o contexto vivo enquanto o repositório existir
    procedure RequireTransaction;
    procedure Translate(const E: Exception);
    function Materialize(const ARow: TRow): TEntity;
    function RowOf(const AEntity: TEntity): TRow;
  strict protected
    // Coluna do pai para TListQuery.ParentId (List); '' quando a entidade não tem pai.
    function ParentColumn: string; virtual;
    // Busca, filtros e ordenação aceitos por Page.
    function ListSpec: TListSpec; virtual;
    // Código da violação de chave estrangeira na gravação.
    function ReferenceError: string; virtual;
    // Copia a linha para a entidade (dado gravado fora da aplicação pode ser rejeitado).
    procedure Load(const ARow: TRow; const AEntity: TEntity); virtual; abstract;
    procedure Store(const AEntity: TEntity; const ARow: TRow); virtual; abstract;
    procedure Stamp(const AEntity: TEntity; const AAt: string; const ACreating: Boolean); virtual; abstract;
  public
    constructor Create(const ADb: TAppDbContext);
    function New: TEntity;
    function FindById(const AId: string): TEntity;
    function Find(const AScopeId, AId: string): TEntity;
    function List(const AQuery: RhemAliceFood.Domain.Core.Repositories.TListQuery):
      RhemAliceFood.Domain.Core.Repositories.TListResult<TEntity>;
    function Page(const AScopeId: string; const AQuery: RhemAliceFood.Domain.Core.Listing.TListQuery):
      RhemAliceFood.Domain.Core.Listing.TListResult<TEntity>;
    procedure Add(const AEntity: TEntity);
    procedure Update(const AEntity: TEntity);
    procedure Remove(const AEntity: TEntity);
  end;

  // Colunas comuns dos cadastros por empresa. A subclasse declara [TTable] e [TSequence].
  TScopedRow = class
  public
    [TPrimaryKey]
    [TColumn('rowid')]
    RowId: TTPrimaryKey;
    [TColumn('id')]
    Id: String;
    [TColumn('company_id')]
    CompanyId: String;
    [TColumn('active')]
    Active: Integer;
    [TColumn('created_at')]
    CreatedAt: String;
    [TColumn('updated_at')]
    UpdatedAt: String;
    [TVersionColumn]
    [TColumn('version')]
    Version: TTVersion;
  end;

  // Repositório de cadastro por empresa: cuida das colunas comuns; a subclasse, dos campos.
  TEntityRepository<TRow: TScopedRow; TEntity: TScopedEntity, constructor> = class(TRepository<TRow, TEntity>)
  strict protected
    procedure Load(const ARow: TRow; const AEntity: TEntity); override;
    procedure Store(const AEntity: TEntity; const ARow: TRow); override;
    procedure Stamp(const AEntity: TEntity; const AAt: string; const ACreating: Boolean); override;
    function ReferenceError: string; override;
    procedure LoadFields(const ARow: TRow; const AEntity: TEntity); virtual; abstract;
    procedure StoreFields(const AEntity: TEntity; const ARow: TRow); virtual; abstract;
  end;

// Texto opcional: vazio é gravado como NULL.
function NullIfEmpty(const AText: string): TTNullable<String>;

implementation

uses
  System.StrUtils, Data.DB, FireDAC.Stan.Error, Trysil.Filter, Trysil.Generics.Collections, Trysil.Exceptions,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Infrastructure.Core.Database;

function NullIfEmpty(const AText: string): TTNullable<String>;
begin
  if AText = '' then
    Result := nil
  else
    Result := AText;
end;

constructor TRepository<TRow, TEntity>.Create(const ADb: TAppDbContext);
begin
  inherited Create;
  FDb := ADb;
  FDbRef := ADb;
end;

procedure TRepository<TRow, TEntity>.RequireTransaction;
begin
  // Tudo roda na transação aberta pelo serviço (BEGIN IMMEDIATE, ADR-0006).
  if not FDb.IsActive then
    raise EInvalidOpException.Create('repository_requires_transaction');
end;

procedure TRepository<TRow, TEntity>.Translate(const E: Exception);
begin
  if E is ETConcurrentUpdateException then
    raise EVersionConflict.Create('version_conflict');
  if IsDuplicateKey(E) then
    raise EDuplicateRecord.Create('duplicate_record');
  if E is EFDDBEngineException then
    case EFDDBEngineException(E).Kind of
      ekFKViolated: raise EDomainValidation.Create(ReferenceError);
    end;
end;

function TRepository<TRow, TEntity>.ParentColumn: string;
begin
  Result := '';
end;

function TRepository<TRow, TEntity>.ListSpec: TListSpec;
begin
  Result := Default(TListSpec);
  Result.SearchColumns := ['name'];
  Result.DefaultOrder := 'id';
end;

function TRepository<TRow, TEntity>.ReferenceError: string;
begin
  Result := 'invalid_parent';
end;

function TRepository<TRow, TEntity>.Materialize(const ARow: TRow): TEntity;
var
  Entity: TObject;
begin
  // Uma entidade por linha carregada, como o identity map do Trysil.
  if FDb.TryGetEntity(ARow, Entity) then
    Exit(TEntity(Entity));
  Result := TEntity.Create;
  FDb.Attach(ARow, Result);
  Load(ARow, Result);
end;

function TRepository<TRow, TEntity>.RowOf(const AEntity: TEntity): TRow;
begin
  Result := TRow(FDb.RowOf(AEntity));
end;

function TRepository<TRow, TEntity>.New: TEntity;
var
  Row: TRow;
begin
  // O Trysil reserva a chave técnica na criação: precisa da transação aberta.
  RequireTransaction;
  Row := FDb.Context.CreateEntity<TRow>;
  Result := TEntity.Create;
  FDb.Attach(Row, Result);
end;

function TRepository<TRow, TEntity>.FindById(const AId: string): TEntity;
begin
  Result := Find('', AId);
end;

function TRepository<TRow, TEntity>.Find(const AScopeId, AId: string): TEntity;
var
  Filter: TTFilter;
  Items: TTList<TRow>;
  Scope: string;
begin
  RequireTransaction;
  Result := nil;
  Scope := ListSpec.ScopeColumn;
  if (AScopeId <> '') and (Scope <> '') then
  begin
    Filter := TTFilter.Create('id = :id AND ' + Scope + ' = :scope');
    Filter.AddParameter('scope', ftWideString, 36, AScopeId);
  end
  else
    Filter := TTFilter.Create('id = :id');
  Filter.AddParameter('id', ftWideString, 36, AId);
  Items := FDb.Context.CreateEntityList<TRow>;
  try
    FDb.Context.Select<TRow>(Items, Filter);
    if Items.Count = 1 then
      Result := Materialize(Items[0]);
  finally
    Items.Free; // a lista não é dona das linhas (identity map)
  end;
end;

function TRepository<TRow, TEntity>.List(const AQuery: RhemAliceFood.Domain.Core.Repositories.TListQuery):
  RhemAliceFood.Domain.Core.Repositories.TListResult<TEntity>;
var
  Conditions: TArray<string>;
  Filter: TTFilter;
  Items: TTList<TRow>;
  I: Integer;
begin
  RequireTransaction;
  // Filtros opcionais; busca literal (POSITION), sensível a maiúsculas; ordem estável por id.
  Conditions := [];
  if AQuery.Active <> -1 then
    Conditions := Conditions + ['active = :active'];
  if AQuery.Search <> '' then
    Conditions := Conditions + ['POSITION(CAST(:q AS VARCHAR(120)) IN name) > 0'];
  if (ParentColumn <> '') and (AQuery.ParentId <> '') then
    Conditions := Conditions + [ParentColumn + ' = :parent'];
  Filter := TTFilter.Create(String.Join(' AND ', Conditions),
    (AQuery.Page - 1) * AQuery.PageSize, AQuery.PageSize, 'id');
  if AQuery.Active <> -1 then
    Filter.AddParameter('active', ftInteger, AQuery.Active);
  if AQuery.Search <> '' then
    Filter.AddParameter('q', ftWideString, 120, AQuery.Search);
  if (ParentColumn <> '') and (AQuery.ParentId <> '') then
    Filter.AddParameter('parent', ftWideString, 36, AQuery.ParentId);

  Result.Total := FDb.Context.SelectCount<TRow>(Filter);
  Items := FDb.Context.CreateEntityList<TRow>;
  try
    FDb.Context.Select<TRow>(Items, Filter);
    SetLength(Result.Items, Items.Count);
    for I := 0 to High(Result.Items) do
      Result.Items[I] := Materialize(Items[I]);
  finally
    Items.Free;
  end;
end;

function TRepository<TRow, TEntity>.Page(const AScopeId: string;
  const AQuery: RhemAliceFood.Domain.Core.Listing.TListQuery): RhemAliceFood.Domain.Core.Listing.TListResult<TEntity>;
var
  Spec: TListSpec;
  Conditions, Search: TArray<string>;
  Column, Order: string;
  Filter: TTFilter;
  Items: TTList<TRow>;
  I: Integer;
begin
  RequireTransaction;
  Spec := ListSpec;
  Conditions := [];
  if Spec.ScopeColumn <> '' then
    Conditions := Conditions + [Spec.ScopeColumn + ' = :scope'];
  if AQuery.Active <> -1 then
    Conditions := Conditions + ['active = :active'];
  // Busca literal, sem curingas nem SQL do cliente.
  if (AQuery.Search <> '') and (Length(Spec.SearchColumns) > 0) then
  begin
    Search := [];
    for Column in Spec.SearchColumns do
      Search := Search + ['POSITION(LOWER(CAST(:q AS VARCHAR(200))) IN LOWER(COALESCE(' + Column + ', ''''))) > 0'];
    Conditions := Conditions + ['(' + String.Join(' OR ', Search) + ')'];
  end;
  for I := 0 to High(AQuery.Filters) do
  begin
    if not MatchStr(AQuery.Filters[I].Name, Spec.FilterColumns) then
      raise EDomainValidation.Create('invalid_filter');
    Conditions := Conditions + [AQuery.Filters[I].Name + ' = :f' + IntToStr(I)];
  end;

  Order := Spec.DefaultOrder;
  if AQuery.SortField <> '' then
  begin
    if (AQuery.SortField <> 'active') and not MatchStr(AQuery.SortField, Spec.SortColumns) then
      raise EDomainValidation.Create('invalid_sort');
    Order := AQuery.SortField;
    // Texto sem distinção de maiúsculas.
    if (Order <> 'active') and not MatchStr(Order, Spec.NumericColumns) then
      Order := 'LOWER(' + Order + ')';
    if AQuery.SortDescending then
      Order := Order + ' DESC';
    Order := Order + ', ' + Spec.DefaultOrder;
  end;
  if Order <> 'id' then
    Order := Order + ', id';

  Filter := TTFilter.Create(String.Join(' AND ', Conditions),
    (AQuery.Page - 1) * AQuery.PageSize, AQuery.PageSize, Order);
  if Spec.ScopeColumn <> '' then
    Filter.AddParameter('scope', ftWideString, 36, AScopeId);
  if AQuery.Active <> -1 then
    Filter.AddParameter('active', ftInteger, AQuery.Active);
  if (AQuery.Search <> '') and (Length(Spec.SearchColumns) > 0) then
    Filter.AddParameter('q', ftWideString, 200, AQuery.Search);
  for I := 0 to High(AQuery.Filters) do
    Filter.AddParameter('f' + IntToStr(I), ftWideString, 200, AQuery.Filters[I].Value);

  Result.Total := FDb.Context.SelectCount<TRow>(Filter);
  Items := FDb.Context.CreateEntityList<TRow>;
  try
    FDb.Context.Select<TRow>(Items, Filter);
    SetLength(Result.Items, Items.Count);
    for I := 0 to High(Result.Items) do
      Result.Items[I] := Materialize(Items[I]);
  finally
    Items.Free;
  end;
end;

procedure TRepository<TRow, TEntity>.Add(const AEntity: TEntity);
var
  Row: TRow;
begin
  RequireTransaction;
  Stamp(AEntity, UtcTimestamp, True);
  Row := RowOf(AEntity);
  Store(AEntity, Row);
  try
    FDb.Context.Insert<TRow>(Row);
    // Relê a linha: versão inicial (1) e valores aplicados pelo banco.
    FDb.Context.Refresh<TRow>(Row);
  except
    on E: Exception do
    begin
      Translate(E);
      raise;
    end;
  end;
  Load(Row, AEntity);
end;

procedure TRepository<TRow, TEntity>.Update(const AEntity: TEntity);
var
  Row: TRow;
begin
  RequireTransaction;
  Stamp(AEntity, UtcTimestamp, False);
  Row := RowOf(AEntity);
  Store(AEntity, Row);
  try
    FDb.Context.Update<TRow>(Row);
  except
    on E: Exception do
    begin
      Translate(E);
      raise;
    end;
  end;
  Load(Row, AEntity); // nova versão
end;

procedure TRepository<TRow, TEntity>.Remove(const AEntity: TEntity);
begin
  RequireTransaction;
  try
    FDb.Context.Delete<TRow>(RowOf(AEntity));
  except
    on E: EFDDBEngineException do
    begin
      // Dependência de negócio ou histórico: 409, nunca cascata.
      if E.Kind = ekFKViolated then
        raise ERecordInUse.Create('record_in_use');
      Translate(E);
      raise;
    end;
    on E: Exception do
    begin
      Translate(E);
      raise;
    end;
  end;
end;

{ TEntityRepository<TRow, TEntity> }

procedure TEntityRepository<TRow, TEntity>.Load(const ARow: TRow; const AEntity: TEntity);
begin
  AEntity.RestoreState(ARow.Id, ARow.CompanyId, ARow.Active = 1, ARow.Version, ARow.CreatedAt, ARow.UpdatedAt);
  LoadFields(ARow, AEntity);
end;

procedure TEntityRepository<TRow, TEntity>.Store(const AEntity: TEntity; const ARow: TRow);
begin
  ARow.Id := AEntity.Id;
  ARow.CompanyId := AEntity.CompanyId;
  ARow.Active := Ord(AEntity.Active);
  ARow.CreatedAt := AEntity.CreatedAt;
  ARow.UpdatedAt := AEntity.UpdatedAt;
  ARow.Version := AEntity.Version;
  StoreFields(AEntity, ARow);
end;

procedure TEntityRepository<TRow, TEntity>.Stamp(const AEntity: TEntity; const AAt: string;
  const ACreating: Boolean);
begin
  if ACreating then
    AEntity.Stamp(AAt, AAt)
  else
    AEntity.Stamp(AEntity.CreatedAt, AAt);
end;

function TEntityRepository<TRow, TEntity>.ReferenceError: string;
begin
  Result := 'invalid_reference';
end;

end.
