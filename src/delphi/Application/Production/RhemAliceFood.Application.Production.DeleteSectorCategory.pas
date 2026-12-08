unit RhemAliceFood.Application.Production.DeleteSectorCategory;

// Caso de uso: exclusão definitiva de categoria do setor.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Production.SectorCategory,
  RhemAliceFood.Application.Production.SectorCategoryPorts;

type
  TDeleteSectorCategory = class(TSectorCategoryUseCase)
  public
    procedure Execute(const AToken, AEstablishmentId, AId: string; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string);
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

procedure TDeleteSectorCategory.Execute(const AToken, AEstablishmentId, AId: string; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string);
begin
  RunEstablishment(AToken, AEstablishmentId, 'production_sectors.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    var
      Current: TSectorCategory;
    begin
      if not FRepository.Find(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, RecordId(AId), Current) then
        raise ERecordNotFound.Create('not_found');
      if (AExpectedVersion > 0) and (AExpectedVersion <> Current.Version) then
        raise ERecordConflict.Create('version_conflict');
      if not FRepository.Delete(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, Current.Id) then
        raise ERecordNotFound.Create('not_found');
      Audit('sector-categories.delete', Current.Id, AContext);
    end);
end;

end.
