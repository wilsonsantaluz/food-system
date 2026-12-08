unit RhemAliceFood.Application.Stock.CreateStockPolicy;

// Caso de uso: inclusão de política de estoque.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Stock.StockPolicy,
  RhemAliceFood.Application.Stock.StockPolicyPorts;

type
  TCreateStockPolicy = class(TStockPolicyUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const AInput: TStockPolicy;
      const ARequestId, AOrigin: string): TStockPolicy;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TCreateStockPolicy.Execute(const AToken, AEstablishmentId: string; const AInput: TStockPolicy;
      const ARequestId, AOrigin: string): TStockPolicy;
var
  Input, Saved: TStockPolicy;
begin
  Input := AInput;
  RunEstablishment(AToken, AEstablishmentId, 'stock.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      ValidateStockPolicy(Input);
      Input.Id := NewId;
      Input.CompanyId := AContext.Scope.CompanyId;
      Input.EstablishmentId := AContext.Scope.EstablishmentId;
      Input.Version := 1;
      CheckReferences(Input, Default(TStockPolicy), True);
      FRepository.Insert(Input);
      Audit('stock-policies.create', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, Input.EstablishmentId, Input.Id, Saved) then
        raise ERecordNotFound.Create('created_row_not_readable');
    end);
  Result := Saved;
end;

end.
