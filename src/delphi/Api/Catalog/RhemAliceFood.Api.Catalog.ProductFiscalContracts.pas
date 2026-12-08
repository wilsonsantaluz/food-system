unit RhemAliceFood.Api.Catalog.ProductFiscalContracts;

// Formato de transporte de dados fiscais do produto.

interface

uses
  System.JSON, RhemAliceFood.Domain.Catalog.ProductFiscal;

// ARequireActive: alteração (PUT).
function ParseProductFiscal(const ABody: TJSONObject; const ARequireActive: Boolean): TProductFiscal;
function ProductFiscalResponse(const AProductFiscal: TProductFiscal): TJSONObject;

implementation

uses
  RhemAliceFood.Api.Core.Resources;

function ParseProductFiscal(const ABody: TJSONObject; const ARequireActive: Boolean): TProductFiscal;
var
  Reader: TBodyReader;
begin
  Result := Default(TProductFiscal);
  Reader := TBodyReader.Create(ABody, ['product_id', 'tax_profile_id', 'ncm', 'cest', 'cfop', 'origin',
    'icms_cst', 'pis_cst', 'cofins_cst', 'ibs_cbs_cst', 'ibs_cbs_class', 'service_fee_exempt']);
  Result.Active := Reader.Active(ARequireActive);
  Result.ProductId := Reader.Reference('product_id', True);
  Result.TaxProfileId := Reader.Reference('tax_profile_id', False);
  Result.Ncm := Reader.Text('ncm', False);
  Result.Cest := Reader.Text('cest', False);
  Result.Cfop := Reader.Text('cfop', False);
  Result.Origin := Reader.Choice('origin', False);
  Result.IcmsCst := Reader.Text('icms_cst', False);
  Result.PisCst := Reader.Text('pis_cst', False);
  Result.CofinsCst := Reader.Text('cofins_cst', False);
  Result.IbsCbsCst := Reader.Text('ibs_cbs_cst', False);
  Result.IbsCbsClass := Reader.Text('ibs_cbs_class', False);
  Result.ServiceFeeExempt := Reader.Flag('service_fee_exempt', False, False);
end;

function ProductFiscalResponse(const AProductFiscal: TProductFiscal): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', AProductFiscal.Id);
  Result.AddPair('company_id', AProductFiscal.CompanyId);
  AddText(Result, 'product_id', AProductFiscal.ProductId);
  AddText(Result, 'tax_profile_id', AProductFiscal.TaxProfileId);
  AddText(Result, 'ncm', AProductFiscal.Ncm);
  AddText(Result, 'cest', AProductFiscal.Cest);
  AddText(Result, 'cfop', AProductFiscal.Cfop);
  AddText(Result, 'origin', AProductFiscal.Origin);
  AddText(Result, 'icms_cst', AProductFiscal.IcmsCst);
  AddText(Result, 'pis_cst', AProductFiscal.PisCst);
  AddText(Result, 'cofins_cst', AProductFiscal.CofinsCst);
  AddText(Result, 'ibs_cbs_cst', AProductFiscal.IbsCbsCst);
  AddText(Result, 'ibs_cbs_class', AProductFiscal.IbsCbsClass);
  AddFlag(Result, 'service_fee_exempt', AProductFiscal.ServiceFeeExempt);
  AddStamp(Result, AProductFiscal.Active, AProductFiscal.Version, AProductFiscal.CreatedAt, AProductFiscal.UpdatedAt);
end;

end.
