unit RhemAliceFood.Application.Catalog.CreateProductOptionGroup;

// Caso de uso: inclusão de pergunta do produto.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.ProductOptionGroup,
  RhemAliceFood.Application.Catalog.ProductOptionGroupPorts;

type
  TCreateProductOptionGroup = class(TProductOptionGroupUseCase)
  public
    function Execute(const AToken, ACompanyId: string; const AInput: TProductOptionGroup;
      const ARequestId, AOrigin: string): TProductOptionGroup;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TCreateProductOptionGroup.Execute(const AToken, ACompanyId: string; const AInput: TProductOptionGroup;
      const ARequestId, AOrigin: string): TProductOptionGroup;
var
  Input, Saved: TProductOptionGroup;
begin
  Input := AInput;
  RunCompany(AToken, ACompanyId, 'catalog.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      ValidateProductOptionGroup(Input);
      Input.Id := NewId;
      Input.CompanyId := AContext.Scope.CompanyId;
      Input.Version := 1;
      CheckReferences(Input, Default(TProductOptionGroup), True);
      FRepository.Insert(Input);
      Audit('product-option-groups.create', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, '', Input.Id, Saved) then
        raise ERecordNotFound.Create('created_row_not_readable');
    end);
  Result := Saved;
end;

end.
