unit RhemAliceFood.Infrastructure.Catalog.TaxProfileRepository;

// Persistência FireDAC de perfil tributário. Sem commit.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.TaxProfile,
  RhemAliceFood.Application.Catalog.TaxProfilePorts, RhemAliceFood.Infrastructure.Core.ScopedTable;

type
  TTaxProfileRepository = class(TScopedRepository, ITaxProfileRepository)
  public
    function Find(const ACompanyId, AEstablishmentId, AId: string; out ATaxProfile: TTaxProfile): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TTaxProfile>;
    procedure Insert(const ATaxProfile: TTaxProfile);
    function Update(const ATaxProfile: TTaxProfile; const AExpectedVersion: Integer): Boolean;
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
  end;

implementation

uses
  System.SysUtils, FireDAC.Comp.Client, FireDAC.Stan.Param;

const
  Fields = 'name,ncm,cest,cfop,origin,icms_cst,icms_rate_bps,pis_cst,pis_rate_bps,cofins_cst,' +
    'cofins_rate_bps,ibs_cbs_cst,ibs_cbs_class,is_default';

function Table: TScopedTable;
begin
  Result.Name := 'tax_profiles';
  Result.Columns := Fields;
  Result.SearchColumns := 'name';
  Result.DefaultOrder := 'name';
  Result.NumericColumns := 'icms_rate_bps,pis_rate_bps,cofins_rate_bps,is_default';
  Result.ByEstablishment := False;
end;

function ReadTaxProfile(const AQuery: TFDQuery): TTaxProfile;
begin
  Result.Id := AQuery.FieldByName('id').AsString;
  Result.CompanyId := AQuery.FieldByName('company_id').AsString;
  Result.Name := AQuery.FieldByName('name').AsString;
  Result.Ncm := AQuery.FieldByName('ncm').AsString;
  Result.Cest := AQuery.FieldByName('cest').AsString;
  Result.Cfop := AQuery.FieldByName('cfop').AsString;
  Result.Origin := AQuery.FieldByName('origin').AsString;
  Result.IcmsCst := AQuery.FieldByName('icms_cst').AsString;
  Result.IcmsRateBps := AQuery.FieldByName('icms_rate_bps').AsInteger;
  Result.PisCst := AQuery.FieldByName('pis_cst').AsString;
  Result.PisRateBps := AQuery.FieldByName('pis_rate_bps').AsInteger;
  Result.CofinsCst := AQuery.FieldByName('cofins_cst').AsString;
  Result.CofinsRateBps := AQuery.FieldByName('cofins_rate_bps').AsInteger;
  Result.IbsCbsCst := AQuery.FieldByName('ibs_cbs_cst').AsString;
  Result.IbsCbsClass := AQuery.FieldByName('ibs_cbs_class').AsString;
  Result.IsDefault := AQuery.FieldByName('is_default').AsInteger = 1;
  Result.Active := AQuery.FieldByName('active').AsInteger = 1;
  Result.Version := AQuery.FieldByName('version').AsInteger;
  Result.CreatedAt := AQuery.FieldByName('created_at').AsString;
  Result.UpdatedAt := AQuery.FieldByName('updated_at').AsString;
end;

procedure BindTaxProfile(const AQuery: TFDQuery; const ATaxProfile: TTaxProfile);
begin
  AQuery.ParamByName('id').AsString := ATaxProfile.Id;
  AQuery.ParamByName('active').AsInteger := Ord(ATaxProfile.Active);
  BindText(AQuery, 'name', ATaxProfile.Name);
  BindText(AQuery, 'ncm', ATaxProfile.Ncm);
  BindText(AQuery, 'cest', ATaxProfile.Cest);
  BindText(AQuery, 'cfop', ATaxProfile.Cfop);
  BindText(AQuery, 'origin', ATaxProfile.Origin);
  BindText(AQuery, 'icms_cst', ATaxProfile.IcmsCst);
  BindNumber(AQuery, 'icms_rate_bps', ATaxProfile.IcmsRateBps);
  BindText(AQuery, 'pis_cst', ATaxProfile.PisCst);
  BindNumber(AQuery, 'pis_rate_bps', ATaxProfile.PisRateBps);
  BindText(AQuery, 'cofins_cst', ATaxProfile.CofinsCst);
  BindNumber(AQuery, 'cofins_rate_bps', ATaxProfile.CofinsRateBps);
  BindText(AQuery, 'ibs_cbs_cst', ATaxProfile.IbsCbsCst);
  BindText(AQuery, 'ibs_cbs_class', ATaxProfile.IbsCbsClass);
  BindNumber(AQuery, 'is_default', Ord(ATaxProfile.IsDefault));
end;

function TTaxProfileRepository.Find(const ACompanyId, AEstablishmentId, AId: string; out ATaxProfile: TTaxProfile): Boolean;
var
  Q: TFDQuery;
begin
  Q := OpenRow(Table, ACompanyId, AEstablishmentId, AId);
  try
    Result := not Q.Eof;
    if Result then
      ATaxProfile := ReadTaxProfile(Q);
  finally
    Q.Free;
  end;
end;

function TTaxProfileRepository.List(const ACompanyId, AEstablishmentId: string;
  const AQuery: TListQuery): TListResult<TTaxProfile>;
var
  Q: TFDQuery;
begin
  Result.Items := nil;
  Q := OpenPage(Table, ACompanyId, AEstablishmentId, AQuery, Result.Total);
  try
    while not Q.Eof do
    begin
      Result.Items := Result.Items + [ReadTaxProfile(Q)];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TTaxProfileRepository.Insert(const ATaxProfile: TTaxProfile);
var
  Q: TFDQuery;
begin
  Q := NewInsert(Table, Fields);
  try
    BindScope(Q, Table, ATaxProfile.CompanyId, '');
    BindTaxProfile(Q, ATaxProfile);
    Execute(Q);
  finally
    Q.Free;
  end;
end;

function TTaxProfileRepository.Update(const ATaxProfile: TTaxProfile; const AExpectedVersion: Integer): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewUpdate(Table, Fields);
  try
    BindScope(Q, Table, ATaxProfile.CompanyId, '');
    BindTaxProfile(Q, ATaxProfile);
    Q.ParamByName('expected').AsInteger := AExpectedVersion;
    Execute(Q);
    Result := Q.RowsAffected = 1;
  finally
    Q.Free;
  end;
end;

function TTaxProfileRepository.Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
begin
  Result := DeleteRow(Table, ACompanyId, AEstablishmentId, AId);
end;

end.
