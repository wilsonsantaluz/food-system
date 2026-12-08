unit RhemAliceFood.Infrastructure.Stock.StockWarehouseRepository;

// Persistência FireDAC de depósito. Sem commit.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.StockWarehouse,
  RhemAliceFood.Application.Stock.StockWarehousePorts, RhemAliceFood.Infrastructure.Core.ScopedTable;

type
  TStockWarehouseRepository = class(TScopedRepository, IStockWarehouseRepository)
  public
    function Find(const ACompanyId, AEstablishmentId, AId: string; out AStockWarehouse: TStockWarehouse): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TStockWarehouse>;
    procedure Insert(const AStockWarehouse: TStockWarehouse);
    function Update(const AStockWarehouse: TStockWarehouse; const AExpectedVersion: Integer): Boolean;
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
  end;

implementation

uses
  System.SysUtils, FireDAC.Comp.Client, FireDAC.Stan.Param;

const
  Fields = 'code,name,is_default';

function Table: TScopedTable;
begin
  Result.Name := 'stock_warehouses';
  Result.Columns := Fields;
  Result.SearchColumns := 'code,name';
  Result.DefaultOrder := 'is_default DESC, code';
  Result.NumericColumns := 'is_default';
  Result.ByEstablishment := True;
end;

function ReadStockWarehouse(const AQuery: TFDQuery): TStockWarehouse;
begin
  Result.Id := AQuery.FieldByName('id').AsString;
  Result.CompanyId := AQuery.FieldByName('company_id').AsString;
  Result.EstablishmentId := AQuery.FieldByName('establishment_id').AsString;
  Result.Code := AQuery.FieldByName('code').AsString;
  Result.Name := AQuery.FieldByName('name').AsString;
  Result.IsDefault := AQuery.FieldByName('is_default').AsInteger = 1;
  Result.Active := AQuery.FieldByName('active').AsInteger = 1;
  Result.Version := AQuery.FieldByName('version').AsInteger;
  Result.CreatedAt := AQuery.FieldByName('created_at').AsString;
  Result.UpdatedAt := AQuery.FieldByName('updated_at').AsString;
end;

procedure BindStockWarehouse(const AQuery: TFDQuery; const AStockWarehouse: TStockWarehouse);
begin
  AQuery.ParamByName('id').AsString := AStockWarehouse.Id;
  AQuery.ParamByName('active').AsInteger := Ord(AStockWarehouse.Active);
  BindText(AQuery, 'code', AStockWarehouse.Code);
  BindText(AQuery, 'name', AStockWarehouse.Name);
  BindNumber(AQuery, 'is_default', Ord(AStockWarehouse.IsDefault));
end;

function TStockWarehouseRepository.Find(const ACompanyId, AEstablishmentId, AId: string; out AStockWarehouse: TStockWarehouse): Boolean;
var
  Q: TFDQuery;
begin
  Q := OpenRow(Table, ACompanyId, AEstablishmentId, AId);
  try
    Result := not Q.Eof;
    if Result then
      AStockWarehouse := ReadStockWarehouse(Q);
  finally
    Q.Free;
  end;
end;

function TStockWarehouseRepository.List(const ACompanyId, AEstablishmentId: string;
  const AQuery: TListQuery): TListResult<TStockWarehouse>;
var
  Q: TFDQuery;
begin
  Result.Items := nil;
  Q := OpenPage(Table, ACompanyId, AEstablishmentId, AQuery, Result.Total);
  try
    while not Q.Eof do
    begin
      Result.Items := Result.Items + [ReadStockWarehouse(Q)];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TStockWarehouseRepository.Insert(const AStockWarehouse: TStockWarehouse);
var
  Q: TFDQuery;
begin
  Q := NewInsert(Table, Fields);
  try
    BindScope(Q, Table, AStockWarehouse.CompanyId, AStockWarehouse.EstablishmentId);
    BindStockWarehouse(Q, AStockWarehouse);
    Execute(Q);
  finally
    Q.Free;
  end;
end;

function TStockWarehouseRepository.Update(const AStockWarehouse: TStockWarehouse; const AExpectedVersion: Integer): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewUpdate(Table, Fields);
  try
    BindScope(Q, Table, AStockWarehouse.CompanyId, AStockWarehouse.EstablishmentId);
    BindStockWarehouse(Q, AStockWarehouse);
    Q.ParamByName('expected').AsInteger := AExpectedVersion;
    Execute(Q);
    Result := Q.RowsAffected = 1;
  finally
    Q.Free;
  end;
end;

function TStockWarehouseRepository.Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
begin
  Result := DeleteRow(Table, ACompanyId, AEstablishmentId, AId);
end;

end.
