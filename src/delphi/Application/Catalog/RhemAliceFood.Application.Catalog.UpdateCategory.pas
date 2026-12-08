unit RhemAliceFood.Application.Catalog.UpdateCategory;

// Caso de uso: alteração de categoria com concorrência otimista; substitui todos os campos.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.Category,
  RhemAliceFood.Application.Catalog.CategoryPorts;

type
  TUpdateCategory = class(TCategoryUseCase)
  public
    function Execute(const AToken, ACompanyId, AId: string; const AInput: TCategory;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TCategory;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TUpdateCategory.Execute(const AToken, ACompanyId, AId: string; const AInput: TCategory;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TCategory;
var
  Input, Previous, Saved: TCategory;
begin
  Input := AInput;
  RunCompany(AToken, ACompanyId, 'catalog.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      if not FRepository.Find(AContext.Scope.CompanyId, '', RecordId(AId), Previous) then
        raise ERecordNotFound.Create('not_found');
      if AExpectedVersion <> Previous.Version then
        raise ERecordConflict.Create('version_conflict');
      ValidateCategory(Input);
      Input.Id := Previous.Id;
      Input.CompanyId := Previous.CompanyId;
      if not FRepository.Update(Input, AExpectedVersion) then
        raise ERecordConflict.Create('version_conflict');
      Audit('categories.update', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, '', Input.Id, Saved) then
        raise ERecordNotFound.Create('updated_row_not_readable');
    end);
  Result := Saved;
end;

end.
