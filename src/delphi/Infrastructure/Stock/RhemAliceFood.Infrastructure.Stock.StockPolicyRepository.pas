unit RhemAliceFood.Infrastructure.Stock.StockPolicyRepository;

// Persistência FireDAC de política de estoque. Sem commit.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.StockPolicy,
  RhemAliceFood.Application.Stock.StockPolicyPorts, RhemAliceFood.Infrastructure.Core.ScopedTable;

type
  TStockPolicyRepository = class(TScopedRepository, IStockPolicyRepository)
  public
    function Find(const ACompanyId, AEstablishmentId, AId: string; out AStockPolicy: TStockPolicy): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TStockPolicy>;
    procedure Insert(const AStockPolicy: TStockPolicy);
    function Update(const AStockPolicy: TStockPolicy; const AExpectedVersion: Integer): Boolean;
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
    function ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
  end;

implementation

uses
  System.SysUtils, FireDAC.Comp.Client, FireDAC.Stan.Param;

const
  Fields = 'product_id,mode,base_unit_id,minimum_milli,allow_negative';

function Table: TScopedTable;
begin
  Result.Name := 'stock_policies';
  Result.Columns := Fields;
  Result.SearchColumns := '';
  Result.DefaultOrder := 'product_id';
  Result.NumericColumns := 'minimum_milli,allow_negative';
  Result.ByEstablishment := True;
end;

function ReadStockPolicy(const AQuery: TFDQuery): TStockPolicy;
begin
  Result.Id := AQuery.FieldByName('id').AsString;
  Result.CompanyId := AQuery.FieldByName('company_id').AsString;
  Result.EstablishmentId := AQuery.FieldByName('establishment_id').AsString;
  Result.ProductId := AQuery.FieldByName('product_id').AsString;
  Result.Mode := AQuery.FieldByName('mode').AsString;
  Result.BaseUnitId := AQuery.FieldByName('base_unit_id').AsString;
  Result.MinimumMilli := AQuery.FieldByName('minimum_milli').AsInteger;
  Result.AllowNegative := AQuery.FieldByName('allow_negative').AsInteger = 1;
  Result.Active := AQuery.FieldByName('active').AsInteger = 1;
  Result.Version := AQuery.FieldByName('version').AsInteger;
  Result.CreatedAt := AQuery.FieldByName('created_at').AsString;
  Result.UpdatedAt := AQuery.FieldByName('updated_at').AsString;
end;

procedure BindStockPolicy(const AQuery: TFDQuery; const AStockPolicy: TStockPolicy);
begin
  AQuery.ParamByName('id').AsString := AStockPolicy.Id;
  AQuery.ParamByName('active').AsInteger := Ord(AStockPolicy.Active);
  BindText(AQuery, 'product_id', AStockPolicy.ProductId);
  BindText(AQuery, 'mode', AStockPolicy.Mode);
  BindText(AQuery, 'base_unit_id', AStockPolicy.BaseUnitId);
  BindNumber(AQuery, 'minimum_milli', AStockPolicy.MinimumMilli);
  BindNumber(AQuery, 'allow_negative', Ord(AStockPolicy.AllowNegative));
end;

function TStockPolicyRepository.Find(const ACompanyId, AEstablishmentId, AId: string; out AStockPolicy: TStockPolicy): Boolean;
var
  Q: TFDQuery;
begin
  Q := OpenRow(Table, ACompanyId, AEstablishmentId, AId);
  try
    Result := not Q.Eof;
    if Result then
      AStockPolicy := ReadStockPolicy(Q);
  finally
    Q.Free;
  end;
end;

function TStockPolicyRepository.List(const ACompanyId, AEstablishmentId: string;
  const AQuery: TListQuery): TListResult<TStockPolicy>;
var
  Q: TFDQuery;
begin
  Result.Items := nil;
  Q := OpenPage(Table, ACompanyId, AEstablishmentId, AQuery, Result.Total);
  try
    while not Q.Eof do
    begin
      Result.Items := Result.Items + [ReadStockPolicy(Q)];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TStockPolicyRepository.Insert(const AStockPolicy: TStockPolicy);
var
  Q: TFDQuery;
begin
  Q := NewInsert(Table, Fields);
  try
    BindScope(Q, Table, AStockPolicy.CompanyId, AStockPolicy.EstablishmentId);
    BindStockPolicy(Q, AStockPolicy);
    Execute(Q);
  finally
    Q.Free;
  end;
end;

function TStockPolicyRepository.Update(const AStockPolicy: TStockPolicy; const AExpectedVersion: Integer): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewUpdate(Table, Fields);
  try
    BindScope(Q, Table, AStockPolicy.CompanyId, AStockPolicy.EstablishmentId);
    BindStockPolicy(Q, AStockPolicy);
    Q.ParamByName('expected').AsInteger := AExpectedVersion;
    Execute(Q);
    Result := Q.RowsAffected = 1;
  finally
    Q.Free;
  end;
end;

function TStockPolicyRepository.Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
begin
  Result := DeleteRow(Table, ACompanyId, AEstablishmentId, AId);
end;

function TStockPolicyRepository.ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
begin
  if AField = 'product_id' then
    Exit(StateOf('products', False, ACompanyId, AEstablishmentId, AId));
  if AField = 'base_unit_id' then
    Exit(StateOf('units', False, ACompanyId, AEstablishmentId, AId));
  raise EArgumentException.Create('unknown_reference');
end;

end.
