unit RhemAliceFood.Infrastructure.Catalog.ProductOptionGroupRepository;

// Persistência FireDAC de pergunta do produto. Sem commit.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.ProductOptionGroup,
  RhemAliceFood.Application.Catalog.ProductOptionGroupPorts, RhemAliceFood.Infrastructure.Core.ScopedTable;

type
  TProductOptionGroupRepository = class(TScopedRepository, IProductOptionGroupRepository)
  public
    function Find(const ACompanyId, AEstablishmentId, AId: string; out AProductOptionGroup: TProductOptionGroup): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TProductOptionGroup>;
    procedure Insert(const AProductOptionGroup: TProductOptionGroup);
    function Update(const AProductOptionGroup: TProductOptionGroup; const AExpectedVersion: Integer): Boolean;
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
    function ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
  end;

implementation

uses
  System.SysUtils, FireDAC.Comp.Client, FireDAC.Stan.Param;

const
  Fields = 'product_id,option_group_id,position';

function Table: TScopedTable;
begin
  Result.Name := 'product_option_groups';
  Result.Columns := Fields;
  Result.SearchColumns := '';
  Result.DefaultOrder := 'product_id, position';
  Result.NumericColumns := 'position';
  Result.ByEstablishment := False;
end;

function ReadProductOptionGroup(const AQuery: TFDQuery): TProductOptionGroup;
begin
  Result.Id := AQuery.FieldByName('id').AsString;
  Result.CompanyId := AQuery.FieldByName('company_id').AsString;
  Result.ProductId := AQuery.FieldByName('product_id').AsString;
  Result.OptionGroupId := AQuery.FieldByName('option_group_id').AsString;
  Result.Position := AQuery.FieldByName('position').AsInteger;
  Result.Active := AQuery.FieldByName('active').AsInteger = 1;
  Result.Version := AQuery.FieldByName('version').AsInteger;
  Result.CreatedAt := AQuery.FieldByName('created_at').AsString;
  Result.UpdatedAt := AQuery.FieldByName('updated_at').AsString;
end;

procedure BindProductOptionGroup(const AQuery: TFDQuery; const AProductOptionGroup: TProductOptionGroup);
begin
  AQuery.ParamByName('id').AsString := AProductOptionGroup.Id;
  AQuery.ParamByName('active').AsInteger := Ord(AProductOptionGroup.Active);
  BindText(AQuery, 'product_id', AProductOptionGroup.ProductId);
  BindText(AQuery, 'option_group_id', AProductOptionGroup.OptionGroupId);
  BindNumber(AQuery, 'position', AProductOptionGroup.Position);
end;

function TProductOptionGroupRepository.Find(const ACompanyId, AEstablishmentId, AId: string; out AProductOptionGroup: TProductOptionGroup): Boolean;
var
  Q: TFDQuery;
begin
  Q := OpenRow(Table, ACompanyId, AEstablishmentId, AId);
  try
    Result := not Q.Eof;
    if Result then
      AProductOptionGroup := ReadProductOptionGroup(Q);
  finally
    Q.Free;
  end;
end;

function TProductOptionGroupRepository.List(const ACompanyId, AEstablishmentId: string;
  const AQuery: TListQuery): TListResult<TProductOptionGroup>;
var
  Q: TFDQuery;
begin
  Result.Items := nil;
  Q := OpenPage(Table, ACompanyId, AEstablishmentId, AQuery, Result.Total);
  try
    while not Q.Eof do
    begin
      Result.Items := Result.Items + [ReadProductOptionGroup(Q)];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TProductOptionGroupRepository.Insert(const AProductOptionGroup: TProductOptionGroup);
var
  Q: TFDQuery;
begin
  Q := NewInsert(Table, Fields);
  try
    BindScope(Q, Table, AProductOptionGroup.CompanyId, '');
    BindProductOptionGroup(Q, AProductOptionGroup);
    Execute(Q);
  finally
    Q.Free;
  end;
end;

function TProductOptionGroupRepository.Update(const AProductOptionGroup: TProductOptionGroup; const AExpectedVersion: Integer): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewUpdate(Table, Fields);
  try
    BindScope(Q, Table, AProductOptionGroup.CompanyId, '');
    BindProductOptionGroup(Q, AProductOptionGroup);
    Q.ParamByName('expected').AsInteger := AExpectedVersion;
    Execute(Q);
    Result := Q.RowsAffected = 1;
  finally
    Q.Free;
  end;
end;

function TProductOptionGroupRepository.Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
begin
  Result := DeleteRow(Table, ACompanyId, AEstablishmentId, AId);
end;

function TProductOptionGroupRepository.ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
begin
  if AField = 'product_id' then
    Exit(StateOf('products', False, ACompanyId, AEstablishmentId, AId));
  if AField = 'option_group_id' then
    Exit(StateOf('option_groups', False, ACompanyId, AEstablishmentId, AId));
  raise EArgumentException.Create('unknown_reference');
end;

end.
