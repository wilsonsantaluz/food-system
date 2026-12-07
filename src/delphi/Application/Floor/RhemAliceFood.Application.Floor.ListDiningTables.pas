unit RhemAliceFood.Application.Floor.ListDiningTables;

// Caso de uso: listagem de mesa.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Floor.DiningTable,
  RhemAliceFood.Application.Floor.DiningTablePorts;

type
  TListDiningTables = class(TDiningTableUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TDiningTable>;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access;

function TListDiningTables.Execute(const AToken, AEstablishmentId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TDiningTable>;
var
  Query: TListQuery;
  Found: TListResult<TDiningTable>;
begin
  Query := AQuery;
  CheckQuery(AQuery, ['room_id', 'identification', 'capacity', 'position']);
  RunEstablishment(AToken, AEstablishmentId, 'floor.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      Found := FRepository.List(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, Query);
    end);
  Result := Found;
end;

end.
