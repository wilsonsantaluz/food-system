unit RhemAliceFood.Infrastructure.Catalog.ProductAvailabilityRepository;

// Persistência FireDAC de disponibilidade. Sem commit.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.ProductAvailability,
  RhemAliceFood.Application.Catalog.ProductAvailabilityPorts, RhemAliceFood.Infrastructure.Core.ScopedTable;

type
  TProductAvailabilityRepository = class(TScopedRepository, IProductAvailabilityRepository)
  public
    function Find(const ACompanyId, AEstablishmentId, AId: string; out AProductAvailability: TProductAvailability): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TProductAvailability>;
    procedure Insert(const AProductAvailability: TProductAvailability);
    function Update(const AProductAvailability: TProductAvailability; const AExpectedVersion: Integer): Boolean;
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
    function ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
  end;

implementation

uses
  System.SysUtils, FireDAC.Comp.Client, FireDAC.Stan.Param;

const
  Fields = 'product_id,available';

function Table: TScopedTable;
begin
  Result.Name := 'product_availability';
  Result.Columns := Fields;
  Result.SearchColumns := '';
  Result.DefaultOrder := 'product_id';
  Result.NumericColumns := 'available';
  Result.ByEstablishment := True;
end;

function ReadProductAvailability(const AQuery: TFDQuery): TProductAvailability;
begin
  Result.Id := AQuery.FieldByName('id').AsString;
  Result.CompanyId := AQuery.FieldByName('company_id').AsString;
  Result.EstablishmentId := AQuery.FieldByName('establishment_id').AsString;
  Result.ProductId := AQuery.FieldByName('product_id').AsString;
  Result.Available := AQuery.FieldByName('available').AsInteger = 1;
  Result.Active := AQuery.FieldByName('active').AsInteger = 1;
  Result.Version := AQuery.FieldByName('version').AsInteger;
  Result.CreatedAt := AQuery.FieldByName('created_at').AsString;
  Result.UpdatedAt := AQuery.FieldByName('updated_at').AsString;
end;

procedure BindProductAvailability(const AQuery: TFDQuery; const AProductAvailability: TProductAvailability);
begin
  AQuery.ParamByName('id').AsString := AProductAvailability.Id;
  AQuery.ParamByName('active').AsInteger := Ord(AProductAvailability.Active);
  BindText(AQuery, 'product_id', AProductAvailability.ProductId);
  BindNumber(AQuery, 'available', Ord(AProductAvailability.Available));
end;

function TProductAvailabilityRepository.Find(const ACompanyId, AEstablishmentId, AId: string; out AProductAvailability: TProductAvailability): Boolean;
var
  Q: TFDQuery;
begin
  Q := OpenRow(Table, ACompanyId, AEstablishmentId, AId);
  try
    Result := not Q.Eof;
    if Result then
      AProductAvailability := ReadProductAvailability(Q);
  finally
    Q.Free;
  end;
end;

function TProductAvailabilityRepository.List(const ACompanyId, AEstablishmentId: string;
  const AQuery: TListQuery): TListResult<TProductAvailability>;
var
  Q: TFDQuery;
begin
  Result.Items := nil;
  Q := OpenPage(Table, ACompanyId, AEstablishmentId, AQuery, Result.Total);
  try
    while not Q.Eof do
    begin
      Result.Items := Result.Items + [ReadProductAvailability(Q)];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TProductAvailabilityRepository.Insert(const AProductAvailability: TProductAvailability);
var
  Q: TFDQuery;
begin
  Q := NewInsert(Table, Fields);
  try
    BindScope(Q, Table, AProductAvailability.CompanyId, AProductAvailability.EstablishmentId);
    BindProductAvailability(Q, AProductAvailability);
    Execute(Q);
  finally
    Q.Free;
  end;
end;

function TProductAvailabilityRepository.Update(const AProductAvailability: TProductAvailability; const AExpectedVersion: Integer): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewUpdate(Table, Fields);
  try
    BindScope(Q, Table, AProductAvailability.CompanyId, AProductAvailability.EstablishmentId);
    BindProductAvailability(Q, AProductAvailability);
    Q.ParamByName('expected').AsInteger := AExpectedVersion;
    Execute(Q);
    Result := Q.RowsAffected = 1;
  finally
    Q.Free;
  end;
end;

function TProductAvailabilityRepository.Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
begin
  Result := DeleteRow(Table, ACompanyId, AEstablishmentId, AId);
end;

function TProductAvailabilityRepository.ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
begin
  if AField = 'product_id' then
    Exit(StateOf('products', False, ACompanyId, AEstablishmentId, AId));
  raise EArgumentException.Create('unknown_reference');
end;

end.
