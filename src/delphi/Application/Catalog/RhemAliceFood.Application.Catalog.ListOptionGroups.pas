unit RhemAliceFood.Application.Catalog.ListOptionGroups;

// Caso de uso: listagem de pergunta.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.OptionGroup,
  RhemAliceFood.Application.Catalog.OptionGroupPorts;

type
  TListOptionGroups = class(TOptionGroupUseCase)
  public
    function Execute(const AToken, ACompanyId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TOptionGroup>;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access;

function TListOptionGroups.Execute(const AToken, ACompanyId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TOptionGroup>;
var
  Query: TListQuery;
  Found: TListResult<TOptionGroup>;
begin
  Query := AQuery;
  CheckQuery(AQuery, ['question', 'min_answers', 'max_answers', 'min_quantity', 'max_quantity', 'pricing']);
  RunCompany(AToken, ACompanyId, 'catalog.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      Found := FRepository.List(AContext.Scope.CompanyId, '', Query);
    end);
  Result := Found;
end;

end.
