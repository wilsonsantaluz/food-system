unit RhemAliceFood.Application.Catalog.UpdateUnitOfMeasure;

// Caso de uso: alteração de unidade de medida com concorrência otimista; substitui todos os campos.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.UnitOfMeasure,
  RhemAliceFood.Application.Catalog.UnitOfMeasurePorts;

type
  TUpdateUnitOfMeasure = class(TUnitOfMeasureUseCase)
  public
    function Execute(const AToken, ACompanyId, AId: string; const AInput: TUnitOfMeasure;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TUnitOfMeasure;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TUpdateUnitOfMeasure.Execute(const AToken, ACompanyId, AId: string; const AInput: TUnitOfMeasure;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TUnitOfMeasure;
var
  Input, Previous, Saved: TUnitOfMeasure;
begin
  Input := AInput;
  RunCompany(AToken, ACompanyId, 'catalog.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      if not FRepository.Find(AContext.Scope.CompanyId, '', RecordId(AId), Previous) then
        raise ERecordNotFound.Create('not_found');
      if AExpectedVersion <> Previous.Version then
        raise ERecordConflict.Create('version_conflict');
      ValidateUnitOfMeasure(Input);
      Input.Id := Previous.Id;
      Input.CompanyId := Previous.CompanyId;
      if not FRepository.Update(Input, AExpectedVersion) then
        raise ERecordConflict.Create('version_conflict');
      Audit('units.update', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, '', Input.Id, Saved) then
        raise ERecordNotFound.Create('updated_row_not_readable');
    end);
  Result := Saved;
end;

end.
