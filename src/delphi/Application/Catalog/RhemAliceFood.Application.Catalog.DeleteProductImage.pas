unit RhemAliceFood.Application.Catalog.DeleteProductImage;

// Caso de uso: exclusão de imagem de produto.

interface

uses
  RhemAliceFood.Application.Catalog.ViewPorts, RhemAliceFood.Domain.Catalog.Views;

type
  TDeleteProductImage = class(TCatalogViewUseCase)
  public
    procedure Execute(const AToken, ACompanyId, AId, ARequestId, AOrigin: string);
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

procedure TDeleteProductImage.Execute(const AToken, ACompanyId, AId, ARequestId, AOrigin: string);
var
  Image: TProductImage;
begin
  RequireImages;
  RunCompany(AToken, ACompanyId, 'catalog.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      if not FRepository.FindImage(AContext.Scope.CompanyId, RecordId(AId), Image) then
        raise ERecordNotFound.Create('not_found');
      FRepository.DeleteImage(AContext.Scope.CompanyId, Image.Id);
      Audit('products.image_delete', Image.Id, AContext);
    end);
  // Após o commit: falha ao apagar deixa só um arquivo órfão, registrado no log.
  FImages.Delete(Image.Id);
end;

end.
