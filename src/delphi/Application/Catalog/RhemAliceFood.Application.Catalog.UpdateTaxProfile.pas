unit RhemAliceFood.Application.Catalog.UpdateTaxProfile;

// Caso de uso: alteração de perfil tributário com concorrência otimista; substitui todos os campos.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.TaxProfile,
  RhemAliceFood.Application.Catalog.TaxProfilePorts;

type
  TUpdateTaxProfile = class(TTaxProfileUseCase)
  public
    function Execute(const AToken, ACompanyId, AId: string; const AInput: TTaxProfile;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TTaxProfile;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TUpdateTaxProfile.Execute(const AToken, ACompanyId, AId: string; const AInput: TTaxProfile;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TTaxProfile;
var
  Input, Previous, Saved: TTaxProfile;
begin
  Input := AInput;
  RunCompany(AToken, ACompanyId, 'catalog.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      if not FRepository.Find(AContext.Scope.CompanyId, '', RecordId(AId), Previous) then
        raise ERecordNotFound.Create('not_found');
      if AExpectedVersion <> Previous.Version then
        raise ERecordConflict.Create('version_conflict');
      ValidateTaxProfile(Input);
      Input.Id := Previous.Id;
      Input.CompanyId := Previous.CompanyId;
      if not FRepository.Update(Input, AExpectedVersion) then
        raise ERecordConflict.Create('version_conflict');
      Audit('tax-profiles.update', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, '', Input.Id, Saved) then
        raise ERecordNotFound.Create('updated_row_not_readable');
    end);
  Result := Saved;
end;

end.
