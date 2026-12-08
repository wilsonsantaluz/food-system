unit RhemAliceFood.Application.Catalog.UpdateMenuEntry;

// Caso de uso: alteração de item de cardápio com concorrência otimista; substitui todos os campos.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.MenuEntry,
  RhemAliceFood.Application.Catalog.MenuEntryPorts;

type
  TUpdateMenuEntry = class(TMenuEntryUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const AInput: TMenuEntry;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TMenuEntry;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TUpdateMenuEntry.Execute(const AToken, AEstablishmentId, AId: string; const AInput: TMenuEntry;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TMenuEntry;
var
  Input, Previous, Saved: TMenuEntry;
begin
  Input := AInput;
  RunEstablishment(AToken, AEstablishmentId, 'menus.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      if not FRepository.Find(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, RecordId(AId), Previous) then
        raise ERecordNotFound.Create('not_found');
      if AExpectedVersion <> Previous.Version then
        raise ERecordConflict.Create('version_conflict');
      ValidateMenuEntry(Input);
      Input.Id := Previous.Id;
      Input.CompanyId := Previous.CompanyId;
      Input.EstablishmentId := Previous.EstablishmentId;
      CheckReferences(Input, Previous, False);
      if not FRepository.Update(Input, AExpectedVersion) then
        raise ERecordConflict.Create('version_conflict');
      Audit('menu-items.update', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, Input.EstablishmentId, Input.Id, Saved) then
        raise ERecordNotFound.Create('updated_row_not_readable');
    end);
  Result := Saved;
end;

end.
