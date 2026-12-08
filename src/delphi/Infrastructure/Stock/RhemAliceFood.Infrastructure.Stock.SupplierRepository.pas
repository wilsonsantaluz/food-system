unit RhemAliceFood.Infrastructure.Stock.SupplierRepository;

// Persistência FireDAC de fornecedor. Sem commit.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.Supplier,
  RhemAliceFood.Application.Stock.SupplierPorts, RhemAliceFood.Infrastructure.Core.ScopedTable;

type
  TSupplierRepository = class(TScopedRepository, ISupplierRepository)
  public
    function Find(const ACompanyId, AEstablishmentId, AId: string; out ASupplier: TSupplier): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TSupplier>;
    procedure Insert(const ASupplier: TSupplier);
    function Update(const ASupplier: TSupplier; const AExpectedVersion: Integer): Boolean;
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
  end;

implementation

uses
  System.SysUtils, FireDAC.Comp.Client, FireDAC.Stan.Param;

const
  Fields = 'name,document,email,phone,contact_name,notes';

function Table: TScopedTable;
begin
  Result.Name := 'suppliers';
  Result.Columns := Fields;
  Result.SearchColumns := 'name,document,email';
  Result.DefaultOrder := 'name';
  Result.NumericColumns := '';
  Result.ByEstablishment := False;
end;

function ReadSupplier(const AQuery: TFDQuery): TSupplier;
begin
  Result.Id := AQuery.FieldByName('id').AsString;
  Result.CompanyId := AQuery.FieldByName('company_id').AsString;
  Result.Name := AQuery.FieldByName('name').AsString;
  Result.Document := AQuery.FieldByName('document').AsString;
  Result.Email := AQuery.FieldByName('email').AsString;
  Result.Phone := AQuery.FieldByName('phone').AsString;
  Result.ContactName := AQuery.FieldByName('contact_name').AsString;
  Result.Notes := AQuery.FieldByName('notes').AsString;
  Result.Active := AQuery.FieldByName('active').AsInteger = 1;
  Result.Version := AQuery.FieldByName('version').AsInteger;
  Result.CreatedAt := AQuery.FieldByName('created_at').AsString;
  Result.UpdatedAt := AQuery.FieldByName('updated_at').AsString;
end;

procedure BindSupplier(const AQuery: TFDQuery; const ASupplier: TSupplier);
begin
  AQuery.ParamByName('id').AsString := ASupplier.Id;
  AQuery.ParamByName('active').AsInteger := Ord(ASupplier.Active);
  BindText(AQuery, 'name', ASupplier.Name);
  BindText(AQuery, 'document', ASupplier.Document);
  BindText(AQuery, 'email', ASupplier.Email);
  BindText(AQuery, 'phone', ASupplier.Phone);
  BindText(AQuery, 'contact_name', ASupplier.ContactName);
  BindText(AQuery, 'notes', ASupplier.Notes);
end;

function TSupplierRepository.Find(const ACompanyId, AEstablishmentId, AId: string; out ASupplier: TSupplier): Boolean;
var
  Q: TFDQuery;
begin
  Q := OpenRow(Table, ACompanyId, AEstablishmentId, AId);
  try
    Result := not Q.Eof;
    if Result then
      ASupplier := ReadSupplier(Q);
  finally
    Q.Free;
  end;
end;

function TSupplierRepository.List(const ACompanyId, AEstablishmentId: string;
  const AQuery: TListQuery): TListResult<TSupplier>;
var
  Q: TFDQuery;
begin
  Result.Items := nil;
  Q := OpenPage(Table, ACompanyId, AEstablishmentId, AQuery, Result.Total);
  try
    while not Q.Eof do
    begin
      Result.Items := Result.Items + [ReadSupplier(Q)];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TSupplierRepository.Insert(const ASupplier: TSupplier);
var
  Q: TFDQuery;
begin
  Q := NewInsert(Table, Fields);
  try
    BindScope(Q, Table, ASupplier.CompanyId, '');
    BindSupplier(Q, ASupplier);
    Execute(Q);
  finally
    Q.Free;
  end;
end;

function TSupplierRepository.Update(const ASupplier: TSupplier; const AExpectedVersion: Integer): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewUpdate(Table, Fields);
  try
    BindScope(Q, Table, ASupplier.CompanyId, '');
    BindSupplier(Q, ASupplier);
    Q.ParamByName('expected').AsInteger := AExpectedVersion;
    Execute(Q);
    Result := Q.RowsAffected = 1;
  finally
    Q.Free;
  end;
end;

function TSupplierRepository.Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
begin
  Result := DeleteRow(Table, ACompanyId, AEstablishmentId, AId);
end;

end.
