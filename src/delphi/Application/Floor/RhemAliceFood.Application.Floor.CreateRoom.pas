unit RhemAliceFood.Application.Floor.CreateRoom;

// Caso de uso: inclusão de ambiente.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Floor.Room,
  RhemAliceFood.Application.Floor.RoomPorts;

type
  TCreateRoom = class(TRoomUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const AInput: TRoom;
      const ARequestId, AOrigin: string): TRoom;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TCreateRoom.Execute(const AToken, AEstablishmentId: string; const AInput: TRoom;
      const ARequestId, AOrigin: string): TRoom;
var
  Input, Saved: TRoom;
begin
  Input := AInput;
  RunEstablishment(AToken, AEstablishmentId, 'floor.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      ValidateRoom(Input);
      Input.Id := NewId;
      Input.CompanyId := AContext.Scope.CompanyId;
      Input.EstablishmentId := AContext.Scope.EstablishmentId;
      Input.Version := 1;
      FRepository.Insert(Input);
      Audit('rooms.create', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, Input.EstablishmentId, Input.Id, Saved) then
        raise ERecordNotFound.Create('created_row_not_readable');
    end);
  Result := Saved;
end;

end.
