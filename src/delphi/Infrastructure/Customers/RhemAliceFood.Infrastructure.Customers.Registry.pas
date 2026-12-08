unit RhemAliceFood.Infrastructure.Customers.Registry;

// Persistência FireDAC do cadastro de clientes e endereços. Valores sempre por parâmetro; toda
// consulta filtra por company_id. A ordenação aceita só nomes já conferidos pelo caso de uso.

interface

uses
  FireDAC.Comp.Client, RhemAliceFood.Domain.Customers.Customer, RhemAliceFood.Domain.Customers.Registry;

type
  TCustomerRegistry = class(TInterfacedObject, ICustomerRegistry)
  private
    FConnection: TFDConnection;
    function NewQuery(const ASql: string): TFDQuery;
    function Count(const AWhere, ACompanyId: string; const AQuery: TRegistryQuery): Int64;
    function Page(const ASelect, AWhere, AOrder, ACompanyId: string; const AQuery: TRegistryQuery): TFDQuery;
    function Delete(const ATable, ACompanyId, AId: string): Boolean;
  public
    constructor Create(const AConnection: TFDConnection);
    function FindCustomer(const ACompanyId, AId: string; out ACustomer: TCustomer): Boolean;
    function ListCustomers(const ACompanyId: string; const AQuery: TRegistryQuery): TCustomerList;
    procedure InsertCustomer(const ACustomer: TCustomer);
    function UpdateCustomer(const ACustomer: TCustomer; const AExpectedVersion: Integer): Boolean;
    function DeleteCustomer(const ACompanyId, AId: string): Boolean;
    function FindAddress(const ACompanyId, AId: string; out AAddress: TCustomerAddress): Boolean;
    function ListAddresses(const ACompanyId: string; const AQuery: TRegistryQuery): TAddressList;
    procedure InsertAddress(const AAddress: TCustomerAddress);
    function UpdateAddress(const AAddress: TCustomerAddress; const AExpectedVersion: Integer): Boolean;
    function DeleteAddress(const ACompanyId, AId: string): Boolean;
  end;

implementation

uses
  System.SysUtils, System.StrUtils, Data.DB, FireDAC.Stan.Param, FireDAC.Stan.Error,
  RhemAliceFood.Application.Core.Errors, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Infrastructure.Core.Database;

const
  CustomerColumns = 'id,company_id,name,phone,phone2,document,email,note,credit_limit_cents,' +
    'active,version,created_at,updated_at';
  AddressColumns = 'id,company_id,customer_id,zip_code,street,number,complement,district,city,state,' +
    'reference,is_primary,active,version,created_at,updated_at';
  ScopeFilter = ' WHERE company_id=:company AND (CAST(:active AS INTEGER)=-1 OR active=:active)';

// Busca literal, sem curingas.
function Contains(const AColumn: string): string;
begin
  Result := 'POSITION(LOWER(CAST(:q AS VARCHAR(200))) IN LOWER(COALESCE(' + AColumn + ','''')))>0';
end;

function OrderOf(const AQuery: TRegistryQuery; const ADefault: string): string;
begin
  if AQuery.SortField = '' then
    Exit(ADefault);
  Result := AQuery.SortField;
  if not MatchStr(Result, ['active', 'credit_limit_cents', 'is_primary']) then
    Result := 'LOWER(' + Result + ')';
  if AQuery.SortDescending then
    Result := Result + ' DESC';
  Result := Result + ', ' + ADefault;
end;

// Texto vazio é gravado como NULL.
procedure BindText(const AQuery: TFDQuery; const AName, AValue: string);
var
  Param: TFDParam;
begin
  Param := AQuery.ParamByName(AName);
  Param.DataType := ftWideString;
  if AValue = '' then
    Param.Clear
  else
    Param.AsWideString := AValue;
end;

procedure Execute(const AQuery: TFDQuery);
begin
  try
    AQuery.ExecSQL;
  except
    on E: EFDDBEngineException do
    begin
      if IsDuplicateKey(E) then
        raise ERecordDuplicate.Create('duplicate_record');
      if E.Kind = ekFKViolated then
        raise EDomainValidation.Create('invalid_reference');
      raise;
    end;
  end;
end;

function ReadCustomer(const AQuery: TFDQuery): TCustomer;
begin
  Result.Id := AQuery.FieldByName('id').AsString;
  Result.CompanyId := AQuery.FieldByName('company_id').AsString;
  Result.Name := AQuery.FieldByName('name').AsString;
  Result.Phone := AQuery.FieldByName('phone').AsString;
  Result.Phone2 := AQuery.FieldByName('phone2').AsString;
  Result.Document := AQuery.FieldByName('document').AsString;
  Result.Email := AQuery.FieldByName('email').AsString;
  Result.Note := AQuery.FieldByName('note').AsString;
  Result.CreditLimitCents := AQuery.FieldByName('credit_limit_cents').AsLargeInt;
  Result.Active := AQuery.FieldByName('active').AsInteger = 1;
  Result.Version := AQuery.FieldByName('version').AsInteger;
  Result.CreatedAt := AQuery.FieldByName('created_at').AsString;
  Result.UpdatedAt := AQuery.FieldByName('updated_at').AsString;
end;

function ReadAddress(const AQuery: TFDQuery): TCustomerAddress;
begin
  Result.Id := AQuery.FieldByName('id').AsString;
  Result.CompanyId := AQuery.FieldByName('company_id').AsString;
  Result.CustomerId := AQuery.FieldByName('customer_id').AsString;
  Result.ZipCode := AQuery.FieldByName('zip_code').AsString;
  Result.Street := AQuery.FieldByName('street').AsString;
  Result.Number := AQuery.FieldByName('number').AsString;
  Result.Complement := AQuery.FieldByName('complement').AsString;
  Result.District := AQuery.FieldByName('district').AsString;
  Result.City := AQuery.FieldByName('city').AsString;
  Result.State := AQuery.FieldByName('state').AsString;
  Result.Reference := AQuery.FieldByName('reference').AsString;
  Result.IsPrimary := AQuery.FieldByName('is_primary').AsInteger = 1;
  Result.Active := AQuery.FieldByName('active').AsInteger = 1;
  Result.Version := AQuery.FieldByName('version').AsInteger;
  Result.CreatedAt := AQuery.FieldByName('created_at').AsString;
  Result.UpdatedAt := AQuery.FieldByName('updated_at').AsString;
end;

procedure BindCustomer(const AQuery: TFDQuery; const ACustomer: TCustomer);
begin
  AQuery.ParamByName('id').AsString := ACustomer.Id;
  AQuery.ParamByName('company').AsString := ACustomer.CompanyId;
  BindText(AQuery, 'name', ACustomer.Name);
  BindText(AQuery, 'phone', ACustomer.Phone);
  BindText(AQuery, 'phone2', ACustomer.Phone2);
  BindText(AQuery, 'document', ACustomer.Document);
  BindText(AQuery, 'email', ACustomer.Email);
  BindText(AQuery, 'note', ACustomer.Note);
  AQuery.ParamByName('credit_limit').AsLargeInt := ACustomer.CreditLimitCents;
  AQuery.ParamByName('active').AsInteger := Ord(ACustomer.Active);
end;

procedure BindAddress(const AQuery: TFDQuery; const AAddress: TCustomerAddress);
begin
  AQuery.ParamByName('id').AsString := AAddress.Id;
  AQuery.ParamByName('company').AsString := AAddress.CompanyId;
  BindText(AQuery, 'customer_id', AAddress.CustomerId);
  BindText(AQuery, 'zip_code', AAddress.ZipCode);
  BindText(AQuery, 'street', AAddress.Street);
  BindText(AQuery, 'number', AAddress.Number);
  BindText(AQuery, 'complement', AAddress.Complement);
  BindText(AQuery, 'district', AAddress.District);
  BindText(AQuery, 'city', AAddress.City);
  BindText(AQuery, 'state', AAddress.State);
  BindText(AQuery, 'reference', AAddress.Reference);
  AQuery.ParamByName('is_primary').AsInteger := Ord(AAddress.IsPrimary);
  AQuery.ParamByName('active').AsInteger := Ord(AAddress.Active);
end;

constructor TCustomerRegistry.Create(const AConnection: TFDConnection);
begin
  inherited Create;
  FConnection := AConnection;
end;

function TCustomerRegistry.NewQuery(const ASql: string): TFDQuery;
begin
  if not FConnection.InTransaction then
    raise EInvalidOpException.Create('records_require_transaction');
  Result := TFDQuery.Create(nil);
  Result.Connection := FConnection;
  Result.SQL.Text := ASql;
end;

procedure BindQuery(const ATarget: TFDQuery; const ACompanyId: string; const AQuery: TRegistryQuery);
begin
  ATarget.ParamByName('company').AsString := ACompanyId;
  ATarget.ParamByName('active').AsInteger := AQuery.Active;
  ATarget.ParamByName('q').AsWideString := AQuery.Search;
  if AQuery.Filter <> '' then
    ATarget.ParamByName('filter').AsWideString := AQuery.Filter;
end;

function TCustomerRegistry.Count(const AWhere, ACompanyId: string; const AQuery: TRegistryQuery): Int64;
var
  Q: TFDQuery;
begin
  Q := NewQuery('SELECT count(*) AS total' + AWhere);
  try
    BindQuery(Q, ACompanyId, AQuery);
    Q.Open;
    Result := Q.FieldByName('total').AsLargeInt;
  finally
    Q.Free;
  end;
end;

function TCustomerRegistry.Page(const ASelect, AWhere, AOrder, ACompanyId: string;
  const AQuery: TRegistryQuery): TFDQuery;
begin
  Result := NewQuery('SELECT ' + ASelect + AWhere + ' ORDER BY ' + OrderOf(AQuery, AOrder) +
    ', id OFFSET :offset ROWS FETCH NEXT :size ROWS ONLY');
  try
    BindQuery(Result, ACompanyId, AQuery);
    Result.ParamByName('size').AsInteger := AQuery.PageSize;
    Result.ParamByName('offset').AsLargeInt := Int64(AQuery.Page - 1) * AQuery.PageSize;
    Result.Open;
  except
    Result.Free;
    raise;
  end;
end;

function TCustomerRegistry.Delete(const ATable, ACompanyId, AId: string): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewQuery('DELETE FROM ' + ATable + ' WHERE id=:id AND company_id=:company');
  try
    Q.ParamByName('id').AsString := AId;
    Q.ParamByName('company').AsString := ACompanyId;
    try
      Q.ExecSQL;
    except
      on E: EFDDBEngineException do
      begin
        // Dependência de negócio/histórico: 409, nunca cascata.
        if E.Kind = ekFKViolated then
          raise ERecordInUse.Create('record_in_use');
        raise;
      end;
    end;
    Result := Q.RowsAffected = 1;
  finally
    Q.Free;
  end;
end;

function TCustomerRegistry.FindCustomer(const ACompanyId, AId: string; out ACustomer: TCustomer): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewQuery('SELECT ' + CustomerColumns + ' FROM customers WHERE id=:id AND company_id=:company');
  try
    Q.ParamByName('id').AsString := AId;
    Q.ParamByName('company').AsString := ACompanyId;
    Q.Open;
    Result := not Q.Eof;
    if Result then
      ACustomer := ReadCustomer(Q);
  finally
    Q.Free;
  end;
end;

function TCustomerRegistry.ListCustomers(const ACompanyId: string; const AQuery: TRegistryQuery): TCustomerList;
var
  Q: TFDQuery;
  Where: string;
begin
  Where := ' FROM customers' + ScopeFilter + ' AND (CAST(:q AS VARCHAR(200))='''' OR ' + Contains('name') +
    ' OR ' + Contains('phone') + ' OR ' + Contains('phone2') + ' OR ' + Contains('document') + ')';
  if AQuery.Filter <> '' then
    Where := Where + ' AND document=:filter';
  Result.Items := nil;
  Result.Total := Count(Where, ACompanyId, AQuery);
  Q := Page(CustomerColumns, Where, 'name', ACompanyId, AQuery);
  try
    while not Q.Eof do
    begin
      Result.Items := Result.Items + [ReadCustomer(Q)];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TCustomerRegistry.InsertCustomer(const ACustomer: TCustomer);
var
  Q: TFDQuery;
begin
  Q := NewQuery('INSERT INTO customers(id,company_id,name,phone,phone2,document,email,note,credit_limit_cents,' +
    'active,version) VALUES (:id,:company,:name,:phone,:phone2,:document,:email,:note,:credit_limit,:active,1)');
  try
    BindCustomer(Q, ACustomer);
    Execute(Q);
  finally
    Q.Free;
  end;
end;

function TCustomerRegistry.UpdateCustomer(const ACustomer: TCustomer; const AExpectedVersion: Integer): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewQuery('UPDATE customers SET name=:name,phone=:phone,phone2=:phone2,document=:document,email=:email,' +
    'note=:note,credit_limit_cents=:credit_limit,active=:active,version=version+1,updated_at=utc_now() ' +
    'WHERE id=:id AND company_id=:company AND version=:expected');
  try
    BindCustomer(Q, ACustomer);
    Q.ParamByName('expected').AsInteger := AExpectedVersion;
    Execute(Q);
    Result := Q.RowsAffected = 1;
  finally
    Q.Free;
  end;
end;

function TCustomerRegistry.DeleteCustomer(const ACompanyId, AId: string): Boolean;
begin
  Result := Delete('customers', ACompanyId, AId);
end;

function TCustomerRegistry.FindAddress(const ACompanyId, AId: string; out AAddress: TCustomerAddress): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewQuery('SELECT ' + AddressColumns + ' FROM customer_addresses WHERE id=:id AND company_id=:company');
  try
    Q.ParamByName('id').AsString := AId;
    Q.ParamByName('company').AsString := ACompanyId;
    Q.Open;
    Result := not Q.Eof;
    if Result then
      AAddress := ReadAddress(Q);
  finally
    Q.Free;
  end;
end;

function TCustomerRegistry.ListAddresses(const ACompanyId: string; const AQuery: TRegistryQuery): TAddressList;
var
  Q: TFDQuery;
  Where: string;
begin
  Where := ' FROM customer_addresses' + ScopeFilter + ' AND (CAST(:q AS VARCHAR(200))='''' OR ' +
    Contains('street') + ')';
  if AQuery.Filter <> '' then
    Where := Where + ' AND customer_id=:filter';
  Result.Items := nil;
  Result.Total := Count(Where, ACompanyId, AQuery);
  Q := Page(AddressColumns, Where, 'customer_id, is_primary DESC, street', ACompanyId, AQuery);
  try
    while not Q.Eof do
    begin
      Result.Items := Result.Items + [ReadAddress(Q)];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TCustomerRegistry.InsertAddress(const AAddress: TCustomerAddress);
var
  Q: TFDQuery;
begin
  Q := NewQuery('INSERT INTO customer_addresses(id,company_id,customer_id,zip_code,street,number,complement,' +
    'district,city,state,reference,is_primary,active,version) VALUES (:id,:company,:customer_id,:zip_code,' +
    ':street,:number,:complement,:district,:city,:state,:reference,:is_primary,:active,1)');
  try
    BindAddress(Q, AAddress);
    Execute(Q);
  finally
    Q.Free;
  end;
end;

function TCustomerRegistry.UpdateAddress(const AAddress: TCustomerAddress;
  const AExpectedVersion: Integer): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewQuery('UPDATE customer_addresses SET customer_id=:customer_id,zip_code=:zip_code,street=:street,' +
    'number=:number,complement=:complement,district=:district,city=:city,state=:state,reference=:reference,' +
    'is_primary=:is_primary,active=:active,version=version+1,updated_at=utc_now() ' +
    'WHERE id=:id AND company_id=:company AND version=:expected');
  try
    BindAddress(Q, AAddress);
    Q.ParamByName('expected').AsInteger := AExpectedVersion;
    Execute(Q);
    Result := Q.RowsAffected = 1;
  finally
    Q.Free;
  end;
end;

function TCustomerRegistry.DeleteAddress(const ACompanyId, AId: string): Boolean;
begin
  Result := Delete('customer_addresses', ACompanyId, AId);
end;

end.
