unit RhemAliceFood.Application.SelfService.GetTabletProductImage;

// Só a imagem exibida de um produto do cardápio vigente (senão 404). Fase 9.4: ETag pelo SHA-256 do
// arquivo; com If-None-Match igual, ANotModified (304) sem ler o arquivo. A credencial e o cardápio
// são conferidos antes, inclusive para o 304.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.SelfService.TerminalRules,
  RhemAliceFood.Application.SelfService.Ports, RhemAliceFood.Application.SelfService.UseCase;

type
  TGetTabletProductImage = class(TTableTerminalUseCase)
  public
    function Execute(const ASecret, AImageId, AIfNoneMatch, ARequestId, AOrigin: string;
      out AMediaType, AETag: string; out ANotModified: Boolean): TBytes;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.Hash, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

function TGetTabletProductImage.Execute(const ASecret, AImageId, AIfNoneMatch, ARequestId, AOrigin: string;
  out AMediaType, AETag: string; out ANotModified: Boolean): TBytes;
var
  Scope: TRecordScope;
  Item: TMenuViewItem;
  Image: TProductImage;
  Found: Boolean;
begin
  if FImages = nil then
    raise ENotSupportedException.Create('tablet_images_not_configured');
  Scope := BeginTablet(ASecret);
  try
    Found := False;
    if IsCanonicalId(LowerCase(AImageId)) then
      for Item in SalonMenu(Scope, UtcNowText) do
        if Item.ImageId = LowerCase(AImageId) then
        begin
          Found := True;
          Break;
        end;
    if not Found or not FCatalog.FindImage(Scope.CompanyId, LowerCase(AImageId), Image) then
      raise ERecordNotFound.Create('not_found');
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
  AMediaType := Image.MediaType;
  AETag := '"' + Image.Sha256 + '"';
  ANotModified := TTerminalRules.ETagMatches(AIfNoneMatch, AETag);
  if ANotModified then
    Result := nil
  else
    Result := FImages.Load(Image.Id);
end;

end.
