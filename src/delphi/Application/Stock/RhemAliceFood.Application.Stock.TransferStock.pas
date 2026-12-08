unit RhemAliceFood.Application.Stock.TransferStock;

// Caso de uso: TransferStock.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, System.DateUtils, System.Hash,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Stock.Rules, RhemAliceFood.Domain.Stock.NfeRules,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Stock.UseCase;

type
  TTransferStock = class(TStockUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AFromWarehouseId, AToWarehouseId, AReason,
      AIdempotencyKey: string; const ALines: TArray<TStockLineInput>;
      const ARequestId, AOrigin: string): TStockTransfer;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors;

function TTransferStock.Execute(const AToken, AEstablishmentId, AFromWarehouseId, AToWarehouseId,
  AReason, AIdempotencyKey: string; const ALines: TArray<TStockLineInput>;
  const ARequestId, AOrigin: string): TStockTransfer;
var
  Context: TAccessContext;
  ExistingId, At, CompanyId: string;
  I: Integer;
  Applied: TStockMovement;
begin
  Context := Start(AToken, AEstablishmentId, 'stock.transfer', ARequestId, AOrigin);
  try
    if AIdempotencyKey = '' then raise EDomainValidation.Create('required_field:idempotency_key');
    if LowerCase(AFromWarehouseId) = LowerCase(AToWarehouseId) then
      raise EDomainValidation.Create('invalid_field:to_warehouse_id');
    ExistingId := FRepository.TransferIdByKey(Context.Scope.EstablishmentId, AIdempotencyKey);
    if ExistingId <> '' then
    begin
      if not FRepository.LoadTransfer(Context.Scope.EstablishmentId, ExistingId, Result) then
        raise ERecordNotFound.Create('not_found');
      FWork.Commit;
      Exit;
    end;
    RequireWarehouse(Context, AFromWarehouseId);
    RequireWarehouse(Context, AToWarehouseId);
    if Length(ALines) = 0 then raise EDomainValidation.Create('required_field:lines');
    At := UtcNowText;
    CompanyId := Context.Scope.CompanyId;

    Result := Default(TStockTransfer);
    Result.Id := NewId;
    Result.FromWarehouseId := LowerCase(AFromWarehouseId);
    Result.ToWarehouseId := LowerCase(AToWarehouseId);
    Result.Reason := Trim(AReason);
    Result.OccurredAt := At;
    FRepository.InsertTransfer(Result, CompanyId, Context.Scope.EstablishmentId, AIdempotencyKey,
      Context.Identity.UserId);

    SetLength(Result.Lines, Length(ALines));
    for I := 0 to High(ALines) do
    begin
      if (ALines[I].QuantityMilli <= 0) or (ALines[I].QuantityMilli > MaxQuantityMilli) then
        raise EDomainValidation.Create('invalid_quantity');
      // Saída primeiro (valida disponibilidade); entrada com o mesmo custo de origem.
      Applied := ApplyMovement(Context, Result.FromWarehouseId, LowerCase(ALines[I].ProductId),
        'transfer_out', -ALines[I].QuantityMilli, 0, Trim(AReason), 'transfer', Result.Id,
        ALines[I].ProductId, '', '', At);
      Result.Lines[I].ProductId := LowerCase(ALines[I].ProductId);
      Result.Lines[I].QuantityMilli := ALines[I].QuantityMilli;
      Result.Lines[I].MovementOutId := Applied.Id;
      Result.Lines[I].MovementInId := ApplyMovement(Context, Result.ToWarehouseId,
        Result.Lines[I].ProductId, 'transfer_in', ALines[I].QuantityMilli,
        Applied.UnitCostCents, Trim(AReason), 'transfer', Result.Id, ALines[I].ProductId, '', '',
        At).Id;
      FRepository.InsertTransferLine(CompanyId, Context.Scope.EstablishmentId, Result.Id,
        Result.Lines[I]);
    end;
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
