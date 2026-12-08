unit RhemAliceFood.Infrastructure.Orders.DeliveryZoneRepository;

// Persistência FireDAC de região de entrega. Sem commit.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Orders.DeliveryZone,
  RhemAliceFood.Application.Orders.DeliveryZonePorts, RhemAliceFood.Infrastructure.Core.ScopedTable;

type
  TDeliveryZoneRepository = class(TScopedRepository, IDeliveryZoneRepository)
  public
    function Find(const ACompanyId, AEstablishmentId, AId: string; out ADeliveryZone: TDeliveryZone): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TDeliveryZone>;
    procedure Insert(const ADeliveryZone: TDeliveryZone);
    function Update(const ADeliveryZone: TDeliveryZone; const AExpectedVersion: Integer): Boolean;
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
  end;

implementation

uses
  System.SysUtils, FireDAC.Comp.Client, FireDAC.Stan.Param;

const
  Fields = 'description,fee_cents,estimated_minutes';

function Table: TScopedTable;
begin
  Result.Name := 'delivery_zones';
  Result.Columns := Fields;
  Result.SearchColumns := 'description';
  Result.DefaultOrder := 'description';
  Result.NumericColumns := 'fee_cents,estimated_minutes';
  Result.ByEstablishment := True;
end;

function ReadDeliveryZone(const AQuery: TFDQuery): TDeliveryZone;
begin
  Result.Id := AQuery.FieldByName('id').AsString;
  Result.CompanyId := AQuery.FieldByName('company_id').AsString;
  Result.EstablishmentId := AQuery.FieldByName('establishment_id').AsString;
  Result.Description := AQuery.FieldByName('description').AsString;
  Result.FeeCents := AQuery.FieldByName('fee_cents').AsLargeInt;
  Result.EstimatedMinutes := AQuery.FieldByName('estimated_minutes').AsInteger;
  Result.Active := AQuery.FieldByName('active').AsInteger = 1;
  Result.Version := AQuery.FieldByName('version').AsInteger;
  Result.CreatedAt := AQuery.FieldByName('created_at').AsString;
  Result.UpdatedAt := AQuery.FieldByName('updated_at').AsString;
end;

procedure BindDeliveryZone(const AQuery: TFDQuery; const ADeliveryZone: TDeliveryZone);
begin
  AQuery.ParamByName('id').AsString := ADeliveryZone.Id;
  AQuery.ParamByName('active').AsInteger := Ord(ADeliveryZone.Active);
  BindText(AQuery, 'description', ADeliveryZone.Description);
  BindNumber(AQuery, 'fee_cents', ADeliveryZone.FeeCents);
  BindNumber(AQuery, 'estimated_minutes', ADeliveryZone.EstimatedMinutes);
end;

function TDeliveryZoneRepository.Find(const ACompanyId, AEstablishmentId, AId: string; out ADeliveryZone: TDeliveryZone): Boolean;
var
  Q: TFDQuery;
begin
  Q := OpenRow(Table, ACompanyId, AEstablishmentId, AId);
  try
    Result := not Q.Eof;
    if Result then
      ADeliveryZone := ReadDeliveryZone(Q);
  finally
    Q.Free;
  end;
end;

function TDeliveryZoneRepository.List(const ACompanyId, AEstablishmentId: string;
  const AQuery: TListQuery): TListResult<TDeliveryZone>;
var
  Q: TFDQuery;
begin
  Result.Items := nil;
  Q := OpenPage(Table, ACompanyId, AEstablishmentId, AQuery, Result.Total);
  try
    while not Q.Eof do
    begin
      Result.Items := Result.Items + [ReadDeliveryZone(Q)];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TDeliveryZoneRepository.Insert(const ADeliveryZone: TDeliveryZone);
var
  Q: TFDQuery;
begin
  Q := NewInsert(Table, Fields);
  try
    BindScope(Q, Table, ADeliveryZone.CompanyId, ADeliveryZone.EstablishmentId);
    BindDeliveryZone(Q, ADeliveryZone);
    Execute(Q);
  finally
    Q.Free;
  end;
end;

function TDeliveryZoneRepository.Update(const ADeliveryZone: TDeliveryZone; const AExpectedVersion: Integer): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewUpdate(Table, Fields);
  try
    BindScope(Q, Table, ADeliveryZone.CompanyId, ADeliveryZone.EstablishmentId);
    BindDeliveryZone(Q, ADeliveryZone);
    Q.ParamByName('expected').AsInteger := AExpectedVersion;
    Execute(Q);
    Result := Q.RowsAffected = 1;
  finally
    Q.Free;
  end;
end;

function TDeliveryZoneRepository.Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
begin
  Result := DeleteRow(Table, ACompanyId, AEstablishmentId, AId);
end;

end.
