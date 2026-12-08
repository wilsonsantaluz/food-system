unit RhemAliceFood.Domain.Catalog.TaxProfile;

// Perfil tributário. Texto vazio = não informado.

interface

type
  TTaxProfile = record
    Id, CompanyId, Name, Ncm, Cest, Cfop, Origin, IcmsCst, PisCst, CofinsCst, IbsCbsCst, IbsCbsClass: string;
    IcmsRateBps: Integer;
    PisRateBps: Integer;
    CofinsRateBps: Integer;
    IsDefault: Boolean;
    Active: Boolean;
    Version: Integer;
    CreatedAt, UpdatedAt: string;
  end;

// EDomainValidation com o código do campo quando inválido.
procedure ValidateTaxProfile(const ATaxProfile: TTaxProfile);

implementation

uses
  RhemAliceFood.Domain.Core.Validation;

procedure ValidateTaxProfile(const ATaxProfile: TTaxProfile);
begin
  CheckText(ATaxProfile.Name, 'name', True, 80);
  CheckDigits(ATaxProfile.Ncm, 'ncm', False, 8, 8);
  CheckDigits(ATaxProfile.Cest, 'cest', False, 7, 7);
  CheckDigits(ATaxProfile.Cfop, 'cfop', True, 4, 4);
  CheckChoice(ATaxProfile.Origin, 'origin', False, ['0', '1', '2', '3', '4', '5', '6', '7', '8']);
  CheckChoice(ATaxProfile.IcmsCst, 'icms_cst', True, ['00', '20', '40', '41', '60', '102', '103', '300', '400',
    '500', '900']);
  CheckRange(ATaxProfile.IcmsRateBps, 'icms_rate_bps', 0, 10000);
  CheckChoice(ATaxProfile.PisCst, 'pis_cst', False, ['01', '04', '06', '07', '08', '09', '49', '99']);
  CheckRange(ATaxProfile.PisRateBps, 'pis_rate_bps', 0, 10000);
  CheckChoice(ATaxProfile.CofinsCst, 'cofins_cst', False, ['01', '04', '06', '07', '08', '09', '49', '99']);
  CheckRange(ATaxProfile.CofinsRateBps, 'cofins_rate_bps', 0, 10000);
  CheckDigits(ATaxProfile.IbsCbsCst, 'ibs_cbs_cst', False, 3, 3);
  CheckDigits(ATaxProfile.IbsCbsClass, 'ibs_cbs_class', False, 6, 6);
end;

end.
