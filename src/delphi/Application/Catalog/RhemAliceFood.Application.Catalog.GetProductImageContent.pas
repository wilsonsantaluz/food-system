unit RhemAliceFood.Application.Catalog.GetProductImageContent;

// Caso de uso: bytes de uma imagem de produto.

interface

uses
  System.SysUtils, RhemAliceFood.Application.Catalog.ViewPorts, RhemAliceFood.Domain.Catalog.Views;

type
  TGetProductImageContent = class(TCatalogViewUseCase)
  public
    function Execute(const AToken, ACompanyId, AId: string; out AImage: TProductImage;
      const ARequestId, AOrigin: string): TBytes;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TGetProductImageContent.Execute(const AToken, ACompanyId, AId: string; out AImage: TProductImage;
      const ARequestId, AOrigin: string): TBytes;
var
  Found: TProductImage;
begin
  RequireImages;
  RunCompany(AToken, ACompanyId, 'catalog.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      if not FRepository.FindImage(AContext.Scope.CompanyId, RecordId(AId), Found) then
        raise ERecordNotFound.Create('not_found');
    end);
  AImage := Found;
  Result := FImages.Load(Found.Id);
end;

end.
