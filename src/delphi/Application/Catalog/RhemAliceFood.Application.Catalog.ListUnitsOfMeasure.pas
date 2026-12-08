unit RhemAliceFood.Application.Catalog.ListUnitsOfMeasure;

// Caso de uso: listagem de unidade de medida.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.UnitOfMeasure,
  RhemAliceFood.Application.Catalog.UnitOfMeasurePorts;

type
  TListUnitsOfMeasure = class(TUnitOfMeasureUseCase)
  public
    function Execute(const AToken, ACompanyId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TUnitOfMeasure>;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access;

function TListUnitsOfMeasure.Execute(const AToken, ACompanyId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TUnitOfMeasure>;
var
  Query: TListQuery;
  Found: TListResult<TUnitOfMeasure>;
begin
  Query := AQuery;
  CheckQuery(AQuery, ['code', 'description']);
  RunCompany(AToken, ACompanyId, 'catalog.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      Found := FRepository.List(AContext.Scope.CompanyId, '', Query);
    end);
  Result := Found;
end;

end.
