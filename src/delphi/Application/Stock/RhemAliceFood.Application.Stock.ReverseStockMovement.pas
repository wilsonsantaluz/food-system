unit RhemAliceFood.Application.Stock.ReverseStockMovement;

// Caso de uso: ReverseStockMovement.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, System.DateUtils, System.Hash,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Stock.Rules, RhemAliceFood.Domain.Stock.NfeRules,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Stock.UseCase;

type
  TReverseStockMovement = class(TStockUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AMovementId, AReason,
      AIdempotencyKey: string; const ARequestId, AOrigin: string): TStockMovement;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors;

function TReverseStockMovement.Execute(const AToken, AEstablishmentId, AMovementId, AReason,
  AIdempotencyKey: string; const ARequestId, AOrigin: string): TStockMovement;
var
  Context: TAccessContext;
  Original: TStockMovement;
begin
  Context := Start(AToken, AEstablishmentId, 'stock.reverse', ARequestId, AOrigin);
  try
    if Trim(AReason) = '' then raise EDomainValidation.Create('required_field:reason');
    if AIdempotencyKey <> '' then
    begin
      Result := EnsureIdempotentMovement(Context, AIdempotencyKey);
      if Result.Id <> '' then
      begin
        FWork.Commit;
        Exit;
      end;
    end;
    if not IsCanonicalId(LowerCase(AMovementId)) or
      not FRepository.FindMovement(Context.Scope.EstablishmentId, LowerCase(AMovementId), Original) then
      raise ERecordNotFound.Create('not_found');
    if Original.Kind = 'reversal' then raise EDomainValidation.Create('cannot_reverse_reversal');
    if FRepository.ReversalExists(Context.Scope.EstablishmentId, Original.Id) then
      raise ERecordConflict.Create('movement_already_reversed');
    Result := ApplyMovement(Context, Original.WarehouseId, Original.ProductId, 'reversal',
      -Original.QuantityMilli, Original.UnitCostCents, Trim(AReason), 'reversal', Original.Id, '',
      AIdempotencyKey, Original.Id, UtcNowText);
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
