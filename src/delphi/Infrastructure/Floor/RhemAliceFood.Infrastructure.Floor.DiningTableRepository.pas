unit RhemAliceFood.Infrastructure.Floor.DiningTableRepository;

// Persistência FireDAC de mesa. Sem commit.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Floor.DiningTable,
  RhemAliceFood.Application.Floor.DiningTablePorts, RhemAliceFood.Infrastructure.Core.ScopedTable;

type
  TDiningTableRepository = class(TScopedRepository, IDiningTableRepository)
  public
    function Find(const ACompanyId, AEstablishmentId, AId: string; out ADiningTable: TDiningTable): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TDiningTable>;
    procedure Insert(const ADiningTable: TDiningTable);
    function Update(const ADiningTable: TDiningTable; const AExpectedVersion: Integer): Boolean;
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
    function ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
  end;

implementation

uses
  System.SysUtils, FireDAC.Comp.Client, FireDAC.Stan.Param;

const
  Fields = 'room_id,identification,capacity,position';

function Table: TScopedTable;
begin
  Result.Name := 'dining_tables';
  Result.Columns := Fields;
  Result.SearchColumns := 'identification';
  Result.DefaultOrder := 'room_id, position, identification';
  Result.NumericColumns := 'capacity,position';
  Result.ByEstablishment := True;
end;

function ReadDiningTable(const AQuery: TFDQuery): TDiningTable;
begin
  Result.Id := AQuery.FieldByName('id').AsString;
  Result.CompanyId := AQuery.FieldByName('company_id').AsString;
  Result.EstablishmentId := AQuery.FieldByName('establishment_id').AsString;
  Result.RoomId := AQuery.FieldByName('room_id').AsString;
  Result.Identification := AQuery.FieldByName('identification').AsString;
  Result.Capacity := AQuery.FieldByName('capacity').AsInteger;
  Result.Position := AQuery.FieldByName('position').AsInteger;
  Result.Active := AQuery.FieldByName('active').AsInteger = 1;
  Result.Version := AQuery.FieldByName('version').AsInteger;
  Result.CreatedAt := AQuery.FieldByName('created_at').AsString;
  Result.UpdatedAt := AQuery.FieldByName('updated_at').AsString;
end;

procedure BindDiningTable(const AQuery: TFDQuery; const ADiningTable: TDiningTable);
begin
  AQuery.ParamByName('id').AsString := ADiningTable.Id;
  AQuery.ParamByName('active').AsInteger := Ord(ADiningTable.Active);
  BindText(AQuery, 'room_id', ADiningTable.RoomId);
  BindText(AQuery, 'identification', ADiningTable.Identification);
  BindOptionalNumber(AQuery, 'capacity', ADiningTable.Capacity);
  BindNumber(AQuery, 'position', ADiningTable.Position);
end;

function TDiningTableRepository.Find(const ACompanyId, AEstablishmentId, AId: string; out ADiningTable: TDiningTable): Boolean;
var
  Q: TFDQuery;
begin
  Q := OpenRow(Table, ACompanyId, AEstablishmentId, AId);
  try
    Result := not Q.Eof;
    if Result then
      ADiningTable := ReadDiningTable(Q);
  finally
    Q.Free;
  end;
end;

function TDiningTableRepository.List(const ACompanyId, AEstablishmentId: string;
  const AQuery: TListQuery): TListResult<TDiningTable>;
var
  Q: TFDQuery;
begin
  Result.Items := nil;
  Q := OpenPage(Table, ACompanyId, AEstablishmentId, AQuery, Result.Total);
  try
    while not Q.Eof do
    begin
      Result.Items := Result.Items + [ReadDiningTable(Q)];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TDiningTableRepository.Insert(const ADiningTable: TDiningTable);
var
  Q: TFDQuery;
begin
  Q := NewInsert(Table, Fields);
  try
    BindScope(Q, Table, ADiningTable.CompanyId, ADiningTable.EstablishmentId);
    BindDiningTable(Q, ADiningTable);
    Execute(Q);
  finally
    Q.Free;
  end;
end;

function TDiningTableRepository.Update(const ADiningTable: TDiningTable; const AExpectedVersion: Integer): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewUpdate(Table, Fields);
  try
    BindScope(Q, Table, ADiningTable.CompanyId, ADiningTable.EstablishmentId);
    BindDiningTable(Q, ADiningTable);
    Q.ParamByName('expected').AsInteger := AExpectedVersion;
    Execute(Q);
    Result := Q.RowsAffected = 1;
  finally
    Q.Free;
  end;
end;

function TDiningTableRepository.Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
begin
  Result := DeleteRow(Table, ACompanyId, AEstablishmentId, AId);
end;

function TDiningTableRepository.ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
begin
  if AField = 'room_id' then
    Exit(StateOf('rooms', True, ACompanyId, AEstablishmentId, AId));
  raise EArgumentException.Create('unknown_reference');
end;

end.
