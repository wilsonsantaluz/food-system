unit RhemAliceFood.Application.Catalog.CreateProductFiscal;

// Caso de uso: inclusão de dados fiscais do produto.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.ProductFiscal,
  RhemAliceFood.Application.Catalog.ProductFiscalPorts;

type
  TCreateProductFiscal = class(TProductFiscalUseCase)
  public
    function Execute(const AToken, ACompanyId: string; const AInput: TProductFiscal;
      const ARequestId, AOrigin: string): TProductFiscal;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TCreateProductFiscal.Execute(const AToken, ACompanyId: string; const AInput: TProductFiscal;
      const ARequestId, AOrigin: string): TProductFiscal;
var
  Input, Saved: TProductFiscal;
begin
  Input := AInput;
  RunCompany(AToken, ACompanyId, 'catalog.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      ValidateProductFiscal(Input);
      Input.Id := NewId;
      Input.CompanyId := AContext.Scope.CompanyId;
      Input.Version := 1;
      CheckReferences(Input, Default(TProductFiscal), True);
      FRepository.Insert(Input);
      Audit('product-fiscal.create', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, '', Input.Id, Saved) then
        raise ERecordNotFound.Create('created_row_not_readable');
    end);
  Result := Saved;
end;

end.
