unit RhemAliceFood.Domain.Floor.Room;

// Ambiente. Texto vazio = não informado.

interface

type
  TRoom = record
    Id, CompanyId, EstablishmentId, Name: string;
    Position: Integer;
    Active: Boolean;
    Version: Integer;
    CreatedAt, UpdatedAt: string;
  end;

// EDomainValidation com o código do campo quando inválido.
procedure ValidateRoom(const ARoom: TRoom);

implementation

uses
  RhemAliceFood.Domain.Core.Validation;

procedure ValidateRoom(const ARoom: TRoom);
begin
  CheckText(ARoom.Name, 'name', True, 80);
  CheckRange(ARoom.Position, 'position', 0, 9999);
end;

end.
