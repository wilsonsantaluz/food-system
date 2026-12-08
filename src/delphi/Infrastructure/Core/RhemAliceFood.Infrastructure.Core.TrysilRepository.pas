unit RhemAliceFood.Infrastructure.Core.TrysilRepository;

// Repositório genérico sobre o Trysil (equivalente a um Repository<T> com Entity Framework).
// - Sem SQL escrito à mão: o Trysil gera SELECT/INSERT/UPDATE; filtros são parametrizados.
// - Busca pela chave de negócio (coluna "id", UUID); o rowid é só a chave técnica do ORM.
// - Concorrência otimista: UPDATE ... WHERE version = versão carregada (EVersionConflict).
// - As entidades pertencem ao TAppDbContext da requisição; nada aqui as libera.

interface

uses
  System.SysUtils, RhemAliceFood.Domain.Core.Repositories,
  RhemAliceFood.Infrastructure.Context.AppDbContext;

type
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
    // Coluna do pai para TListQuery.ParentId; '' quando a entidade não tem pai.
    function ParentColumn: string; virtual;
    // Copia a linha para a entidade e valida (dado gravado fora da aplicação é rejeitado).
    procedure Load(const ARow: TRow; const AEntity: TEntity); virtual; abstract;
    procedure Store(const AEntity: TEntity; const ARow: TRow); virtual; abstract;
    procedure Stamp(const AEntity: TEntity; const AAt: string; const ACreating: Boolean); virtual; abstract;
  public
    constructor Create(const ADb: TAppDbContext);
    function New: TEntity;
    function FindById(const AId: string): TEntity;
    function List(const AQuery: TListQuery): TListResult<TEntity>;
    procedure Add(const AEntity: TEntity);
    procedure Update(const AEntity: TEntity);
  end;

implementation

uses
  Data.DB, FireDAC.Stan.Error, Trysil.Filter, Trysil.Generics.Collections, Trysil.Exceptions,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Infrastructure.Core.Database;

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
      ekFKViolated: raise EDomainValidation.Create('invalid_parent');
    end;
end;

function TRepository<TRow, TEntity>.ParentColumn: string;
begin
  Result := '';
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
var
  Filter: TTFilter;
  Items: TTList<TRow>;
begin
  RequireTransaction;
  Result := nil;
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

function TRepository<TRow, TEntity>.List(const AQuery: TListQuery): TListResult<TEntity>;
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
    for I := 0 to Items.Count - 1 do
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

end.
