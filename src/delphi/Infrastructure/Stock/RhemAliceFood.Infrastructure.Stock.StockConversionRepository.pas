unit RhemAliceFood.Infrastructure.Stock.StockConversionRepository;

// Persistência FireDAC de conversão de unidade. Sem commit.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.StockConversion,
  RhemAliceFood.Application.Stock.StockConversionPorts, RhemAliceFood.Infrastructure.Core.ScopedTable;

type
  TStockConversionRepository = class(TScopedRepository, IStockConversionRepository)
  public
    function Find(const ACompanyId, AEstablishmentId, AId: string; out AStockConversion: TStockConversion): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TStockConversion>;
    procedure Insert(const AStockConversion: TStockConversion);
    function Update(const AStockConversion: TStockConversion; const AExpectedVersion: Integer): Boolean;
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
    function ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
  end;

implementation

uses
  System.SysUtils, FireDAC.Comp.Client, FireDAC.Stan.Param;

const
  Fields = 'product_id,unit_id,factor_milli';

function Table: TScopedTable;
begin
  Result.Name := 'stock_conversions';
  Result.Columns := Fields;
  Result.SearchColumns := '';
  Result.DefaultOrder := 'product_id, unit_id';
  Result.NumericColumns := 'factor_milli';
  Result.ByEstablishment := True;
end;

function ReadStockConversion(const AQuery: TFDQuery): TStockConversion;
begin
  Result.Id := AQuery.FieldByName('id').AsString;
  Result.CompanyId := AQuery.FieldByName('company_id').AsString;
  Result.EstablishmentId := AQuery.FieldByName('establishment_id').AsString;
  Result.ProductId := AQuery.FieldByName('product_id').AsString;
  Result.UnitId := AQuery.FieldByName('unit_id').AsString;
  Result.FactorMilli := AQuery.FieldByName('factor_milli').AsInteger;
  Result.Active := AQuery.FieldByName('active').AsInteger = 1;
  Result.Version := AQuery.FieldByName('version').AsInteger;
  Result.CreatedAt := AQuery.FieldByName('created_at').AsString;
  Result.UpdatedAt := AQuery.FieldByName('updated_at').AsString;
end;

procedure BindStockConversion(const AQuery: TFDQuery; const AStockConversion: TStockConversion);
begin
  AQuery.ParamByName('id').AsString := AStockConversion.Id;
  AQuery.ParamByName('active').AsInteger := Ord(AStockConversion.Active);
  BindText(AQuery, 'product_id', AStockConversion.ProductId);
  BindText(AQuery, 'unit_id', AStockConversion.UnitId);
  BindNumber(AQuery, 'factor_milli', AStockConversion.FactorMilli);
end;

function TStockConversionRepository.Find(const ACompanyId, AEstablishmentId, AId: string; out AStockConversion: TStockConversion): Boolean;
var
  Q: TFDQuery;
begin
  Q := OpenRow(Table, ACompanyId, AEstablishmentId, AId);
  try
    Result := not Q.Eof;
    if Result then
      AStockConversion := ReadStockConversion(Q);
  finally
    Q.Free;
  end;
end;

function TStockConversionRepository.List(const ACompanyId, AEstablishmentId: string;
  const AQuery: TListQuery): TListResult<TStockConversion>;
var
  Q: TFDQuery;
begin
  Result.Items := nil;
  Q := OpenPage(Table, ACompanyId, AEstablishmentId, AQuery, Result.Total);
  try
    while not Q.Eof do
    begin
      Result.Items := Result.Items + [ReadStockConversion(Q)];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TStockConversionRepository.Insert(const AStockConversion: TStockConversion);
var
  Q: TFDQuery;
begin
  Q := NewInsert(Table, Fields);
  try
    BindScope(Q, Table, AStockConversion.CompanyId, AStockConversion.EstablishmentId);
    BindStockConversion(Q, AStockConversion);
    Execute(Q);
  finally
    Q.Free;
  end;
end;

function TStockConversionRepository.Update(const AStockConversion: TStockConversion; const AExpectedVersion: Integer): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewUpdate(Table, Fields);
  try
    BindScope(Q, Table, AStockConversion.CompanyId, AStockConversion.EstablishmentId);
    BindStockConversion(Q, AStockConversion);
    Q.ParamByName('expected').AsInteger := AExpectedVersion;
    Execute(Q);
    Result := Q.RowsAffected = 1;
  finally
    Q.Free;
  end;
end;

function TStockConversionRepository.Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
begin
  Result := DeleteRow(Table, ACompanyId, AEstablishmentId, AId);
end;

function TStockConversionRepository.ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
begin
  if AField = 'product_id' then
    Exit(StateOf('products', False, ACompanyId, AEstablishmentId, AId));
  if AField = 'unit_id' then
    Exit(StateOf('units', False, ACompanyId, AEstablishmentId, AId));
  raise EArgumentException.Create('unknown_reference');
end;

end.
