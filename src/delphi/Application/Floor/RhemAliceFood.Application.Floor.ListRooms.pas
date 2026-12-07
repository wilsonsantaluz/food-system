unit RhemAliceFood.Application.Floor.ListRooms;

// Caso de uso: listagem de ambiente.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Floor.Room,
  RhemAliceFood.Application.Floor.RoomPorts;

type
  TListRooms = class(TRoomUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TRoom>;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access;

function TListRooms.Execute(const AToken, AEstablishmentId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TRoom>;
var
  Query: TListQuery;
  Found: TListResult<TRoom>;
begin
  Query := AQuery;
  CheckQuery(AQuery, ['name', 'position']);
  RunEstablishment(AToken, AEstablishmentId, 'floor.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      Found := FRepository.List(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, Query);
    end);
  Result := Found;
end;

end.
