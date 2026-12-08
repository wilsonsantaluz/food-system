unit RhemAliceFood.Application.Catalog.UpdateOptionGroupItem;

// Caso de uso: alteração de opção com concorrência otimista; substitui todos os campos.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.OptionGroupItem,
  RhemAliceFood.Application.Catalog.OptionGroupItemPorts;

type
  TUpdateOptionGroupItem = class(TOptionGroupItemUseCase)
  public
    function Execute(const AToken, ACompanyId, AId: string; const AInput: TOptionGroupItem;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TOptionGroupItem;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TUpdateOptionGroupItem.Execute(const AToken, ACompanyId, AId: string; const AInput: TOptionGroupItem;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TOptionGroupItem;
var
  Input, Previous, Saved: TOptionGroupItem;
begin
  Input := AInput;
  RunCompany(AToken, ACompanyId, 'catalog.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      if not FRepository.Find(AContext.Scope.CompanyId, '', RecordId(AId), Previous) then
        raise ERecordNotFound.Create('not_found');
      if AExpectedVersion <> Previous.Version then
        raise ERecordConflict.Create('version_conflict');
      ValidateOptionGroupItem(Input);
      Input.Id := Previous.Id;
      Input.CompanyId := Previous.CompanyId;
      CheckReferences(Input, Previous, False);
      if not FRepository.Update(Input, AExpectedVersion) then
        raise ERecordConflict.Create('version_conflict');
      Audit('option-group-items.update', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, '', Input.Id, Saved) then
        raise ERecordNotFound.Create('updated_row_not_readable');
    end);
  Result := Saved;
end;

end.
