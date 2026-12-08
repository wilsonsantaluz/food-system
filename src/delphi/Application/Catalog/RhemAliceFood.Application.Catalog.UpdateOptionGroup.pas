unit RhemAliceFood.Application.Catalog.UpdateOptionGroup;

// Caso de uso: alteração de pergunta com concorrência otimista; substitui todos os campos.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.OptionGroup,
  RhemAliceFood.Application.Catalog.OptionGroupPorts;

type
  TUpdateOptionGroup = class(TOptionGroupUseCase)
  public
    function Execute(const AToken, ACompanyId, AId: string; const AInput: TOptionGroup;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TOptionGroup;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TUpdateOptionGroup.Execute(const AToken, ACompanyId, AId: string; const AInput: TOptionGroup;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TOptionGroup;
var
  Input, Previous, Saved: TOptionGroup;
begin
  Input := AInput;
  RunCompany(AToken, ACompanyId, 'catalog.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      if not FRepository.Find(AContext.Scope.CompanyId, '', RecordId(AId), Previous) then
        raise ERecordNotFound.Create('not_found');
      if AExpectedVersion <> Previous.Version then
        raise ERecordConflict.Create('version_conflict');
      ValidateOptionGroup(Input);
      Input.Id := Previous.Id;
      Input.CompanyId := Previous.CompanyId;
      if not FRepository.Update(Input, AExpectedVersion) then
        raise ERecordConflict.Create('version_conflict');
      Audit('option-groups.update', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, '', Input.Id, Saved) then
        raise ERecordNotFound.Create('updated_row_not_readable');
    end);
  Result := Saved;
end;

end.
