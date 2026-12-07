unit RhemAliceFood.Application.Floor.UpdateRoom;

// Caso de uso: alteração de ambiente com concorrência otimista; substitui todos os campos.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Floor.Room,
  RhemAliceFood.Application.Floor.RoomPorts;

type
  TUpdateRoom = class(TRoomUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const AInput: TRoom;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TRoom;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TUpdateRoom.Execute(const AToken, AEstablishmentId, AId: string; const AInput: TRoom;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TRoom;
var
  Input, Previous, Saved: TRoom;
begin
  Input := AInput;
  RunEstablishment(AToken, AEstablishmentId, 'floor.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      if not FRepository.Find(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, RecordId(AId), Previous) then
        raise ERecordNotFound.Create('not_found');
      if AExpectedVersion <> Previous.Version then
        raise ERecordConflict.Create('version_conflict');
      ValidateRoom(Input);
      Input.Id := Previous.Id;
      Input.CompanyId := Previous.CompanyId;
      Input.EstablishmentId := Previous.EstablishmentId;
      if not FRepository.Update(Input, AExpectedVersion) then
        raise ERecordConflict.Create('version_conflict');
      Audit('rooms.update', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, Input.EstablishmentId, Input.Id, Saved) then
        raise ERecordNotFound.Create('updated_row_not_readable');
    end);
  Result := Saved;
end;

end.
