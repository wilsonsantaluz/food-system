unit RhemAliceFood.Application.Production.UpdateSectorCategory;

// Caso de uso: alteração de categoria do setor com concorrência otimista; substitui todos os campos.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Production.SectorCategory,
  RhemAliceFood.Application.Production.SectorCategoryPorts;

type
  TUpdateSectorCategory = class(TSectorCategoryUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId: string; const AInput: TSectorCategory;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TSectorCategory;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TUpdateSectorCategory.Execute(const AToken, AEstablishmentId, AId: string; const AInput: TSectorCategory;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TSectorCategory;
var
  Input, Previous, Saved: TSectorCategory;
begin
  Input := AInput;
  RunEstablishment(AToken, AEstablishmentId, 'production_sectors.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      if not FRepository.Find(AContext.Scope.CompanyId, AContext.Scope.EstablishmentId, RecordId(AId), Previous) then
        raise ERecordNotFound.Create('not_found');
      if AExpectedVersion <> Previous.Version then
        raise ERecordConflict.Create('version_conflict');
      ValidateSectorCategory(Input);
      Input.Id := Previous.Id;
      Input.CompanyId := Previous.CompanyId;
      Input.EstablishmentId := Previous.EstablishmentId;
      CheckReferences(Input, Previous, False);
      if not FRepository.Update(Input, AExpectedVersion) then
        raise ERecordConflict.Create('version_conflict');
      Audit('sector-categories.update', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, Input.EstablishmentId, Input.Id, Saved) then
        raise ERecordNotFound.Create('updated_row_not_readable');
    end);
  Result := Saved;
end;

end.
