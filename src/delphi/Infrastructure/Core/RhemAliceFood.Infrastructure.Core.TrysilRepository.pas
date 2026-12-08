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
  TRepository<T: class> = class(TInterfacedObject)
  strict private
    FDb: TAppDbContext;
    FDbRef: IInterface; // mantém o contexto vivo enquanto o repositório existir
    procedure RequireTransaction;
    procedure Translate(const E: Exception);
  strict protected
    // Coluna do pai para TListQuery.ParentId; '' quando a entidade não tem pai.
    function ParentColumn: string; virtual;
    // Valida a entidade lida do banco (dado gravado fora da aplicação é rejeitado).
    procedure Loaded(const AEntity: T); virtual; abstract;
    procedure MarkCreated(const AEntity: T; const AAt: string); virtual; abstract;
    procedure MarkUpdated(const AEntity: T; const AAt: string); virtual; abstract;
  public
    constructor Create(const ADb: TAppDbContext);
    function New: T;
    function FindById(const AId: string): T;
    function List(const AQuery: TListQuery): TListResult<T>;
    procedure Add(const AEntity: T);
    procedure Update(const AEntity: T);
  end;

implementation

uses
  Data.DB, FireDAC.Stan.Error, Trysil.Filter, Trysil.Generics.Collections, Trysil.Exceptions,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Infrastructure.Core.Database;

constructor TRepository<T>.Create(const ADb: TAppDbContext);
begin
  inherited Create;
  FDb := ADb;
  FDbRef := ADb;
end;

procedure TRepository<T>.RequireTransaction;
begin
  // Tudo roda na transação aberta pelo serviço (BEGIN IMMEDIATE, ADR-0006).
  if not FDb.IsActive then
    raise EInvalidOpException.Create('repository_requires_transaction');
end;

procedure TRepository<T>.Translate(const E: Exception);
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

function TRepository<T>.ParentColumn: string;
begin
  Result := '';
end;

function TRepository<T>.New: T;
begin
  // O Trysil reserva a chave técnica na criação: precisa da transação aberta.
  RequireTransaction;
  Result := FDb.Context.CreateEntity<T>;
end;

function TRepository<T>.FindById(const AId: string): T;
var
  Filter: TTFilter;
  Items: TTList<T>;
begin
  RequireTransaction;
  Result := nil;
  Filter := TTFilter.Create('id = :id');
  Filter.AddParameter('id', ftWideString, 36, AId);
  Items := FDb.Context.CreateEntityList<T>;
  try
    FDb.Context.Select<T>(Items, Filter);
    if Items.Count = 1 then
      Result := Items[0];
  finally
    Items.Free; // a lista não é dona das entidades (identity map)
  end;
  if Assigned(Result) then
    Loaded(Result);
end;

function TRepository<T>.List(const AQuery: TListQuery): TListResult<T>;
var
  Conditions: TArray<string>;
  Filter: TTFilter;
  Items: TTList<T>;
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

  Result.Total := FDb.Context.SelectCount<T>(Filter);
  Items := FDb.Context.CreateEntityList<T>;
  try
    FDb.Context.Select<T>(Items, Filter);
    SetLength(Result.Items, Items.Count);
    for I := 0 to Items.Count - 1 do
    begin
      Loaded(Items[I]);
      Result.Items[I] := Items[I];
    end;
  finally
    Items.Free;
  end;
end;

procedure TRepository<T>.Add(const AEntity: T);
var
  At: string;
begin
  RequireTransaction;
  At := UtcTimestamp;
  MarkCreated(AEntity, At);
  try
    FDb.Context.Insert<T>(AEntity);
    // Relê a linha: versão inicial (1) e valores aplicados pelo banco.
    FDb.Context.Refresh<T>(AEntity);
  except
    on E: Exception do
    begin
      Translate(E);
      raise;
    end;
  end;
end;

procedure TRepository<T>.Update(const AEntity: T);
begin
  RequireTransaction;
  MarkUpdated(AEntity, UtcTimestamp);
  try
    FDb.Context.Update<T>(AEntity);
  except
    on E: Exception do
    begin
      Translate(E);
      raise;
    end;
  end;
end;

end.
