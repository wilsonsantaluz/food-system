unit RhemAliceFood.Infrastructure.Catalog.ProductRepository;

// Persistência FireDAC de produto. Sem commit.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.Product,
  RhemAliceFood.Application.Catalog.ProductPorts, RhemAliceFood.Infrastructure.Core.ScopedTable;

type
  TProductRepository = class(TScopedRepository, IProductRepository)
  public
    function Find(const ACompanyId, AEstablishmentId, AId: string; out AProduct: TProduct): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TProduct>;
    procedure Insert(const AProduct: TProduct);
    function Update(const AProduct: TProduct; const AExpectedVersion: Integer): Boolean;
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
    function ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
  end;

implementation

uses
  System.SysUtils, FireDAC.Comp.Client, FireDAC.Stan.Param;

const
  Fields = 'code,description,category_id,unit_id,requires_preparation';

function Table: TScopedTable;
begin
  Result.Name := 'products';
  Result.Columns := Fields;
  Result.SearchColumns := 'description';
  Result.DefaultOrder := 'code';
  Result.NumericColumns := 'requires_preparation';
  Result.ByEstablishment := False;
end;

function ReadProduct(const AQuery: TFDQuery): TProduct;
begin
  Result.Id := AQuery.FieldByName('id').AsString;
  Result.CompanyId := AQuery.FieldByName('company_id').AsString;
  Result.Code := AQuery.FieldByName('code').AsString;
  Result.Description := AQuery.FieldByName('description').AsString;
  Result.CategoryId := AQuery.FieldByName('category_id').AsString;
  Result.UnitId := AQuery.FieldByName('unit_id').AsString;
  Result.RequiresPreparation := AQuery.FieldByName('requires_preparation').AsInteger = 1;
  Result.Active := AQuery.FieldByName('active').AsInteger = 1;
  Result.Version := AQuery.FieldByName('version').AsInteger;
  Result.CreatedAt := AQuery.FieldByName('created_at').AsString;
  Result.UpdatedAt := AQuery.FieldByName('updated_at').AsString;
end;

procedure BindProduct(const AQuery: TFDQuery; const AProduct: TProduct);
begin
  AQuery.ParamByName('id').AsString := AProduct.Id;
  AQuery.ParamByName('active').AsInteger := Ord(AProduct.Active);
  BindText(AQuery, 'code', AProduct.Code);
  BindText(AQuery, 'description', AProduct.Description);
  BindText(AQuery, 'category_id', AProduct.CategoryId);
  BindText(AQuery, 'unit_id', AProduct.UnitId);
  BindNumber(AQuery, 'requires_preparation', Ord(AProduct.RequiresPreparation));
end;

function TProductRepository.Find(const ACompanyId, AEstablishmentId, AId: string; out AProduct: TProduct): Boolean;
var
  Q: TFDQuery;
begin
  Q := OpenRow(Table, ACompanyId, AEstablishmentId, AId);
  try
    Result := not Q.Eof;
    if Result then
      AProduct := ReadProduct(Q);
  finally
    Q.Free;
  end;
end;

function TProductRepository.List(const ACompanyId, AEstablishmentId: string;
  const AQuery: TListQuery): TListResult<TProduct>;
var
  Q: TFDQuery;
begin
  Result.Items := nil;
  Q := OpenPage(Table, ACompanyId, AEstablishmentId, AQuery, Result.Total);
  try
    while not Q.Eof do
    begin
      Result.Items := Result.Items + [ReadProduct(Q)];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TProductRepository.Insert(const AProduct: TProduct);
var
  Q: TFDQuery;
begin
  Q := NewInsert(Table, Fields);
  try
    BindScope(Q, Table, AProduct.CompanyId, '');
    BindProduct(Q, AProduct);
    Execute(Q);
  finally
    Q.Free;
  end;
end;

function TProductRepository.Update(const AProduct: TProduct; const AExpectedVersion: Integer): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewUpdate(Table, Fields);
  try
    BindScope(Q, Table, AProduct.CompanyId, '');
    BindProduct(Q, AProduct);
    Q.ParamByName('expected').AsInteger := AExpectedVersion;
    Execute(Q);
    Result := Q.RowsAffected = 1;
  finally
    Q.Free;
  end;
end;

function TProductRepository.Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
begin
  Result := DeleteRow(Table, ACompanyId, AEstablishmentId, AId);
end;

function TProductRepository.ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
begin
  if AField = 'category_id' then
    Exit(StateOf('categories', False, ACompanyId, AEstablishmentId, AId));
  if AField = 'unit_id' then
    Exit(StateOf('units', False, ACompanyId, AEstablishmentId, AId));
  raise EArgumentException.Create('unknown_reference');
end;

end.
