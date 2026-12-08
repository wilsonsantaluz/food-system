unit RhemAliceFood.Application.Production.ListProductionSectors;

// Caso de uso: listagem de setor de produção.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Production.ProductionSector,
  RhemAliceFood.Application.Production.ProductionSectorPorts;

type
  TListProductionSectors = class(TProductionSectorUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TProductionSector>;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access;

function TListProductionSectors.Execute(const AToken, AEstablishmentId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TProductionSector>;
var
  Query: TListQuery;
  Found: TListResult<TProductionSector>;
begin
  Query := AQuery;
  CheckQuery(AQuery, ['name', 'printer_name', 'printer_host', 'printer_port', 'paper_columns',
    'attention_minutes', 'critical_minutes']);
  RunEstablishment(AToken, AEstablishmentId, 'production_sectors.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      Found := FRepository.List(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, Query);
    end);
  Result := Found;
end;

end.
