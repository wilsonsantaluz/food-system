unit RhemAliceFood.Api.Floor.RoomContracts;

// Formato de transporte de ambiente.

interface

uses
  System.JSON, RhemAliceFood.Domain.Floor.Room;

// ARequireActive: alteração (PUT).
function ParseRoom(const ABody: TJSONObject; const ARequireActive: Boolean): TRoom;
function RoomResponse(const ARoom: TRoom): TJSONObject;

implementation

uses
  RhemAliceFood.Api.Core.Resources;

function ParseRoom(const ABody: TJSONObject; const ARequireActive: Boolean): TRoom;
var
  Reader: TBodyReader;
begin
  Result := Default(TRoom);
  Reader := TBodyReader.Create(ABody, ['name', 'position']);
  Result.Active := Reader.Active(ARequireActive);
  Result.Name := Reader.Text('name', True);
  Result.Position := Reader.Number('position', False, 0);
end;

function RoomResponse(const ARoom: TRoom): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', ARoom.Id);
  Result.AddPair('company_id', ARoom.CompanyId);
  Result.AddPair('establishment_id', ARoom.EstablishmentId);
  AddText(Result, 'name', ARoom.Name);
  AddNumber(Result, 'position', ARoom.Position);
  AddStamp(Result, ARoom.Active, ARoom.Version, ARoom.CreatedAt, ARoom.UpdatedAt);
end;

end.
