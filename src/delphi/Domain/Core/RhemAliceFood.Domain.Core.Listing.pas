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

implementation

end.
