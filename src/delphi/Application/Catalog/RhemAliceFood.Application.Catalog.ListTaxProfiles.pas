unit RhemAliceFood.Application.Catalog.ListTaxProfiles;

// Caso de uso: listagem de perfil tributário.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.TaxProfile,
  RhemAliceFood.Application.Catalog.TaxProfilePorts;

type
  TListTaxProfiles = class(TTaxProfileUseCase)
  public
    function Execute(const AToken, ACompanyId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TTaxProfile>;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access;

function TListTaxProfiles.Execute(const AToken, ACompanyId: string; const AQuery: TListQuery;
      const ARequestId, AOrigin: string): TListResult<TTaxProfile>;
var
  Query: TListQuery;
  Found: TListResult<TTaxProfile>;
begin
  Query := AQuery;
  CheckQuery(AQuery, ['name', 'ncm', 'cest', 'cfop', 'origin', 'icms_cst', 'icms_rate_bps', 'pis_cst',
    'pis_rate_bps', 'cofins_cst', 'cofins_rate_bps', 'ibs_cbs_cst', 'ibs_cbs_class', 'is_default']);
  RunCompany(AToken, ACompanyId, 'catalog.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      Found := FRepository.List(AContext.Scope.CompanyId, '', Query);
    end);
  Result := Found;
end;

end.
