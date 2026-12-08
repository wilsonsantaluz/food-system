unit RhemAliceFood.Infrastructure.Floor.Repositories;

// Cadastros do salão no Trysil, pelo repositório genérico (migração 035).

interface

uses
  Trysil.Types, Trysil.Attributes, RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Floor.Entities,
  RhemAliceFood.Infrastructure.Core.TrysilRepository;

type
  [TTable('rooms')]
  [TSequence('seq_rooms')]
  TRoomRow = class(TEstablishmentRow)
  public
    [TColumn('name')]
    Name: String;
    [TColumn('position')]
    Position: Integer;
  end;

  [TTable('dining_tables')]
  [TSequence('seq_dining_tables')]
  TDiningTableRow = class(TEstablishmentRow)
  public
    [TColumn('room_id')]
    RoomId: String;
    [TColumn('identification')]
    Identification: String;
    [TColumn('capacity')]
    Capacity: TTNullable<Integer>;
    [TColumn('position')]
    Position: Integer;
  end;

  TRoomRepository = class(TRecordRepository<TRoomRow, TRoomData, TRoom>, IScopedRepository<TRoom>)
  strict protected
    function ListSpec: TListSpec; override;
  end;

  TDiningTableRepository = class(TRecordRepository<TDiningTableRow, TDiningTableData, TDiningTable>,
    IScopedRepository<TDiningTable>)
  strict protected
    function ListSpec: TListSpec; override;
    function ReferenceSpec: TArray<TTableReference>; override;
  end;

implementation

function TRoomRepository.ListSpec: TListSpec;
begin
  Result := Default(TListSpec);
  Result.ScopeColumn := 'establishment_id';
  Result.SearchColumns := ['name'];
  Result.SortColumns := ['name', 'position'];
  Result.NumericColumns := ['position'];
  Result.DefaultOrder := '"POSITION", name';
end;

function TDiningTableRepository.ListSpec: TListSpec;
begin
  Result := Default(TListSpec);
  Result.ScopeColumn := 'establishment_id';
  Result.SearchColumns := ['identification'];
  Result.SortColumns := ['room_id', 'identification', 'capacity', 'position'];
  Result.NumericColumns := ['capacity', 'position'];
  Result.FilterColumns := ['room_id'];
  Result.DefaultOrder := 'room_id, "POSITION", identification';
end;

function TDiningTableRepository.ReferenceSpec: TArray<TTableReference>;
begin
  Result := [TTableReference.Create('room_id', 'rooms', True)];
end;

end.
