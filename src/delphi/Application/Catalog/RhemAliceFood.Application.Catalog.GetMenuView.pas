unit RhemAliceFood.Application.Catalog.GetMenuView;

// Caso de uso: cardápio vigente da filial no canal e instante informados.

interface

uses
  RhemAliceFood.Application.Catalog.ViewPorts, RhemAliceFood.Domain.Catalog.Views;

type
  TGetMenuView = class(TCatalogViewUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AChannel, AAt,
      ARequestId, AOrigin: string): TArray<TMenuViewItem>;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Core.Formats;

function TGetMenuView.Execute(const AToken, AEstablishmentId, AChannel, AAt,
      ARequestId, AOrigin: string): TArray<TMenuViewItem>;
var
  At: string;
  Found: TArray<TMenuViewItem>;
begin
  if (AChannel <> 'salon') and (AChannel <> 'delivery') then
    raise EDomainValidation.Create('invalid_field:channel');
  At := TResourceValidator.NormalizeInstant(AAt);
  RunEstablishment(AToken, AEstablishmentId, 'menus.read', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      Found := FRepository.MenuView(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, AChannel, At);
    end);
  Result := Found;
end;

end.
