unit RhemAliceFood.Application.Catalog.GetMenuEntry;

// Caso de uso: leitura de item de cardápio.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.MenuEntry,
  RhemAliceFood.Application.Catalog.MenuEntryPorts;

type
  TGetMenuEntry = class(TMenuEntryUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const ARequestId, AOrigin: string): TMenuEntry;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TGetMenuEntry.Execute(const AToken, AEstablishmentId, AId: string; const ARequestId, AOrigin: string): TMenuEntry;
var
  Found: TMenuEntry;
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
