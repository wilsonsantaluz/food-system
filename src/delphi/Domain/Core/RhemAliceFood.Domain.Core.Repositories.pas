unit RhemAliceFood.Domain.Core.Repositories;

// Tipos comuns dos contratos de repositório.
//
// Posse das entidades (como o DbContext do Entity Framework): toda entidade devolvida
// por um repositório pertence ao contexto de persistência da requisição e é liberada
// junto com ele. Quem usa o repositório nunca chama Free numa entidade.

interface

type
  // Consulta paginada (ADR-0004): página a partir de 1, tamanho 1..100.
  TListQuery = record
    Page, PageSize: Integer;
    Active: Integer;     // -1: todos, 0: inativos, 1: ativos
    Search: string;      // busca literal no nome; '' = sem busca
    ParentId: string;    // filtro pelo pai; '' = sem filtro
  end;

  TListResult<T> = record
    Items: TArray<T>;
    Total: Int64;
  end;

implementation

end.
