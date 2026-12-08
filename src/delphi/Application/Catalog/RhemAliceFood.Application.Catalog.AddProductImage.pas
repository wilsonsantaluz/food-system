unit RhemAliceFood.Application.Catalog.AddProductImage;

// Caso de uso: inclusão de imagem de produto ativo, com limite por produto.

interface

uses
  System.SysUtils, RhemAliceFood.Application.Catalog.ViewPorts, RhemAliceFood.Domain.Catalog.Views;

type
  TAddProductImage = class(TCatalogViewUseCase)
  public
    function Execute(const AToken, ACompanyId, AProductId, AMediaType: string; const ABytes: TBytes;
      const ARequestId, AOrigin: string): TProductImage;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Access, System.Hash, RhemAliceFood.Application.Core.Errors,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Catalog.ImageRules;

function TAddProductImage.Execute(const AToken, ACompanyId, AProductId, AMediaType: string; const ABytes: TBytes;
      const ARequestId, AOrigin: string): TProductImage;
var
  Info: TImageInfo;
  Image: TProductImage;
  Content: TBytes;
  Saved: Boolean;
begin
  RequireImages;
  Info := InspectImage(ABytes, AMediaType);
  Image := Default(TProductImage);
  Content := ABytes;
  Saved := False;
  try
    RunCompany(AToken, ACompanyId, 'catalog.write', False, ARequestId, AOrigin,
      procedure(AContext: TAccessContext)
      var
        Active: Boolean;
        Hash: THashSHA2;
        Existing: Integer;
        ProductId, NewImageId: string;
      begin
        ProductId := RequireProduct(AContext.Scope.CompanyId, AProductId, Active);
        if not Active then
          raise EDomainValidation.Create('inactive_reference:product_id');
        Existing := Length(FRepository.ListImages(AContext.Scope.CompanyId, ProductId));
        if Existing >= MaxImagesPerProduct then
          raise EDomainValidation.Create('too_many_images');
        Image.Id := NewId;
        Image.ProductId := ProductId;
        Image.MediaType := Info.MediaType;
        Image.ByteSize := Length(Content);
        Image.Width := Info.Width;
        Image.Height := Info.Height;
        Hash := THashSHA2.Create;
        Hash.Update(Content);
        Image.Sha256 := LowerCase(Hash.HashAsString);
        Image.Position := Existing;
        // Arquivo gravado antes do registro; qualquer falha remove o arquivo.
        FImages.Save(Image.Id, Content);
        Saved := True;
        FRepository.InsertImage(AContext.Scope.CompanyId, Image);
        Audit('products.image_create', Image.Id, AContext);
        // ID em variável local: o parâmetro out limpa Image antes da chamada.
        NewImageId := Image.Id;
        if not FRepository.FindImage(AContext.Scope.CompanyId, NewImageId, Image) then
          raise ERecordNotFound.Create('created_row_not_readable');
      end);
  except
    if Saved then
      FImages.Delete(Image.Id);
    raise;
  end;
  Result := Image;
end;

end.
