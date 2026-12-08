unit RhemAliceFood.Infrastructure.Catalog.PriceRepository;

// Persistência FireDAC de preço. Sem commit.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.Price,
  RhemAliceFood.Application.Catalog.PricePorts, RhemAliceFood.Infrastructure.Core.ScopedTable;

type
  TPriceRepository = class(TScopedRepository, IPriceRepository)
  public
    function Find(const ACompanyId, AEstablishmentId, AId: string; out APrice: TPrice): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TPrice>;
    procedure Insert(const APrice: TPrice);
    function Update(const APrice: TPrice; const AExpectedVersion: Integer): Boolean;
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
    function ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
  end;

implementation

uses
  System.SysUtils, FireDAC.Comp.Client, FireDAC.Stan.Param;

const
  Fields = 'product_id,channel,valid_from,valid_until,amount_cents';

function Table: TScopedTable;
begin
  Result.Name := 'prices';
  Result.Columns := Fields;
  Result.SearchColumns := '';
  Result.DefaultOrder := 'product_id, channel, valid_from';
  Result.NumericColumns := 'amount_cents';
  Result.ByEstablishment := True;
end;

function ReadPrice(const AQuery: TFDQuery): TPrice;
begin
  Result.Id := AQuery.FieldByName('id').AsString;
  Result.CompanyId := AQuery.FieldByName('company_id').AsString;
  Result.EstablishmentId := AQuery.FieldByName('establishment_id').AsString;
  Result.ProductId := AQuery.FieldByName('product_id').AsString;
  Result.Channel := AQuery.FieldByName('channel').AsString;
  Result.ValidFrom := AQuery.FieldByName('valid_from').AsString;
  Result.ValidUntil := AQuery.FieldByName('valid_until').AsString;
  Result.AmountCents := AQuery.FieldByName('amount_cents').AsLargeInt;
  Result.Active := AQuery.FieldByName('active').AsInteger = 1;
  Result.Version := AQuery.FieldByName('version').AsInteger;
  Result.CreatedAt := AQuery.FieldByName('created_at').AsString;
  Result.UpdatedAt := AQuery.FieldByName('updated_at').AsString;
end;

procedure BindPrice(const AQuery: TFDQuery; const APrice: TPrice);
begin
  AQuery.ParamByName('id').AsString := APrice.Id;
  AQuery.ParamByName('active').AsInteger := Ord(APrice.Active);
  BindText(AQuery, 'product_id', APrice.ProductId);
  BindText(AQuery, 'channel', APrice.Channel);
  BindText(AQuery, 'valid_from', APrice.ValidFrom);
  BindText(AQuery, 'valid_until', APrice.ValidUntil);
  BindNumber(AQuery, 'amount_cents', APrice.AmountCents);
end;

function TPriceRepository.Find(const ACompanyId, AEstablishmentId, AId: string; out APrice: TPrice): Boolean;
var
  Q: TFDQuery;
begin
  Q := OpenRow(Table, ACompanyId, AEstablishmentId, AId);
  try
    Result := not Q.Eof;
    if Result then
      APrice := ReadPrice(Q);
  finally
    Q.Free;
  end;
end;

function TPriceRepository.List(const ACompanyId, AEstablishmentId: string;
  const AQuery: TListQuery): TListResult<TPrice>;
var
  Q: TFDQuery;
begin
  Result.Items := nil;
  Q := OpenPage(Table, ACompanyId, AEstablishmentId, AQuery, Result.Total);
  try
    while not Q.Eof do
    begin
      Result.Items := Result.Items + [ReadPrice(Q)];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TPriceRepository.Insert(const APrice: TPrice);
var
  Q: TFDQuery;
begin
  Q := NewInsert(Table, Fields);
  try
    BindScope(Q, Table, APrice.CompanyId, APrice.EstablishmentId);
    BindPrice(Q, APrice);
    Execute(Q);
  finally
    Q.Free;
  end;
end;

function TPriceRepository.Update(const APrice: TPrice; const AExpectedVersion: Integer): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewUpdate(Table, Fields);
  try
    BindScope(Q, Table, APrice.CompanyId, APrice.EstablishmentId);
    BindPrice(Q, APrice);
    Q.ParamByName('expected').AsInteger := AExpectedVersion;
    Execute(Q);
    Result := Q.RowsAffected = 1;
  finally
    Q.Free;
  end;
end;

function TPriceRepository.Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
begin
  Result := DeleteRow(Table, ACompanyId, AEstablishmentId, AId);
end;

function TPriceRepository.ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
begin
  if AField = 'product_id' then
    Exit(StateOf('products', False, ACompanyId, AEstablishmentId, AId));
  raise EArgumentException.Create('unknown_reference');
end;

end.
