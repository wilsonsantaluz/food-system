unit RhemAliceFood.Api.Floor.DiningTableContracts;

// Formato de transporte de mesa.

interface

uses
  System.JSON, RhemAliceFood.Domain.Floor.DiningTable;

// ARequireActive: alteração (PUT).
function ParseDiningTable(const ABody: TJSONObject; const ARequireActive: Boolean): TDiningTable;
function DiningTableResponse(const ADiningTable: TDiningTable): TJSONObject;

implementation

uses
  RhemAliceFood.Api.Core.Resources;

function ParseDiningTable(const ABody: TJSONObject; const ARequireActive: Boolean): TDiningTable;
var
  Reader: TBodyReader;
begin
  Result := Default(TDiningTable);
  Reader := TBodyReader.Create(ABody, ['room_id', 'identification', 'capacity', 'position']);
  Result.Active := Reader.Active(ARequireActive);
  Result.RoomId := Reader.Reference('room_id', True);
  Result.Identification := Reader.Text('identification', True);
  Result.Capacity := Reader.OptionalNumber('capacity', 1, 999);
  Result.Position := Reader.Number('position', False, 0);
end;

function DiningTableResponse(const ADiningTable: TDiningTable): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', ADiningTable.Id);
  Result.AddPair('company_id', ADiningTable.CompanyId);
  Result.AddPair('establishment_id', ADiningTable.EstablishmentId);
  AddText(Result, 'room_id', ADiningTable.RoomId);
  AddText(Result, 'identification', ADiningTable.Identification);
  AddOptionalNumber(Result, 'capacity', ADiningTable.Capacity);
  AddNumber(Result, 'position', ADiningTable.Position);
  AddStamp(Result, ADiningTable.Active, ADiningTable.Version, ADiningTable.CreatedAt, ADiningTable.UpdatedAt);
end;

end.
