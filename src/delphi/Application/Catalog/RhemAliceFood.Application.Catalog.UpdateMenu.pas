unit RhemAliceFood.Application.Catalog.UpdateMenu;

// Caso de uso: alteração de cardápio com concorrência otimista; substitui todos os campos.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.Menu,
  RhemAliceFood.Application.Catalog.MenuPorts;

type
  TUpdateMenu = class(TMenuUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const AInput: TMenu;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TMenu;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TUpdateMenu.Execute(const AToken, AEstablishmentId, AId: string; const AInput: TMenu;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TMenu;
var
  Input, Previous, Saved: TMenu;
begin
  Input := AInput;
  RunEstablishment(AToken, AEstablishmentId, 'menus.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      if not FRepository.Find(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, RecordId(AId), Previous) then
        raise ERecordNotFound.Create('not_found');
      if AExpectedVersion <> Previous.Version then
        raise ERecordConflict.Create('version_conflict');
      ValidateMenu(Input);
      Input.Id := Previous.Id;
      Input.CompanyId := Previous.CompanyId;
      Input.EstablishmentId := Previous.EstablishmentId;
      if not FRepository.Update(Input, AExpectedVersion) then
        raise ERecordConflict.Create('version_conflict');
      Audit('menus.update', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, Input.EstablishmentId, Input.Id, Saved) then
        raise ERecordNotFound.Create('updated_row_not_readable');
    end);
  Result := Saved;
end;

end.
