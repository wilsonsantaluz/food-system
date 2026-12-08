unit RhemAliceFood.Application.Production.ListSectorCategories;

// Caso de uso: listagem de categoria do setor.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Production.SectorCategory,
  RhemAliceFood.Application.Production.SectorCategoryPorts;

type
  TListSectorCategories = class(TSectorCategoryUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TSectorCategory>;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access;

function TListSectorCategories.Execute(const AToken, AEstablishmentId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TSectorCategory>;
var
  Query: TListQuery;
  Found: TListResult<TSectorCategory>;
begin
  Query := AQuery;
  CheckQuery(AQuery, ['category_id', 'production_sector_id']);
  RunEstablishment(AToken, AEstablishmentId, 'production_sectors.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      Found := FRepository.List(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, Query);
    end);
  Result := Found;
end;

end.
