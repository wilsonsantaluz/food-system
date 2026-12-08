unit RhemAliceFood.Infrastructure.Catalog.UnitOfMeasureRepository;

// Persistência FireDAC de unidade de medida. Sem commit.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.UnitOfMeasure,
  RhemAliceFood.Application.Catalog.UnitOfMeasurePorts, RhemAliceFood.Infrastructure.Core.ScopedTable;

type
  TUnitOfMeasureRepository = class(TScopedRepository, IUnitOfMeasureRepository)
  public
    function Find(const ACompanyId, AEstablishmentId, AId: string; out AUnitOfMeasure: TUnitOfMeasure): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TUnitOfMeasure>;
    procedure Insert(const AUnitOfMeasure: TUnitOfMeasure);
    function Update(const AUnitOfMeasure: TUnitOfMeasure; const AExpectedVersion: Integer): Boolean;
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
  end;

implementation

uses
  System.SysUtils, FireDAC.Comp.Client, FireDAC.Stan.Param;

const
  Fields = 'code,description';

function Table: TScopedTable;
begin
  Result.Name := 'units';
  Result.Columns := Fields;
  Result.SearchColumns := 'description';
  Result.DefaultOrder := 'code';
  Result.NumericColumns := '';
  Result.ByEstablishment := False;
end;

function ReadUnitOfMeasure(const AQuery: TFDQuery): TUnitOfMeasure;
begin
  Result.Id := AQuery.FieldByName('id').AsString;
  Result.CompanyId := AQuery.FieldByName('company_id').AsString;
  Result.Code := AQuery.FieldByName('code').AsString;
  Result.Description := AQuery.FieldByName('description').AsString;
  Result.Active := AQuery.FieldByName('active').AsInteger = 1;
  Result.Version := AQuery.FieldByName('version').AsInteger;
  Result.CreatedAt := AQuery.FieldByName('created_at').AsString;
  Result.UpdatedAt := AQuery.FieldByName('updated_at').AsString;
end;

procedure BindUnitOfMeasure(const AQuery: TFDQuery; const AUnitOfMeasure: TUnitOfMeasure);
begin
  AQuery.ParamByName('id').AsString := AUnitOfMeasure.Id;
  AQuery.ParamByName('active').AsInteger := Ord(AUnitOfMeasure.Active);
  BindText(AQuery, 'code', AUnitOfMeasure.Code);
  BindText(AQuery, 'description', AUnitOfMeasure.Description);
end;

function TUnitOfMeasureRepository.Find(const ACompanyId, AEstablishmentId, AId: string; out AUnitOfMeasure: TUnitOfMeasure): Boolean;
var
  Q: TFDQuery;
begin
  Q := OpenRow(Table, ACompanyId, AEstablishmentId, AId);
  try
    Result := not Q.Eof;
    if Result then
      AUnitOfMeasure := ReadUnitOfMeasure(Q);
  finally
    Q.Free;
  end;
end;

function TUnitOfMeasureRepository.List(const ACompanyId, AEstablishmentId: string;
  const AQuery: TListQuery): TListResult<TUnitOfMeasure>;
var
  Q: TFDQuery;
begin
  Result.Items := nil;
  Q := OpenPage(Table, ACompanyId, AEstablishmentId, AQuery, Result.Total);
  try
    while not Q.Eof do
    begin
      Result.Items := Result.Items + [ReadUnitOfMeasure(Q)];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TUnitOfMeasureRepository.Insert(const AUnitOfMeasure: TUnitOfMeasure);
var
  Q: TFDQuery;
begin
  Q := NewInsert(Table, Fields);
  try
    BindScope(Q, Table, AUnitOfMeasure.CompanyId, '');
    BindUnitOfMeasure(Q, AUnitOfMeasure);
    Execute(Q);
  finally
    Q.Free;
  end;
end;

function TUnitOfMeasureRepository.Update(const AUnitOfMeasure: TUnitOfMeasure; const AExpectedVersion: Integer): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewUpdate(Table, Fields);
  try
    BindScope(Q, Table, AUnitOfMeasure.CompanyId, '');
    BindUnitOfMeasure(Q, AUnitOfMeasure);
    Q.ParamByName('expected').AsInteger := AExpectedVersion;
    Execute(Q);
    Result := Q.RowsAffected = 1;
  finally
    Q.Free;
  end;
end;

function TUnitOfMeasureRepository.Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
begin
  Result := DeleteRow(Table, ACompanyId, AEstablishmentId, AId);
end;

end.
