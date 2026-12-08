unit RhemAliceFood.Application.Stock.GetStockBalances;

// Caso de uso: GetStockBalances.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, System.DateUtils, System.Hash,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Stock.Rules, RhemAliceFood.Domain.Stock.NfeRules,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Stock.UseCase;

type
  TGetStockBalances = class(TStockUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AWarehouseId, ASearch: string;
      const ABelowMinimum: Boolean; const ALimit: Integer; const ARequestId, AOrigin: string): TArray<TStockBalance>;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors;

function TGetStockBalances.Execute(const AToken, AEstablishmentId, AWarehouseId, ASearch: string;
  const ABelowMinimum: Boolean; const ALimit: Integer; const ARequestId, AOrigin: string): TArray<TStockBalance>;
var
  Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'stock.read', ARequestId, AOrigin);
  try
    if (AWarehouseId <> '') and not IsCanonicalId(LowerCase(AWarehouseId)) then
      raise EDomainValidation.Create('invalid_field:warehouse_id');
    if (ALimit < 1) or (ALimit > 1000) then raise EDomainValidation.Create('invalid_field:limit');
    Result := FRepository.ListBalances(Context.Scope.EstablishmentId, LowerCase(AWarehouseId),
      Trim(ASearch), ABelowMinimum, ALimit);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

end.
