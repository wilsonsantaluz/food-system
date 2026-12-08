unit RhemAliceFood.Application.Stock.CreateSupplier;

// Caso de uso: inclusão de fornecedor.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.Supplier,
  RhemAliceFood.Application.Stock.SupplierPorts;

type
  TCreateSupplier = class(TSupplierUseCase)
  public
    function Execute(const AToken, ACompanyId: string; const AInput: TSupplier;
      const ARequestId, AOrigin: string): TSupplier;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TCreateSupplier.Execute(const AToken, ACompanyId: string; const AInput: TSupplier;
      const ARequestId, AOrigin: string): TSupplier;
var
  Input, Saved: TSupplier;
begin
  Input := AInput;
  RunCompany(AToken, ACompanyId, 'suppliers.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      ValidateSupplier(Input);
      Input.Id := NewId;
      Input.CompanyId := AContext.Scope.CompanyId;
      Input.Version := 1;
      FRepository.Insert(Input);
      Audit('suppliers.create', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, '', Input.Id, Saved) then
        raise ERecordNotFound.Create('created_row_not_readable');
    end);
  Result := Saved;
end;

end.
