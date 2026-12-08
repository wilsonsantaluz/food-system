unit RhemAliceFood.Application.Stock.IssueStock;

// Caso de uso: IssueStock.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, System.DateUtils, System.Hash,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Stock.Rules, RhemAliceFood.Domain.Stock.NfeRules,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Stock.UseCase;

type
  TIssueStock = class(TStockUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AWarehouseId, AProductId, AReason,
      AIdempotencyKey: string; const AQuantityMilli, AUnitCostCents: Int64;
      const ARequestId, AOrigin: string): TStockMovement;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors;

function TIssueStock.Execute(const AToken, AEstablishmentId, AWarehouseId, AProductId, AReason,
  AIdempotencyKey: string; const AQuantityMilli, AUnitCostCents: Int64;
  const ARequestId, AOrigin: string): TStockMovement;
var
  Context: TAccessContext;
  At: string;
begin
  Context := Start(AToken, AEstablishmentId, 'stock.adjust', ARequestId, AOrigin);
  try
    if Trim(AReason) = '' then raise EDomainValidation.Create('required_field:reason');
    if Length(AReason) > 255 then raise EDomainValidation.Create('invalid_field:reason');
    if (AQuantityMilli <= 0) or (AQuantityMilli > MaxQuantityMilli) then
      raise EDomainValidation.Create('invalid_quantity');
    if AIdempotencyKey <> '' then
    begin
      Result := EnsureIdempotentMovement(Context, AIdempotencyKey);
      if Result.Id <> '' then
      begin
        FWork.Commit;
        Exit;
      end;
    end;
    RequireWarehouse(Context, AWarehouseId);
    At := UtcNowText;
    Result := ApplyMovement(Context, LowerCase(AWarehouseId), LowerCase(AProductId), 'issue',
      -AQuantityMilli, AUnitCostCents, Trim(AReason), 'manual', '', '', AIdempotencyKey, '', At);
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
