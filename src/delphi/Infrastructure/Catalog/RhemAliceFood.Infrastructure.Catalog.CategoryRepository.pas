unit RhemAliceFood.Infrastructure.Catalog.CategoryRepository;

// Persistência FireDAC de categoria. Sem commit.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.Category,
  RhemAliceFood.Application.Catalog.CategoryPorts, RhemAliceFood.Infrastructure.Core.ScopedTable;

type
  TCategoryRepository = class(TScopedRepository, ICategoryRepository)
  public
    function Find(const ACompanyId, AEstablishmentId, AId: string; out ACategory: TCategory): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TCategory>;
    procedure Insert(const ACategory: TCategory);
    function Update(const ACategory: TCategory; const AExpectedVersion: Integer): Boolean;
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
  end;

implementation

uses
  System.SysUtils, FireDAC.Comp.Client, FireDAC.Stan.Param;

const
  Fields = 'name,position';

function Table: TScopedTable;
begin
  Result.Name := 'categories';
  Result.Columns := Fields;
  Result.SearchColumns := 'name';
  Result.DefaultOrder := 'position, name';
  Result.NumericColumns := 'position';
  Result.ByEstablishment := False;
end;

function ReadCategory(const AQuery: TFDQuery): TCategory;
begin
  Result.Id := AQuery.FieldByName('id').AsString;
  Result.CompanyId := AQuery.FieldByName('company_id').AsString;
  Result.Name := AQuery.FieldByName('name').AsString;
  Result.Position := AQuery.FieldByName('position').AsInteger;
  Result.Active := AQuery.FieldByName('active').AsInteger = 1;
  Result.Version := AQuery.FieldByName('version').AsInteger;
  Result.CreatedAt := AQuery.FieldByName('created_at').AsString;
  Result.UpdatedAt := AQuery.FieldByName('updated_at').AsString;
end;

procedure BindCategory(const AQuery: TFDQuery; const ACategory: TCategory);
begin
  AQuery.ParamByName('id').AsString := ACategory.Id;
  AQuery.ParamByName('active').AsInteger := Ord(ACategory.Active);
  BindText(AQuery, 'name', ACategory.Name);
  BindNumber(AQuery, 'position', ACategory.Position);
end;

function TCategoryRepository.Find(const ACompanyId, AEstablishmentId, AId: string; out ACategory: TCategory): Boolean;
var
  Q: TFDQuery;
begin
  Q := OpenRow(Table, ACompanyId, AEstablishmentId, AId);
  try
    Result := not Q.Eof;
    if Result then
      ACategory := ReadCategory(Q);
  finally
    Q.Free;
  end;
end;

function TCategoryRepository.List(const ACompanyId, AEstablishmentId: string;
  const AQuery: TListQuery): TListResult<TCategory>;
var
  Q: TFDQuery;
begin
  Result.Items := nil;
  Q := OpenPage(Table, ACompanyId, AEstablishmentId, AQuery, Result.Total);
  try
    while not Q.Eof do
    begin
      Result.Items := Result.Items + [ReadCategory(Q)];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TCategoryRepository.Insert(const ACategory: TCategory);
var
  Q: TFDQuery;
begin
  Q := NewInsert(Table, Fields);
  try
    BindScope(Q, Table, ACategory.CompanyId, '');
    BindCategory(Q, ACategory);
    Execute(Q);
  finally
    Q.Free;
  end;
end;

function TCategoryRepository.Update(const ACategory: TCategory; const AExpectedVersion: Integer): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewUpdate(Table, Fields);
  try
    BindScope(Q, Table, ACategory.CompanyId, '');
    BindCategory(Q, ACategory);
    Q.ParamByName('expected').AsInteger := AExpectedVersion;
    Execute(Q);
    Result := Q.RowsAffected = 1;
  finally
    Q.Free;
  end;
end;

function TCategoryRepository.Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
begin
  Result := DeleteRow(Table, ACompanyId, AEstablishmentId, AId);
end;

end.
