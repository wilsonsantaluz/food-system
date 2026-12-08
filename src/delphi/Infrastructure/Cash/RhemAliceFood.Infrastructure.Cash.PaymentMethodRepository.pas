unit RhemAliceFood.Infrastructure.Cash.PaymentMethodRepository;

// Persistência FireDAC de forma de pagamento. Sem commit.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Cash.PaymentMethod,
  RhemAliceFood.Application.Cash.PaymentMethodPorts, RhemAliceFood.Infrastructure.Core.ScopedTable;

type
  TPaymentMethodRepository = class(TScopedRepository, IPaymentMethodRepository)
  public
    function Find(const ACompanyId, AEstablishmentId, AId: string; out APaymentMethod: TPaymentMethod): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TPaymentMethod>;
    procedure Insert(const APaymentMethod: TPaymentMethod);
    function Update(const APaymentMethod: TPaymentMethod; const AExpectedVersion: Integer): Boolean;
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
  end;

implementation

uses
  System.SysUtils, FireDAC.Comp.Client, FireDAC.Stan.Param;

const
  Fields = 'code,description,fiscal_code,requires_reference,allows_change,on_account,position';

function Table: TScopedTable;
begin
  Result.Name := 'payment_methods';
  Result.Columns := Fields;
  Result.SearchColumns := 'description';
  Result.DefaultOrder := 'position, description';
  Result.NumericColumns := 'requires_reference,allows_change,on_account,position';
  Result.ByEstablishment := False;
end;

function ReadPaymentMethod(const AQuery: TFDQuery): TPaymentMethod;
begin
  Result.Id := AQuery.FieldByName('id').AsString;
  Result.CompanyId := AQuery.FieldByName('company_id').AsString;
  Result.Code := AQuery.FieldByName('code').AsString;
  Result.Description := AQuery.FieldByName('description').AsString;
  Result.FiscalCode := AQuery.FieldByName('fiscal_code').AsString;
  Result.RequiresReference := AQuery.FieldByName('requires_reference').AsInteger = 1;
  Result.AllowsChange := AQuery.FieldByName('allows_change').AsInteger = 1;
  Result.OnAccount := AQuery.FieldByName('on_account').AsInteger = 1;
  Result.Position := AQuery.FieldByName('position').AsInteger;
  Result.Active := AQuery.FieldByName('active').AsInteger = 1;
  Result.Version := AQuery.FieldByName('version').AsInteger;
  Result.CreatedAt := AQuery.FieldByName('created_at').AsString;
  Result.UpdatedAt := AQuery.FieldByName('updated_at').AsString;
end;

procedure BindPaymentMethod(const AQuery: TFDQuery; const APaymentMethod: TPaymentMethod);
begin
  AQuery.ParamByName('id').AsString := APaymentMethod.Id;
  AQuery.ParamByName('active').AsInteger := Ord(APaymentMethod.Active);
  BindText(AQuery, 'code', APaymentMethod.Code);
  BindText(AQuery, 'description', APaymentMethod.Description);
  BindText(AQuery, 'fiscal_code', APaymentMethod.FiscalCode);
  BindNumber(AQuery, 'requires_reference', Ord(APaymentMethod.RequiresReference));
  BindNumber(AQuery, 'allows_change', Ord(APaymentMethod.AllowsChange));
  BindNumber(AQuery, 'on_account', Ord(APaymentMethod.OnAccount));
  BindNumber(AQuery, 'position', APaymentMethod.Position);
end;

function TPaymentMethodRepository.Find(const ACompanyId, AEstablishmentId, AId: string; out APaymentMethod: TPaymentMethod): Boolean;
var
  Q: TFDQuery;
begin
  Q := OpenRow(Table, ACompanyId, AEstablishmentId, AId);
  try
    Result := not Q.Eof;
    if Result then
      APaymentMethod := ReadPaymentMethod(Q);
  finally
    Q.Free;
  end;
end;

function TPaymentMethodRepository.List(const ACompanyId, AEstablishmentId: string;
  const AQuery: TListQuery): TListResult<TPaymentMethod>;
var
  Q: TFDQuery;
begin
  Result.Items := nil;
  Q := OpenPage(Table, ACompanyId, AEstablishmentId, AQuery, Result.Total);
  try
    while not Q.Eof do
    begin
      Result.Items := Result.Items + [ReadPaymentMethod(Q)];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TPaymentMethodRepository.Insert(const APaymentMethod: TPaymentMethod);
var
  Q: TFDQuery;
begin
  Q := NewInsert(Table, Fields);
  try
    BindScope(Q, Table, APaymentMethod.CompanyId, '');
    BindPaymentMethod(Q, APaymentMethod);
    Execute(Q);
  finally
    Q.Free;
  end;
end;

function TPaymentMethodRepository.Update(const APaymentMethod: TPaymentMethod; const AExpectedVersion: Integer): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewUpdate(Table, Fields);
  try
    BindScope(Q, Table, APaymentMethod.CompanyId, '');
    BindPaymentMethod(Q, APaymentMethod);
    Q.ParamByName('expected').AsInteger := AExpectedVersion;
    Execute(Q);
    Result := Q.RowsAffected = 1;
  finally
    Q.Free;
  end;
end;

function TPaymentMethodRepository.Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
begin
  Result := DeleteRow(Table, ACompanyId, AEstablishmentId, AId);
end;

end.
