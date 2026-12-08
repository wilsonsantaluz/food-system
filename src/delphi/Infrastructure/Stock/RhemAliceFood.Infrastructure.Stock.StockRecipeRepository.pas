unit RhemAliceFood.Infrastructure.Stock.StockRecipeRepository;

// Persistência FireDAC de ficha técnica. Sem commit.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.StockRecipe,
  RhemAliceFood.Application.Stock.StockRecipePorts, RhemAliceFood.Infrastructure.Core.ScopedTable;

type
  TStockRecipeRepository = class(TScopedRepository, IStockRecipeRepository)
  public
    function Find(const ACompanyId, AEstablishmentId, AId: string; out AStockRecipe: TStockRecipe): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TStockRecipe>;
    procedure Insert(const AStockRecipe: TStockRecipe);
    function Update(const AStockRecipe: TStockRecipe; const AExpectedVersion: Integer): Boolean;
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
    function ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
  end;

implementation

uses
  System.SysUtils, FireDAC.Comp.Client, FireDAC.Stan.Param;

const
  Fields = 'product_id,name,yield_milli,notes';

function Table: TScopedTable;
begin
  Result.Name := 'stock_recipes';
  Result.Columns := Fields;
  Result.SearchColumns := 'name';
  Result.DefaultOrder := 'name';
  Result.NumericColumns := 'yield_milli';
  Result.ByEstablishment := True;
end;

function ReadStockRecipe(const AQuery: TFDQuery): TStockRecipe;
begin
  Result.Id := AQuery.FieldByName('id').AsString;
  Result.CompanyId := AQuery.FieldByName('company_id').AsString;
  Result.EstablishmentId := AQuery.FieldByName('establishment_id').AsString;
  Result.ProductId := AQuery.FieldByName('product_id').AsString;
  Result.Name := AQuery.FieldByName('name').AsString;
  Result.YieldMilli := AQuery.FieldByName('yield_milli').AsInteger;
  Result.Notes := AQuery.FieldByName('notes').AsString;
  Result.Active := AQuery.FieldByName('active').AsInteger = 1;
  Result.Version := AQuery.FieldByName('version').AsInteger;
  Result.CreatedAt := AQuery.FieldByName('created_at').AsString;
  Result.UpdatedAt := AQuery.FieldByName('updated_at').AsString;
end;

procedure BindStockRecipe(const AQuery: TFDQuery; const AStockRecipe: TStockRecipe);
begin
  AQuery.ParamByName('id').AsString := AStockRecipe.Id;
  AQuery.ParamByName('active').AsInteger := Ord(AStockRecipe.Active);
  BindText(AQuery, 'product_id', AStockRecipe.ProductId);
  BindText(AQuery, 'name', AStockRecipe.Name);
  BindNumber(AQuery, 'yield_milli', AStockRecipe.YieldMilli);
  BindText(AQuery, 'notes', AStockRecipe.Notes);
end;

function TStockRecipeRepository.Find(const ACompanyId, AEstablishmentId, AId: string; out AStockRecipe: TStockRecipe): Boolean;
var
  Q: TFDQuery;
begin
  Q := OpenRow(Table, ACompanyId, AEstablishmentId, AId);
  try
    Result := not Q.Eof;
    if Result then
      AStockRecipe := ReadStockRecipe(Q);
  finally
    Q.Free;
  end;
end;

function TStockRecipeRepository.List(const ACompanyId, AEstablishmentId: string;
  const AQuery: TListQuery): TListResult<TStockRecipe>;
var
  Q: TFDQuery;
begin
  Result.Items := nil;
  Q := OpenPage(Table, ACompanyId, AEstablishmentId, AQuery, Result.Total);
  try
    while not Q.Eof do
    begin
      Result.Items := Result.Items + [ReadStockRecipe(Q)];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TStockRecipeRepository.Insert(const AStockRecipe: TStockRecipe);
var
  Q: TFDQuery;
begin
  Q := NewInsert(Table, Fields);
  try
    BindScope(Q, Table, AStockRecipe.CompanyId, AStockRecipe.EstablishmentId);
    BindStockRecipe(Q, AStockRecipe);
    Execute(Q);
  finally
    Q.Free;
  end;
end;

function TStockRecipeRepository.Update(const AStockRecipe: TStockRecipe; const AExpectedVersion: Integer): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewUpdate(Table, Fields);
  try
    BindScope(Q, Table, AStockRecipe.CompanyId, AStockRecipe.EstablishmentId);
    BindStockRecipe(Q, AStockRecipe);
    Q.ParamByName('expected').AsInteger := AExpectedVersion;
    Execute(Q);
    Result := Q.RowsAffected = 1;
  finally
    Q.Free;
  end;
end;

function TStockRecipeRepository.Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
begin
  Result := DeleteRow(Table, ACompanyId, AEstablishmentId, AId);
end;

function TStockRecipeRepository.ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
begin
  if AField = 'product_id' then
    Exit(StateOf('products', False, ACompanyId, AEstablishmentId, AId));
  raise EArgumentException.Create('unknown_reference');
end;

end.
