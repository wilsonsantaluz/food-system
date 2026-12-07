unit RhemAliceFood.Domain.Floor.DiningTable;

// Mesa. Texto vazio = não informado.

interface

type
  TDiningTable = record
    Id, CompanyId, EstablishmentId, RoomId, Identification: string;
    Capacity: Integer;
    Position: Integer;
    Active: Boolean;
    Version: Integer;
    CreatedAt, UpdatedAt: string;
  end;

// EDomainValidation com o código do campo quando inválido.
procedure ValidateDiningTable(const ADiningTable: TDiningTable);

implementation

uses
  RhemAliceFood.Domain.Core.Validation;

procedure ValidateDiningTable(const ADiningTable: TDiningTable);
begin
  CheckReference(ADiningTable.RoomId, 'room_id', True);
  CheckCode(ADiningTable.Identification, 'identification', True, 20);
  if ADiningTable.Capacity <> 0 then
    CheckRange(ADiningTable.Capacity, 'capacity', 1, 999);
  CheckRange(ADiningTable.Position, 'position', 0, 9999);
end;

end.
