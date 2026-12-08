unit RhemAliceFood.Application.Catalog.ListProductImages;

// Caso de uso: imagens de um produto.

interface

uses
  RhemAliceFood.Application.Catalog.ViewPorts, RhemAliceFood.Domain.Catalog.Views;

type
  TListProductImages = class(TCatalogViewUseCase)
  public
    function Execute(const AToken, ACompanyId, AProductId,
      ARequestId, AOrigin: string): TArray<TProductImage>;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access;

function TListProductImages.Execute(const AToken, ACompanyId, AProductId,
      ARequestId, AOrigin: string): TArray<TProductImage>;
var
  Found: TArray<TProductImage>;
begin
  RunCompany(AToken, ACompanyId, 'catalog.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    var
      Active: Boolean;
    begin
      Found := FRepository.ListImages(AContext.Scope.CompanyId,
        RequireProduct(AContext.Scope.CompanyId, AProductId, Active));
    end);
  Result := Found;
end;

end.
