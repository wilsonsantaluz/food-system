unit RhemAliceFood.Domain.Floor.Entities;

// Salão da filial: ambientes e mesas. Texto vazio = não informado.

interface

uses
  RhemAliceFood.Domain.Core.Entity;

type
  TRoomData = record
    Name: string;
    Position: Integer;
  end;

  TRoom = class(TRecordEntity<TRoomData>)
  strict protected
    procedure Validate(const AData: TRoomData); override;
  end;

  TDiningTableData = record
    RoomId, Identification: string;
    Capacity: TOptionalInt;
    Position: Integer;
  end;

  TDiningTable = class(TRecordEntity<TDiningTableData>)
  strict protected
    procedure Validate(const AData: TDiningTableData); override;
  end;

implementation

uses
  RhemAliceFood.Domain.Core.Validation;

procedure TRoom.Validate(const AData: TRoomData);
begin
  CheckText(AData.Name, 'name', True, 80);
  CheckRange(AData.Position, 'position', 0, 9999);
end;

procedure TDiningTable.Validate(const AData: TDiningTableData);
begin
  CheckReference(AData.RoomId, 'room_id', True);
  CheckCode(AData.Identification, 'identification', True, 20);
  if AData.Capacity <> 0 then
    CheckRange(AData.Capacity, 'capacity', 1, 999);
  CheckRange(AData.Position, 'position', 0, 9999);
end;

end.
