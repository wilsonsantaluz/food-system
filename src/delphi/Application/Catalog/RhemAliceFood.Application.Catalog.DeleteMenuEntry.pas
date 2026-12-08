unit RhemAliceFood.Application.Catalog.DeleteMenuEntry;

// Caso de uso: exclusão definitiva de item de cardápio.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.MenuEntry,
  RhemAliceFood.Application.Catalog.MenuEntryPorts;

type
  TDeleteMenuEntry = class(TMenuEntryUseCase)
  public
    procedure Execute(const AToken, AEstablishmentId, AId: string; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string);
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

procedure TDeleteMenuEntry.Execute(const AToken, AEstablishmentId, AId: string; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string);
begin
  RunEstablishment(AToken, AEstablishmentId, 'menus.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    var
      Current: TMenuEntry;
    begin
      if not FRepository.Find(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, RecordId(AId), Current) then
        raise ERecordNotFound.Create('not_found');
      if (AExpectedVersion > 0) and (AExpectedVersion <> Current.Version) then
        raise ERecordConflict.Create('version_conflict');
      if not FRepository.Delete(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, Current.Id) then
        raise ERecordNotFound.Create('not_found');
      Audit('menu-items.delete', Current.Id, AContext);
    end);
end;

end.
