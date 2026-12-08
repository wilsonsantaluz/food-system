unit RhemAliceFood.Domain.Catalog.ProductFiscal;

// Dados fiscais do produto. Texto vazio = não informado.

interface

type
  TProductFiscal = record
    Id, CompanyId, ProductId, TaxProfileId, Ncm, Cest, Cfop, Origin, IcmsCst, PisCst, CofinsCst, IbsCbsCst,
    IbsCbsClass: string;
    ServiceFeeExempt: Boolean;
    Active: Boolean;
    Version: Integer;
    CreatedAt, UpdatedAt: string;
  end;

// EDomainValidation com o código do campo quando inválido.
procedure ValidateProductFiscal(const AProductFiscal: TProductFiscal);

implementation

uses
  RhemAliceFood.Domain.Core.Validation;

procedure ValidateProductFiscal(const AProductFiscal: TProductFiscal);
begin
  CheckReference(AProductFiscal.ProductId, 'product_id', True);
  CheckReference(AProductFiscal.TaxProfileId, 'tax_profile_id', False);
  CheckDigits(AProductFiscal.Ncm, 'ncm', False, 8, 8);
  CheckDigits(AProductFiscal.Cest, 'cest', False, 7, 7);
  CheckDigits(AProductFiscal.Cfop, 'cfop', False, 4, 4);
  CheckChoice(AProductFiscal.Origin, 'origin', False, ['0', '1', '2', '3', '4', '5', '6', '7', '8']);
  CheckDigits(AProductFiscal.IcmsCst, 'icms_cst', False, 2, 3);
  CheckDigits(AProductFiscal.PisCst, 'pis_cst', False, 2, 2);
  CheckDigits(AProductFiscal.CofinsCst, 'cofins_cst', False, 2, 2);
  CheckDigits(AProductFiscal.IbsCbsCst, 'ibs_cbs_cst', False, 3, 3);
  CheckDigits(AProductFiscal.IbsCbsClass, 'ibs_cbs_class', False, 6, 6);
end;

end.
