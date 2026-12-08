unit RhemAliceFood.Domain.Core.Listing;

// Consulta paginada e estado de referências, comuns às portas de cadastro.

interface

type
  TFieldFilter = record
    Name, Value: string;
  end;

  TListQuery = record
    Page, PageSize, Active: Integer; // Active -1: todos, 0: inativos, 1: ativos.
    Search, SortField: string;
    SortDescending: Boolean;
    Filters: TArray<TFieldFilter>;
  end;

  TListResult<T> = record
    Items: TArray<T>;
    Total: Int64;
  end;

  TReferenceState = (rfMissing, rfInactive, rfActive);

  // Repositório genérico de uma entidade no escopo (empresa ou filial), como o Repository<T>
  // do Entity Framework. As entidades devolvidas pertencem ao contexto de persistência da
  // requisição; ninguém as libera. Repositórios não fazem commit.
  IScopedRepository<T: class> = interface
    // Nova entidade vinculada ao contexto (ainda não gravada).
    function New: T;
    // nil quando não existe no escopo.
    function Find(const AScopeId, AId: string): T;
    // EDomainValidation (invalid_sort/invalid_filter) com nome fora da lista do recurso.
    function Page(const AScopeId: string; const AQuery: TListQuery): TListResult<T>;
    // EDuplicateRecord na unicidade; EVersionConflict na concorrência otimista.
    procedure Add(const AEntity: T);
    procedure Update(const AEntity: T);
    // ERecordInUse quando há dependências.
    procedure Remove(const AEntity: T);
    // Campos (snake_case) que apontam para outros cadastros e o estado do alvo no escopo.
    function References: TArray<string>;
    function ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
  end;

implementation

end.
