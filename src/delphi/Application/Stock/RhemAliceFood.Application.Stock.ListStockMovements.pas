unit RhemAliceFood.Application.Stock.ListStockMovements;

// Caso de uso: ListStockMovements.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, System.DateUtils, System.Hash,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Stock.Rules, RhemAliceFood.Domain.Stock.NfeRules,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Stock.UseCase;

type
  TListStockMovements = class(TStockUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AProductId, AWarehouseId, AKind: string;
      const ALimit: Integer; const ARequestId, AOrigin: string): TArray<TStockMovement>;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors;

function TListStockMovements.Execute(const AToken, AEstablishmentId, AProductId, AWarehouseId,
  AKind: string; const ALimit: Integer; const ARequestId, AOrigin: string): TArray<TStockMovement>;
var
  Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'stock.read', ARequestId, AOrigin);
  try
    if (AProductId <> '') and not IsCanonicalId(LowerCase(AProductId)) then
      raise EDomainValidation.Create('invalid_field:product_id');
    if (AWarehouseId <> '') and not IsCanonicalId(LowerCase(AWarehouseId)) then
      raise EDomainValidation.Create('invalid_field:warehouse_id');
    if (AKind <> '') and not CharInSet(AKind[1], ['a'..'z']) then
      raise EDomainValidation.Create('invalid_field:kind');
    if (ALimit < 1) or (ALimit > 1000) then raise EDomainValidation.Create('invalid_field:limit');
    Result := FRepository.ListMovements(Context.Scope.EstablishmentId, LowerCase(AProductId),
      LowerCase(AWarehouseId), LowerCase(AKind), ALimit);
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
