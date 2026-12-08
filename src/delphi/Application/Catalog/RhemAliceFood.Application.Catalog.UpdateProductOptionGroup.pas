unit RhemAliceFood.Application.Catalog.UpdateProductOptionGroup;

// Caso de uso: alteração de pergunta do produto com concorrência otimista; substitui todos os campos.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.ProductOptionGroup,
  RhemAliceFood.Application.Catalog.ProductOptionGroupPorts;

type
  TUpdateProductOptionGroup = class(TProductOptionGroupUseCase)
  public
    function Execute(const AToken, ACompanyId, AId: string; const AInput: TProductOptionGroup;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TProductOptionGroup;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TUpdateProductOptionGroup.Execute(const AToken, ACompanyId, AId: string; const AInput: TProductOptionGroup;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TProductOptionGroup;
var
  Input, Previous, Saved: TProductOptionGroup;
begin
  Input := AInput;
  RunCompany(AToken, ACompanyId, 'catalog.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      if not FRepository.Find(AContext.Scope.CompanyId, '', RecordId(AId), Previous) then
        raise ERecordNotFound.Create('not_found');
      if AExpectedVersion <> Previous.Version then
        raise ERecordConflict.Create('version_conflict');
      ValidateProductOptionGroup(Input);
      Input.Id := Previous.Id;
      Input.CompanyId := Previous.CompanyId;
      CheckReferences(Input, Previous, False);
      if not FRepository.Update(Input, AExpectedVersion) then
        raise ERecordConflict.Create('version_conflict');
      Audit('product-option-groups.update', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, '', Input.Id, Saved) then
        raise ERecordNotFound.Create('updated_row_not_readable');
    end);
  Result := Saved;
end;

end.
