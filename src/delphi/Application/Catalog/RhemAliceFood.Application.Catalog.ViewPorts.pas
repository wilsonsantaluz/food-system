unit RhemAliceFood.Application.Catalog.ViewPorts;

// Base dos casos de uso de resumo, cardápio e imagens.

interface

uses
  RhemAliceFood.Application.Core.ScopedUseCase, RhemAliceFood.Domain.Catalog.Views;

type
  TCatalogViewUseCase = class(TScopedUseCase<ICatalogViews>)
  protected
    FImages: IImageStore;
    // ERecordNotFound quando o produto não existe na empresa; devolve o ID normalizado.
    function RequireProduct(const ACompanyId, AProductId: string; out AActive: Boolean): string;
    procedure RequireImages;
  public
    // Só os casos de uso de imagem precisam do armazenamento.
    procedure UseImages(const AImages: IImageStore);
  end;

  TCatalogViewUseCaseClass = class of TCatalogViewUseCase;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Errors, RhemAliceFood.Domain.Core.Listing;

procedure TCatalogViewUseCase.UseImages(const AImages: IImageStore);
begin
  FImages := AImages;
end;

procedure TCatalogViewUseCase.RequireImages;
begin
  if FImages = nil then
    raise EInvalidOpException.Create('image_store_unavailable');
end;

function TCatalogViewUseCase.RequireProduct(const ACompanyId, AProductId: string; out AActive: Boolean): string;
var
  State: TReferenceState;
begin
  Result := RecordId(AProductId);
  State := FRepository.ProductState(ACompanyId, Result);
  if State = rfMissing then
    raise ERecordNotFound.Create('not_found');
  AActive := State = rfActive;
end;

end.
