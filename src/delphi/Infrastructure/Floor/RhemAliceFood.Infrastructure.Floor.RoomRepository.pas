unit RhemAliceFood.Infrastructure.Floor.RoomRepository;

// Persistência FireDAC de ambiente. Sem commit.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Floor.Room,
  RhemAliceFood.Application.Floor.RoomPorts, RhemAliceFood.Infrastructure.Core.ScopedTable;

type
  TRoomRepository = class(TScopedRepository, IRoomRepository)
  public
    function Find(const ACompanyId, AEstablishmentId, AId: string; out ARoom: TRoom): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TRoom>;
    procedure Insert(const ARoom: TRoom);
    function Update(const ARoom: TRoom; const AExpectedVersion: Integer): Boolean;
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
  end;

implementation

uses
  System.SysUtils, FireDAC.Comp.Client, FireDAC.Stan.Param;

const
  Fields = 'name,position';

function Table: TScopedTable;
begin
  Result.Name := 'rooms';
  Result.Columns := Fields;
  Result.SearchColumns := 'name';
  Result.DefaultOrder := 'position, name';
  Result.NumericColumns := 'position';
  Result.ByEstablishment := True;
end;

function ReadRoom(const AQuery: TFDQuery): TRoom;
begin
  Result.Id := AQuery.FieldByName('id').AsString;
  Result.CompanyId := AQuery.FieldByName('company_id').AsString;
  Result.EstablishmentId := AQuery.FieldByName('establishment_id').AsString;
  Result.Name := AQuery.FieldByName('name').AsString;
  Result.Position := AQuery.FieldByName('position').AsInteger;
  Result.Active := AQuery.FieldByName('active').AsInteger = 1;
  Result.Version := AQuery.FieldByName('version').AsInteger;
  Result.CreatedAt := AQuery.FieldByName('created_at').AsString;
  Result.UpdatedAt := AQuery.FieldByName('updated_at').AsString;
end;

procedure BindRoom(const AQuery: TFDQuery; const ARoom: TRoom);
begin
  AQuery.ParamByName('id').AsString := ARoom.Id;
  AQuery.ParamByName('active').AsInteger := Ord(ARoom.Active);
  BindText(AQuery, 'name', ARoom.Name);
  BindNumber(AQuery, 'position', ARoom.Position);
end;

function TRoomRepository.Find(const ACompanyId, AEstablishmentId, AId: string; out ARoom: TRoom): Boolean;
var
  Q: TFDQuery;
begin
  Q := OpenRow(Table, ACompanyId, AEstablishmentId, AId);
  try
    Result := not Q.Eof;
    if Result then
      ARoom := ReadRoom(Q);
  finally
    Q.Free;
  end;
end;

function TRoomRepository.List(const ACompanyId, AEstablishmentId: string;
  const AQuery: TListQuery): TListResult<TRoom>;
var
  Q: TFDQuery;
begin
  Result.Items := nil;
  Q := OpenPage(Table, ACompanyId, AEstablishmentId, AQuery, Result.Total);
  try
    while not Q.Eof do
    begin
      Result.Items := Result.Items + [ReadRoom(Q)];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TRoomRepository.Insert(const ARoom: TRoom);
var
  Q: TFDQuery;
begin
  Q := NewInsert(Table, Fields);
  try
    BindScope(Q, Table, ARoom.CompanyId, ARoom.EstablishmentId);
    BindRoom(Q, ARoom);
    Execute(Q);
  finally
    Q.Free;
  end;
end;

function TRoomRepository.Update(const ARoom: TRoom; const AExpectedVersion: Integer): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewUpdate(Table, Fields);
  try
    BindScope(Q, Table, ARoom.CompanyId, ARoom.EstablishmentId);
    BindRoom(Q, ARoom);
    Q.ParamByName('expected').AsInteger := AExpectedVersion;
    Execute(Q);
    Result := Q.RowsAffected = 1;
  finally
    Q.Free;
  end;
end;

function TRoomRepository.Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
begin
  Result := DeleteRow(Table, ACompanyId, AEstablishmentId, AId);
end;

end.
