unit RhemAliceFood.Application.Catalog.GetCatalogSummary;

// Caso de uso: contagens do catálogo da empresa.

interface

uses
  RhemAliceFood.Application.Catalog.ViewPorts, RhemAliceFood.Domain.Catalog.Views;

type
  TGetCatalogSummary = class(TCatalogViewUseCase)
  public
    function Execute(const AToken, ACompanyId, ARequestId, AOrigin: string): TCatalogSummary;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access;

function TGetCatalogSummary.Execute(const AToken, ACompanyId, ARequestId, AOrigin: string): TCatalogSummary;
var
  Found: TCatalogSummary;
begin
  RunCompany(AToken, ACompanyId, 'catalog.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      Found := FRepository.Summary(AContext.Scope.CompanyId);
    end);
  Result := Found;
end;

end.
