unit RhemAliceFood.Infrastructure.Catalog.MenuEntryRepository;

// Persistência FireDAC de item de cardápio. Sem commit.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.MenuEntry,
  RhemAliceFood.Application.Catalog.MenuEntryPorts, RhemAliceFood.Infrastructure.Core.ScopedTable;

type
  TMenuEntryRepository = class(TScopedRepository, IMenuEntryRepository)
  public
    function Find(const ACompanyId, AEstablishmentId, AId: string; out AMenuEntry: TMenuEntry): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TMenuEntry>;
    procedure Insert(const AMenuEntry: TMenuEntry);
    function Update(const AMenuEntry: TMenuEntry; const AExpectedVersion: Integer): Boolean;
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
    function ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
  end;

implementation

uses
  System.SysUtils, FireDAC.Comp.Client, FireDAC.Stan.Param;

const
  Fields = 'menu_id,product_id,position,available';

function Table: TScopedTable;
begin
  Result.Name := 'menu_items';
  Result.Columns := Fields;
  Result.SearchColumns := '';
  Result.DefaultOrder := 'menu_id, position';
  Result.NumericColumns := 'position,available';
  Result.ByEstablishment := True;
end;

function ReadMenuEntry(const AQuery: TFDQuery): TMenuEntry;
begin
  Result.Id := AQuery.FieldByName('id').AsString;
  Result.CompanyId := AQuery.FieldByName('company_id').AsString;
  Result.EstablishmentId := AQuery.FieldByName('establishment_id').AsString;
  Result.MenuId := AQuery.FieldByName('menu_id').AsString;
  Result.ProductId := AQuery.FieldByName('product_id').AsString;
  Result.Position := AQuery.FieldByName('position').AsInteger;
  Result.Available := AQuery.FieldByName('available').AsInteger = 1;
  Result.Active := AQuery.FieldByName('active').AsInteger = 1;
  Result.Version := AQuery.FieldByName('version').AsInteger;
  Result.CreatedAt := AQuery.FieldByName('created_at').AsString;
  Result.UpdatedAt := AQuery.FieldByName('updated_at').AsString;
end;

procedure BindMenuEntry(const AQuery: TFDQuery; const AMenuEntry: TMenuEntry);
begin
  AQuery.ParamByName('id').AsString := AMenuEntry.Id;
  AQuery.ParamByName('active').AsInteger := Ord(AMenuEntry.Active);
  BindText(AQuery, 'menu_id', AMenuEntry.MenuId);
  BindText(AQuery, 'product_id', AMenuEntry.ProductId);
  BindNumber(AQuery, 'position', AMenuEntry.Position);
  BindNumber(AQuery, 'available', Ord(AMenuEntry.Available));
end;

function TMenuEntryRepository.Find(const ACompanyId, AEstablishmentId, AId: string; out AMenuEntry: TMenuEntry): Boolean;
var
  Q: TFDQuery;
begin
  Q := OpenRow(Table, ACompanyId, AEstablishmentId, AId);
  try
    Result := not Q.Eof;
    if Result then
      AMenuEntry := ReadMenuEntry(Q);
  finally
    Q.Free;
  end;
end;

function TMenuEntryRepository.List(const ACompanyId, AEstablishmentId: string;
  const AQuery: TListQuery): TListResult<TMenuEntry>;
var
  Q: TFDQuery;
begin
  Result.Items := nil;
  Q := OpenPage(Table, ACompanyId, AEstablishmentId, AQuery, Result.Total);
  try
    while not Q.Eof do
    begin
      Result.Items := Result.Items + [ReadMenuEntry(Q)];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TMenuEntryRepository.Insert(const AMenuEntry: TMenuEntry);
var
  Q: TFDQuery;
begin
  Q := NewInsert(Table, Fields);
  try
    BindScope(Q, Table, AMenuEntry.CompanyId, AMenuEntry.EstablishmentId);
    BindMenuEntry(Q, AMenuEntry);
    Execute(Q);
  finally
    Q.Free;
  end;
end;

function TMenuEntryRepository.Update(const AMenuEntry: TMenuEntry; const AExpectedVersion: Integer): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewUpdate(Table, Fields);
  try
    BindScope(Q, Table, AMenuEntry.CompanyId, AMenuEntry.EstablishmentId);
    BindMenuEntry(Q, AMenuEntry);
    Q.ParamByName('expected').AsInteger := AExpectedVersion;
    Execute(Q);
    Result := Q.RowsAffected = 1;
  finally
    Q.Free;
  end;
end;

function TMenuEntryRepository.Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
begin
  Result := DeleteRow(Table, ACompanyId, AEstablishmentId, AId);
end;

function TMenuEntryRepository.ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
begin
  if AField = 'menu_id' then
    Exit(StateOf('menus', True, ACompanyId, AEstablishmentId, AId));
  if AField = 'product_id' then
    Exit(StateOf('products', False, ACompanyId, AEstablishmentId, AId));
  raise EArgumentException.Create('unknown_reference');
end;

end.
