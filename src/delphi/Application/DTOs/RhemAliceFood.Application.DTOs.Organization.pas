unit RhemAliceFood.Application.DTOs.Organization;

// Objetos de transferência do módulo de organização (entrada e saída dos serviços).
// Desacoplam a API das entidades, que pertencem ao contexto da requisição.

interface

type
  TOrganizationKind = (okEconomicGroup, okCompany, okEstablishment);

  TOrganizationView = record
    Kind: TOrganizationKind;
    Id, ParentId, Name, Cnpj: string; // ParentId: '' para grupo; Cnpj: '' quando ausente
    Active: Boolean;
    Version: Integer;
    CreatedAt, UpdatedAt: string;
  end;

  TOrganizationPage = record
    Items: TArray<TOrganizationView>;
    Page, PageSize: Integer;
    Total: Int64;
  end;

  TOrganizationFilter = record
    Page, PageSize, Active: Integer; // Active -1: todos, 0: inativos, 1: ativos
    Query, ParentId: string;
    class function Default: TOrganizationFilter; static;
  end;

implementation

class function TOrganizationFilter.Default: TOrganizationFilter;
begin
  Result.Page := 1;
  Result.PageSize := 25;
  Result.Active := -1;
  Result.Query := '';
  Result.ParentId := '';
end;

end.
