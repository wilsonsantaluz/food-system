unit RhemAliceFood.Application.Catalog.GetMenu;

// Caso de uso: leitura de cardápio.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.Menu,
  RhemAliceFood.Application.Catalog.MenuPorts;

type
  TGetMenu = class(TMenuUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const ARequestId, AOrigin: string): TMenu;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TGetMenu.Execute(const AToken, AEstablishmentId, AId: string; const ARequestId, AOrigin: string): TMenu;
var
  Found: TMenu;
begin
  RunEstablishment(AToken, AEstablishmentId, 'menus.read', True, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      // ID de outra empresa/filial responde como inexistente.
      if not FRepository.Find(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, RecordId(AId), Found) then
        raise ERecordNotFound.Create('not_found');
    end);
  Result := Found;
end;

end.
