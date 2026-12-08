unit RhemAliceFood.Infrastructure.Production.SectorCategoryRepository;

// Persistência FireDAC de categoria do setor. Sem commit.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Production.SectorCategory,
  RhemAliceFood.Application.Production.SectorCategoryPorts, RhemAliceFood.Infrastructure.Core.ScopedTable;

type
  TSectorCategoryRepository = class(TScopedRepository, ISectorCategoryRepository)
  public
    function Find(const ACompanyId, AEstablishmentId, AId: string; out ASectorCategory: TSectorCategory): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TSectorCategory>;
    procedure Insert(const ASectorCategory: TSectorCategory);
    function Update(const ASectorCategory: TSectorCategory; const AExpectedVersion: Integer): Boolean;
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
    function ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
  end;

implementation

uses
  System.SysUtils, FireDAC.Comp.Client, FireDAC.Stan.Param;

const
  Fields = 'category_id,production_sector_id';

function Table: TScopedTable;
begin
  Result.Name := 'sector_categories';
  Result.Columns := Fields;
  Result.SearchColumns := '';
  Result.DefaultOrder := 'production_sector_id, category_id';
  Result.NumericColumns := '';
  Result.ByEstablishment := True;
end;

function ReadSectorCategory(const AQuery: TFDQuery): TSectorCategory;
begin
  Result.Id := AQuery.FieldByName('id').AsString;
  Result.CompanyId := AQuery.FieldByName('company_id').AsString;
  Result.EstablishmentId := AQuery.FieldByName('establishment_id').AsString;
  Result.CategoryId := AQuery.FieldByName('category_id').AsString;
  Result.ProductionSectorId := AQuery.FieldByName('production_sector_id').AsString;
  Result.Active := AQuery.FieldByName('active').AsInteger = 1;
  Result.Version := AQuery.FieldByName('version').AsInteger;
  Result.CreatedAt := AQuery.FieldByName('created_at').AsString;
  Result.UpdatedAt := AQuery.FieldByName('updated_at').AsString;
end;

procedure BindSectorCategory(const AQuery: TFDQuery; const ASectorCategory: TSectorCategory);
begin
  AQuery.ParamByName('id').AsString := ASectorCategory.Id;
  AQuery.ParamByName('active').AsInteger := Ord(ASectorCategory.Active);
  BindText(AQuery, 'category_id', ASectorCategory.CategoryId);
  BindText(AQuery, 'production_sector_id', ASectorCategory.ProductionSectorId);
end;

function TSectorCategoryRepository.Find(const ACompanyId, AEstablishmentId, AId: string; out ASectorCategory: TSectorCategory): Boolean;
var
  Q: TFDQuery;
begin
  Q := OpenRow(Table, ACompanyId, AEstablishmentId, AId);
  try
    Result := not Q.Eof;
    if Result then
      ASectorCategory := ReadSectorCategory(Q);
  finally
    Q.Free;
  end;
end;

function TSectorCategoryRepository.List(const ACompanyId, AEstablishmentId: string;
  const AQuery: TListQuery): TListResult<TSectorCategory>;
var
  Q: TFDQuery;
begin
  Result.Items := nil;
  Q := OpenPage(Table, ACompanyId, AEstablishmentId, AQuery, Result.Total);
  try
    while not Q.Eof do
    begin
      Result.Items := Result.Items + [ReadSectorCategory(Q)];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TSectorCategoryRepository.Insert(const ASectorCategory: TSectorCategory);
var
  Q: TFDQuery;
begin
  Q := NewInsert(Table, Fields);
  try
    BindScope(Q, Table, ASectorCategory.CompanyId, ASectorCategory.EstablishmentId);
    BindSectorCategory(Q, ASectorCategory);
    Execute(Q);
  finally
    Q.Free;
  end;
end;

function TSectorCategoryRepository.Update(const ASectorCategory: TSectorCategory; const AExpectedVersion: Integer): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewUpdate(Table, Fields);
  try
    BindScope(Q, Table, ASectorCategory.CompanyId, ASectorCategory.EstablishmentId);
    BindSectorCategory(Q, ASectorCategory);
    Q.ParamByName('expected').AsInteger := AExpectedVersion;
    Execute(Q);
    Result := Q.RowsAffected = 1;
  finally
    Q.Free;
  end;
end;

function TSectorCategoryRepository.Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
begin
  Result := DeleteRow(Table, ACompanyId, AEstablishmentId, AId);
end;

function TSectorCategoryRepository.ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
begin
  if AField = 'category_id' then
    Exit(StateOf('categories', False, ACompanyId, AEstablishmentId, AId));
  if AField = 'production_sector_id' then
    Exit(StateOf('production_sectors', True, ACompanyId, AEstablishmentId, AId));
  raise EArgumentException.Create('unknown_reference');
end;

end.
