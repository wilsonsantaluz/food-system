unit RhemAliceFood.Application.Floor.GetRoom;

// Caso de uso: leitura de ambiente.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Floor.Room,
  RhemAliceFood.Application.Floor.RoomPorts;

type
  TGetRoom = class(TRoomUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const ARequestId, AOrigin: string): TRoom;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TGetRoom.Execute(const AToken, AEstablishmentId, AId: string; const ARequestId, AOrigin: string): TRoom;
var
  Found: TRoom;
begin
  RunEstablishment(AToken, AEstablishmentId, 'floor.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      // ID de outra empresa/filial responde como inexistente.
      if not FRepository.Find(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, RecordId(AId), Found) then
        raise ERecordNotFound.Create('not_found');
    end);
  Result := Found;
end;

end.
