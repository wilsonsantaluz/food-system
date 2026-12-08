unit RhemAliceFood.Infrastructure.Catalog.OptionGroupItemRepository;

// Persistência FireDAC de opção. Sem commit.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.OptionGroupItem,
  RhemAliceFood.Application.Catalog.OptionGroupItemPorts, RhemAliceFood.Infrastructure.Core.ScopedTable;

type
  TOptionGroupItemRepository = class(TScopedRepository, IOptionGroupItemRepository)
  public
    function Find(const ACompanyId, AEstablishmentId, AId: string; out AOptionGroupItem: TOptionGroupItem): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TOptionGroupItem>;
    procedure Insert(const AOptionGroupItem: TOptionGroupItem);
    function Update(const AOptionGroupItem: TOptionGroupItem; const AExpectedVersion: Integer): Boolean;
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
    function ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
  end;

implementation

uses
  System.SysUtils, FireDAC.Comp.Client, FireDAC.Stan.Param;

const
  Fields = 'option_group_id,product_id,description,additional_cents,included,position';

function Table: TScopedTable;
begin
  Result.Name := 'option_group_items';
  Result.Columns := Fields;
  Result.SearchColumns := 'description';
  Result.DefaultOrder := 'option_group_id, position, description';
  Result.NumericColumns := 'additional_cents,included,position';
  Result.ByEstablishment := False;
end;

function ReadOptionGroupItem(const AQuery: TFDQuery): TOptionGroupItem;
begin
  Result.Id := AQuery.FieldByName('id').AsString;
  Result.CompanyId := AQuery.FieldByName('company_id').AsString;
  Result.OptionGroupId := AQuery.FieldByName('option_group_id').AsString;
  Result.ProductId := AQuery.FieldByName('product_id').AsString;
  Result.Description := AQuery.FieldByName('description').AsString;
  Result.AdditionalCents := AQuery.FieldByName('additional_cents').AsLargeInt;
  Result.Included := AQuery.FieldByName('included').AsInteger = 1;
  Result.Position := AQuery.FieldByName('position').AsInteger;
  Result.Active := AQuery.FieldByName('active').AsInteger = 1;
  Result.Version := AQuery.FieldByName('version').AsInteger;
  Result.CreatedAt := AQuery.FieldByName('created_at').AsString;
  Result.UpdatedAt := AQuery.FieldByName('updated_at').AsString;
end;

procedure BindOptionGroupItem(const AQuery: TFDQuery; const AOptionGroupItem: TOptionGroupItem);
begin
  AQuery.ParamByName('id').AsString := AOptionGroupItem.Id;
  AQuery.ParamByName('active').AsInteger := Ord(AOptionGroupItem.Active);
  BindText(AQuery, 'option_group_id', AOptionGroupItem.OptionGroupId);
  BindText(AQuery, 'product_id', AOptionGroupItem.ProductId);
  BindText(AQuery, 'description', AOptionGroupItem.Description);
  BindNumber(AQuery, 'additional_cents', AOptionGroupItem.AdditionalCents);
  BindNumber(AQuery, 'included', Ord(AOptionGroupItem.Included));
  BindNumber(AQuery, 'position', AOptionGroupItem.Position);
end;

function TOptionGroupItemRepository.Find(const ACompanyId, AEstablishmentId, AId: string; out AOptionGroupItem: TOptionGroupItem): Boolean;
var
  Q: TFDQuery;
begin
  Q := OpenRow(Table, ACompanyId, AEstablishmentId, AId);
  try
    Result := not Q.Eof;
    if Result then
      AOptionGroupItem := ReadOptionGroupItem(Q);
  finally
    Q.Free;
  end;
end;

function TOptionGroupItemRepository.List(const ACompanyId, AEstablishmentId: string;
  const AQuery: TListQuery): TListResult<TOptionGroupItem>;
var
  Q: TFDQuery;
begin
  Result.Items := nil;
  Q := OpenPage(Table, ACompanyId, AEstablishmentId, AQuery, Result.Total);
  try
    while not Q.Eof do
    begin
      Result.Items := Result.Items + [ReadOptionGroupItem(Q)];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TOptionGroupItemRepository.Insert(const AOptionGroupItem: TOptionGroupItem);
var
  Q: TFDQuery;
begin
  Q := NewInsert(Table, Fields);
  try
    BindScope(Q, Table, AOptionGroupItem.CompanyId, '');
    BindOptionGroupItem(Q, AOptionGroupItem);
    Execute(Q);
  finally
    Q.Free;
  end;
end;

function TOptionGroupItemRepository.Update(const AOptionGroupItem: TOptionGroupItem; const AExpectedVersion: Integer): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewUpdate(Table, Fields);
  try
    BindScope(Q, Table, AOptionGroupItem.CompanyId, '');
    BindOptionGroupItem(Q, AOptionGroupItem);
    Q.ParamByName('expected').AsInteger := AExpectedVersion;
    Execute(Q);
    Result := Q.RowsAffected = 1;
  finally
    Q.Free;
  end;
end;

function TOptionGroupItemRepository.Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
begin
  Result := DeleteRow(Table, ACompanyId, AEstablishmentId, AId);
end;

function TOptionGroupItemRepository.ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
begin
  if AField = 'option_group_id' then
    Exit(StateOf('option_groups', False, ACompanyId, AEstablishmentId, AId));
  if AField = 'product_id' then
    Exit(StateOf('products', False, ACompanyId, AEstablishmentId, AId));
  raise EArgumentException.Create('unknown_reference');
end;

end.
