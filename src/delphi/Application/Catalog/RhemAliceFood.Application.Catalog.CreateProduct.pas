unit RhemAliceFood.Application.Catalog.CreateProduct;

// Caso de uso: inclusão de produto.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.Product,
  RhemAliceFood.Application.Catalog.ProductPorts;

type
  TCreateProduct = class(TProductUseCase)
  public
    function Execute(const AToken, ACompanyId: string; const AInput: TProduct;
      const ARequestId, AOrigin: string): TProduct;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TCreateProduct.Execute(const AToken, ACompanyId: string; const AInput: TProduct;
      const ARequestId, AOrigin: string): TProduct;
var
  Input, Saved: TProduct;
begin
  Input := AInput;
  RunCompany(AToken, ACompanyId, 'catalog.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      ValidateProduct(Input);
      Input.Id := NewId;
      Input.CompanyId := AContext.Scope.CompanyId;
      Input.Version := 1;
      CheckReferences(Input, Default(TProduct), True);
      FRepository.Insert(Input);
      Audit('products.create', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, '', Input.Id, Saved) then
        raise ERecordNotFound.Create('created_row_not_readable');
    end);
  Result := Saved;
end;

end.
