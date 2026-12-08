unit RhemAliceFood.Api.Catalog.TaxProfileContracts;

// Formato de transporte de perfil tributário.

interface

uses
  System.JSON, RhemAliceFood.Domain.Catalog.TaxProfile;

// ARequireActive: alteração (PUT).
function ParseTaxProfile(const ABody: TJSONObject; const ARequireActive: Boolean): TTaxProfile;
function TaxProfileResponse(const ATaxProfile: TTaxProfile): TJSONObject;

implementation

uses
  RhemAliceFood.Api.Core.Resources;

function ParseTaxProfile(const ABody: TJSONObject; const ARequireActive: Boolean): TTaxProfile;
var
  Reader: TBodyReader;
begin
  Result := Default(TTaxProfile);
  Reader := TBodyReader.Create(ABody, ['name', 'ncm', 'cest', 'cfop', 'origin', 'icms_cst', 'icms_rate_bps',
    'pis_cst', 'pis_rate_bps', 'cofins_cst', 'cofins_rate_bps', 'ibs_cbs_cst', 'ibs_cbs_class', 'is_default']);
  Result.Active := Reader.Active(ARequireActive);
  Result.Name := Reader.Text('name', True);
  Result.Ncm := Reader.Text('ncm', False);
  Result.Cest := Reader.Text('cest', False);
  Result.Cfop := Reader.Text('cfop', True);
  Result.Origin := Reader.Choice('origin', False);
  Result.IcmsCst := Reader.Choice('icms_cst', True);
  Result.IcmsRateBps := Reader.Number('icms_rate_bps', False, 0);
  Result.PisCst := Reader.Choice('pis_cst', False);
  Result.PisRateBps := Reader.Number('pis_rate_bps', False, 0);
  Result.CofinsCst := Reader.Choice('cofins_cst', False);
  Result.CofinsRateBps := Reader.Number('cofins_rate_bps', False, 0);
  Result.IbsCbsCst := Reader.Text('ibs_cbs_cst', False);
  Result.IbsCbsClass := Reader.Text('ibs_cbs_class', False);
  Result.IsDefault := Reader.Flag('is_default', False, False);
end;

function TaxProfileResponse(const ATaxProfile: TTaxProfile): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', ATaxProfile.Id);
  Result.AddPair('company_id', ATaxProfile.CompanyId);
  AddText(Result, 'name', ATaxProfile.Name);
  AddText(Result, 'ncm', ATaxProfile.Ncm);
  AddText(Result, 'cest', ATaxProfile.Cest);
  AddText(Result, 'cfop', ATaxProfile.Cfop);
  AddText(Result, 'origin', ATaxProfile.Origin);
  AddText(Result, 'icms_cst', ATaxProfile.IcmsCst);
  AddNumber(Result, 'icms_rate_bps', ATaxProfile.IcmsRateBps);
  AddText(Result, 'pis_cst', ATaxProfile.PisCst);
  AddNumber(Result, 'pis_rate_bps', ATaxProfile.PisRateBps);
  AddText(Result, 'cofins_cst', ATaxProfile.CofinsCst);
  AddNumber(Result, 'cofins_rate_bps', ATaxProfile.CofinsRateBps);
  AddText(Result, 'ibs_cbs_cst', ATaxProfile.IbsCbsCst);
  AddText(Result, 'ibs_cbs_class', ATaxProfile.IbsCbsClass);
  AddFlag(Result, 'is_default', ATaxProfile.IsDefault);
  AddStamp(Result, ATaxProfile.Active, ATaxProfile.Version, ATaxProfile.CreatedAt, ATaxProfile.UpdatedAt);
end;

end.
