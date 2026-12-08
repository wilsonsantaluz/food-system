unit RhemAliceFood.Infrastructure.Catalog.MenuRepository;

// Persistência FireDAC de cardápio. Sem commit.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.Menu,
  RhemAliceFood.Application.Catalog.MenuPorts, RhemAliceFood.Infrastructure.Core.ScopedTable;

type
  TMenuRepository = class(TScopedRepository, IMenuRepository)
  public
    function Find(const ACompanyId, AEstablishmentId, AId: string; out AMenu: TMenu): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TMenu>;
    procedure Insert(const AMenu: TMenu);
    function Update(const AMenu: TMenu; const AExpectedVersion: Integer): Boolean;
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
  end;

implementation

uses
  System.SysUtils, FireDAC.Comp.Client, FireDAC.Stan.Param;

const
  Fields = 'name,channel';

function Table: TScopedTable;
begin
  Result.Name := 'menus';
  Result.Columns := Fields;
  Result.SearchColumns := 'name';
  Result.DefaultOrder := 'channel, name';
  Result.NumericColumns := '';
  Result.ByEstablishment := True;
end;

function ReadMenu(const AQuery: TFDQuery): TMenu;
begin
  Result.Id := AQuery.FieldByName('id').AsString;
  Result.CompanyId := AQuery.FieldByName('company_id').AsString;
  Result.EstablishmentId := AQuery.FieldByName('establishment_id').AsString;
  Result.Name := AQuery.FieldByName('name').AsString;
  Result.Channel := AQuery.FieldByName('channel').AsString;
  Result.Active := AQuery.FieldByName('active').AsInteger = 1;
  Result.Version := AQuery.FieldByName('version').AsInteger;
  Result.CreatedAt := AQuery.FieldByName('created_at').AsString;
  Result.UpdatedAt := AQuery.FieldByName('updated_at').AsString;
end;

procedure BindMenu(const AQuery: TFDQuery; const AMenu: TMenu);
begin
  AQuery.ParamByName('id').AsString := AMenu.Id;
  AQuery.ParamByName('active').AsInteger := Ord(AMenu.Active);
  BindText(AQuery, 'name', AMenu.Name);
  BindText(AQuery, 'channel', AMenu.Channel);
end;

function TMenuRepository.Find(const ACompanyId, AEstablishmentId, AId: string; out AMenu: TMenu): Boolean;
var
  Q: TFDQuery;
begin
  Q := OpenRow(Table, ACompanyId, AEstablishmentId, AId);
  try
    Result := not Q.Eof;
    if Result then
      AMenu := ReadMenu(Q);
  finally
    Q.Free;
  end;
end;

function TMenuRepository.List(const ACompanyId, AEstablishmentId: string;
  const AQuery: TListQuery): TListResult<TMenu>;
var
  Q: TFDQuery;
begin
  Result.Items := nil;
  Q := OpenPage(Table, ACompanyId, AEstablishmentId, AQuery, Result.Total);
  try
    while not Q.Eof do
    begin
      Result.Items := Result.Items + [ReadMenu(Q)];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TMenuRepository.Insert(const AMenu: TMenu);
var
  Q: TFDQuery;
begin
  Q := NewInsert(Table, Fields);
  try
    BindScope(Q, Table, AMenu.CompanyId, AMenu.EstablishmentId);
    BindMenu(Q, AMenu);
    Execute(Q);
  finally
    Q.Free;
  end;
end;

function TMenuRepository.Update(const AMenu: TMenu; const AExpectedVersion: Integer): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewUpdate(Table, Fields);
  try
    BindScope(Q, Table, AMenu.CompanyId, AMenu.EstablishmentId);
    BindMenu(Q, AMenu);
    Q.ParamByName('expected').AsInteger := AExpectedVersion;
    Execute(Q);
    Result := Q.RowsAffected = 1;
  finally
    Q.Free;
  end;
end;

function TMenuRepository.Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
begin
  Result := DeleteRow(Table, ACompanyId, AEstablishmentId, AId);
end;

end.
