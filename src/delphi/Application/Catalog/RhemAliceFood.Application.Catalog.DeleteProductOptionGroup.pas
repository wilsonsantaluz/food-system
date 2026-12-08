unit RhemAliceFood.Application.Catalog.DeleteProductOptionGroup;

// Caso de uso: exclusão definitiva de pergunta do produto.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.ProductOptionGroup,
  RhemAliceFood.Application.Catalog.ProductOptionGroupPorts;

type
  TDeleteProductOptionGroup = class(TProductOptionGroupUseCase)
  public
    procedure Execute(const AToken, ACompanyId, AId: string; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string);
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

procedure TDeleteProductOptionGroup.Execute(const AToken, ACompanyId, AId: string; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string);
begin
  RunCompany(AToken, ACompanyId, 'catalog.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    var
      Current: TProductOptionGroup;
    begin
      if not FRepository.Find(AContext.Scope.CompanyId, '', RecordId(AId), Current) then
        raise ERecordNotFound.Create('not_found');
      if (AExpectedVersion > 0) and (AExpectedVersion <> Current.Version) then
        raise ERecordConflict.Create('version_conflict');
      if not FRepository.Delete(AContext.Scope.CompanyId, '', Current.Id) then
        raise ERecordNotFound.Create('not_found');
      Audit('product-option-groups.delete', Current.Id, AContext);
    end);
end;

end.
