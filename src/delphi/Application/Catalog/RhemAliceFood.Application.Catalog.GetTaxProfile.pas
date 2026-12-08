unit RhemAliceFood.Application.Catalog.GetTaxProfile;

// Caso de uso: leitura de perfil tributário.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.TaxProfile,
  RhemAliceFood.Application.Catalog.TaxProfilePorts;

type
  TGetTaxProfile = class(TTaxProfileUseCase)
  public
    function Execute(const AToken, ACompanyId, AId: string; const ARequestId, AOrigin: string): TTaxProfile;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TGetTaxProfile.Execute(const AToken, ACompanyId, AId: string; const ARequestId, AOrigin: string): TTaxProfile;
var
  Found: TTaxProfile;
begin
  RunCompany(AToken, ACompanyId, 'catalog.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      // ID de outra empresa/filial responde como inexistente.
      if not FRepository.Find(AContext.Scope.CompanyId, '', RecordId(AId), Found) then
        raise ERecordNotFound.Create('not_found');
    end);
  Result := Found;
end;

end.
