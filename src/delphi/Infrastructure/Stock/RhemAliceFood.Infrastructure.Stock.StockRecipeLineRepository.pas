unit RhemAliceFood.Infrastructure.Stock.StockRecipeLineRepository;

// Persistência FireDAC de insumo da ficha. Sem commit.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.StockRecipeLine,
  RhemAliceFood.Application.Stock.StockRecipeLinePorts, RhemAliceFood.Infrastructure.Core.ScopedTable;

type
  TStockRecipeLineRepository = class(TScopedRepository, IStockRecipeLineRepository)
  public
    function Find(const ACompanyId, AEstablishmentId, AId: string; out AStockRecipeLine: TStockRecipeLine): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TStockRecipeLine>;
    procedure Insert(const AStockRecipeLine: TStockRecipeLine);
    function Update(const AStockRecipeLine: TStockRecipeLine; const AExpectedVersion: Integer): Boolean;
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
    function ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
  end;

implementation

uses
  System.SysUtils, FireDAC.Comp.Client, FireDAC.Stan.Param;

const
  Fields = 'recipe_id,component_product_id,quantity_milli,loss_milli';

function Table: TScopedTable;
begin
  Result.Name := 'stock_recipe_lines';
  Result.Columns := Fields;
  Result.SearchColumns := '';
  Result.DefaultOrder := 'recipe_id';
  Result.NumericColumns := 'quantity_milli,loss_milli';
  Result.ByEstablishment := True;
end;

function ReadStockRecipeLine(const AQuery: TFDQuery): TStockRecipeLine;
begin
  Result.Id := AQuery.FieldByName('id').AsString;
  Result.CompanyId := AQuery.FieldByName('company_id').AsString;
  Result.EstablishmentId := AQuery.FieldByName('establishment_id').AsString;
  Result.RecipeId := AQuery.FieldByName('recipe_id').AsString;
  Result.ComponentProductId := AQuery.FieldByName('component_product_id').AsString;
  Result.QuantityMilli := AQuery.FieldByName('quantity_milli').AsInteger;
  Result.LossMilli := AQuery.FieldByName('loss_milli').AsInteger;
  Result.Active := AQuery.FieldByName('active').AsInteger = 1;
  Result.Version := AQuery.FieldByName('version').AsInteger;
  Result.CreatedAt := AQuery.FieldByName('created_at').AsString;
  Result.UpdatedAt := AQuery.FieldByName('updated_at').AsString;
end;

procedure BindStockRecipeLine(const AQuery: TFDQuery; const AStockRecipeLine: TStockRecipeLine);
begin
  AQuery.ParamByName('id').AsString := AStockRecipeLine.Id;
  AQuery.ParamByName('active').AsInteger := Ord(AStockRecipeLine.Active);
  BindText(AQuery, 'recipe_id', AStockRecipeLine.RecipeId);
  BindText(AQuery, 'component_product_id', AStockRecipeLine.ComponentProductId);
  BindNumber(AQuery, 'quantity_milli', AStockRecipeLine.QuantityMilli);
  BindNumber(AQuery, 'loss_milli', AStockRecipeLine.LossMilli);
end;

function TStockRecipeLineRepository.Find(const ACompanyId, AEstablishmentId, AId: string; out AStockRecipeLine: TStockRecipeLine): Boolean;
var
  Q: TFDQuery;
begin
  Q := OpenRow(Table, ACompanyId, AEstablishmentId, AId);
  try
    Result := not Q.Eof;
    if Result then
      AStockRecipeLine := ReadStockRecipeLine(Q);
  finally
    Q.Free;
  end;
end;

function TStockRecipeLineRepository.List(const ACompanyId, AEstablishmentId: string;
  const AQuery: TListQuery): TListResult<TStockRecipeLine>;
var
  Q: TFDQuery;
begin
  Result.Items := nil;
  Q := OpenPage(Table, ACompanyId, AEstablishmentId, AQuery, Result.Total);
  try
    while not Q.Eof do
    begin
      Result.Items := Result.Items + [ReadStockRecipeLine(Q)];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TStockRecipeLineRepository.Insert(const AStockRecipeLine: TStockRecipeLine);
var
  Q: TFDQuery;
begin
  Q := NewInsert(Table, Fields);
  try
    BindScope(Q, Table, AStockRecipeLine.CompanyId, AStockRecipeLine.EstablishmentId);
    BindStockRecipeLine(Q, AStockRecipeLine);
    Execute(Q);
  finally
    Q.Free;
  end;
end;

function TStockRecipeLineRepository.Update(const AStockRecipeLine: TStockRecipeLine; const AExpectedVersion: Integer): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewUpdate(Table, Fields);
  try
    BindScope(Q, Table, AStockRecipeLine.CompanyId, AStockRecipeLine.EstablishmentId);
    BindStockRecipeLine(Q, AStockRecipeLine);
    Q.ParamByName('expected').AsInteger := AExpectedVersion;
    Execute(Q);
    Result := Q.RowsAffected = 1;
  finally
    Q.Free;
  end;
end;

function TStockRecipeLineRepository.Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
begin
  Result := DeleteRow(Table, ACompanyId, AEstablishmentId, AId);
end;

function TStockRecipeLineRepository.ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
begin
  if AField = 'recipe_id' then
    Exit(StateOf('stock_recipes', True, ACompanyId, AEstablishmentId, AId));
  if AField = 'component_product_id' then
    Exit(StateOf('products', False, ACompanyId, AEstablishmentId, AId));
  raise EArgumentException.Create('unknown_reference');
end;

end.
