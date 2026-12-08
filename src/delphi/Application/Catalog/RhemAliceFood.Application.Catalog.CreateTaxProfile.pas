unit RhemAliceFood.Application.Catalog.CreateTaxProfile;

// Caso de uso: inclusão de perfil tributário.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.TaxProfile,
  RhemAliceFood.Application.Catalog.TaxProfilePorts;

type
  TCreateTaxProfile = class(TTaxProfileUseCase)
  public
    function Execute(const AToken, ACompanyId: string; const AInput: TTaxProfile;
      const ARequestId, AOrigin: string): TTaxProfile;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TCreateTaxProfile.Execute(const AToken, ACompanyId: string; const AInput: TTaxProfile;
      const ARequestId, AOrigin: string): TTaxProfile;
var
  Input, Saved: TTaxProfile;
begin
  Input := AInput;
  RunCompany(AToken, ACompanyId, 'catalog.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      ValidateTaxProfile(Input);
      Input.Id := NewId;
      Input.CompanyId := AContext.Scope.CompanyId;
      Input.Version := 1;
      FRepository.Insert(Input);
      Audit('tax-profiles.create', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, '', Input.Id, Saved) then
        raise ERecordNotFound.Create('created_row_not_readable');
    end);
  Result := Saved;
end;

end.
