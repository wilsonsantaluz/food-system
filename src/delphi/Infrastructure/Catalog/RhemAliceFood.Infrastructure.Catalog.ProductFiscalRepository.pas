unit RhemAliceFood.Infrastructure.Catalog.ProductFiscalRepository;

// Persistência FireDAC de dados fiscais do produto. Sem commit.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.ProductFiscal,
  RhemAliceFood.Application.Catalog.ProductFiscalPorts, RhemAliceFood.Infrastructure.Core.ScopedTable;

type
  TProductFiscalRepository = class(TScopedRepository, IProductFiscalRepository)
  public
    function Find(const ACompanyId, AEstablishmentId, AId: string; out AProductFiscal: TProductFiscal): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TProductFiscal>;
    procedure Insert(const AProductFiscal: TProductFiscal);
    function Update(const AProductFiscal: TProductFiscal; const AExpectedVersion: Integer): Boolean;
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
    function ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
  end;

implementation

uses
  System.SysUtils, FireDAC.Comp.Client, FireDAC.Stan.Param;

const
  Fields = 'product_id,tax_profile_id,ncm,cest,cfop,origin,icms_cst,pis_cst,cofins_cst,ibs_cbs_cst,' +
    'ibs_cbs_class,service_fee_exempt';

function Table: TScopedTable;
begin
  Result.Name := 'product_fiscal';
  Result.Columns := Fields;
  Result.SearchColumns := '';
  Result.DefaultOrder := 'product_id';
  Result.NumericColumns := 'service_fee_exempt';
  Result.ByEstablishment := False;
end;

function ReadProductFiscal(const AQuery: TFDQuery): TProductFiscal;
begin
  Result.Id := AQuery.FieldByName('id').AsString;
  Result.CompanyId := AQuery.FieldByName('company_id').AsString;
  Result.ProductId := AQuery.FieldByName('product_id').AsString;
  Result.TaxProfileId := AQuery.FieldByName('tax_profile_id').AsString;
  Result.Ncm := AQuery.FieldByName('ncm').AsString;
  Result.Cest := AQuery.FieldByName('cest').AsString;
  Result.Cfop := AQuery.FieldByName('cfop').AsString;
  Result.Origin := AQuery.FieldByName('origin').AsString;
  Result.IcmsCst := AQuery.FieldByName('icms_cst').AsString;
  Result.PisCst := AQuery.FieldByName('pis_cst').AsString;
  Result.CofinsCst := AQuery.FieldByName('cofins_cst').AsString;
  Result.IbsCbsCst := AQuery.FieldByName('ibs_cbs_cst').AsString;
  Result.IbsCbsClass := AQuery.FieldByName('ibs_cbs_class').AsString;
  Result.ServiceFeeExempt := AQuery.FieldByName('service_fee_exempt').AsInteger = 1;
  Result.Active := AQuery.FieldByName('active').AsInteger = 1;
  Result.Version := AQuery.FieldByName('version').AsInteger;
  Result.CreatedAt := AQuery.FieldByName('created_at').AsString;
  Result.UpdatedAt := AQuery.FieldByName('updated_at').AsString;
end;

procedure BindProductFiscal(const AQuery: TFDQuery; const AProductFiscal: TProductFiscal);
begin
  AQuery.ParamByName('id').AsString := AProductFiscal.Id;
  AQuery.ParamByName('active').AsInteger := Ord(AProductFiscal.Active);
  BindText(AQuery, 'product_id', AProductFiscal.ProductId);
  BindText(AQuery, 'tax_profile_id', AProductFiscal.TaxProfileId);
  BindText(AQuery, 'ncm', AProductFiscal.Ncm);
  BindText(AQuery, 'cest', AProductFiscal.Cest);
  BindText(AQuery, 'cfop', AProductFiscal.Cfop);
  BindText(AQuery, 'origin', AProductFiscal.Origin);
  BindText(AQuery, 'icms_cst', AProductFiscal.IcmsCst);
  BindText(AQuery, 'pis_cst', AProductFiscal.PisCst);
  BindText(AQuery, 'cofins_cst', AProductFiscal.CofinsCst);
  BindText(AQuery, 'ibs_cbs_cst', AProductFiscal.IbsCbsCst);
  BindText(AQuery, 'ibs_cbs_class', AProductFiscal.IbsCbsClass);
  BindNumber(AQuery, 'service_fee_exempt', Ord(AProductFiscal.ServiceFeeExempt));
end;

function TProductFiscalRepository.Find(const ACompanyId, AEstablishmentId, AId: string; out AProductFiscal: TProductFiscal): Boolean;
var
  Q: TFDQuery;
begin
  Q := OpenRow(Table, ACompanyId, AEstablishmentId, AId);
  try
    Result := not Q.Eof;
    if Result then
      AProductFiscal := ReadProductFiscal(Q);
  finally
    Q.Free;
  end;
end;

function TProductFiscalRepository.List(const ACompanyId, AEstablishmentId: string;
  const AQuery: TListQuery): TListResult<TProductFiscal>;
var
  Q: TFDQuery;
begin
  Result.Items := nil;
  Q := OpenPage(Table, ACompanyId, AEstablishmentId, AQuery, Result.Total);
  try
    while not Q.Eof do
    begin
      Result.Items := Result.Items + [ReadProductFiscal(Q)];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TProductFiscalRepository.Insert(const AProductFiscal: TProductFiscal);
var
  Q: TFDQuery;
begin
  Q := NewInsert(Table, Fields);
  try
    BindScope(Q, Table, AProductFiscal.CompanyId, '');
    BindProductFiscal(Q, AProductFiscal);
    Execute(Q);
  finally
    Q.Free;
  end;
end;

function TProductFiscalRepository.Update(const AProductFiscal: TProductFiscal; const AExpectedVersion: Integer): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewUpdate(Table, Fields);
  try
    BindScope(Q, Table, AProductFiscal.CompanyId, '');
    BindProductFiscal(Q, AProductFiscal);
    Q.ParamByName('expected').AsInteger := AExpectedVersion;
    Execute(Q);
    Result := Q.RowsAffected = 1;
  finally
    Q.Free;
  end;
end;

function TProductFiscalRepository.Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
begin
  Result := DeleteRow(Table, ACompanyId, AEstablishmentId, AId);
end;

function TProductFiscalRepository.ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
begin
  if AField = 'product_id' then
    Exit(StateOf('products', False, ACompanyId, AEstablishmentId, AId));
  if AField = 'tax_profile_id' then
    Exit(StateOf('tax_profiles', False, ACompanyId, AEstablishmentId, AId));
  raise EArgumentException.Create('unknown_reference');
end;

end.
