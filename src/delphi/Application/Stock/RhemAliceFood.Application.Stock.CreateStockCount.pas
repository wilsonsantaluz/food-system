unit RhemAliceFood.Application.Stock.CreateStockCount;

// Inventário (ST05): confere cada produto contra o saldo e gera um ajuste por diferença,
// gravando o documento e as linhas na mesma transação. Idempotente pela chave.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, System.DateUtils, System.Hash,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Stock.Rules, RhemAliceFood.Domain.Stock.NfeRules,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Stock.UseCase;

type
  TCreateStockCount = class(TStockUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AWarehouseId, ANotes,
      AIdempotencyKey: string; const ALines: TArray<TStockCountInput>;
      const ARequestId, AOrigin: string): TStockCount;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors;

// ---------------------------------------------------------------------------------------------
// ST05 — inventário/contagem.
// ---------------------------------------------------------------------------------------------

function TCreateStockCount.Execute(const AToken, AEstablishmentId, AWarehouseId, ANotes,
  AIdempotencyKey: string; const ALines: TArray<TStockCountInput>;
  const ARequestId, AOrigin: string): TStockCount;
var
  Context: TAccessContext;
  Existing: TStockCount;
  ExistingId, At, Notes, WarehouseId, ProductId, Code, Description, BalanceId, Reason: string;
  I, J: Integer;
  Balance, Reserved, Cost, Difference: Int64;
  Version: Integer;
  Applied: TStockMovement;
begin
  Context := Start(AToken, AEstablishmentId, 'stock.adjust', ARequestId, AOrigin);
  try
    if AIdempotencyKey = '' then raise EDomainValidation.Create('required_field:idempotency_key');
    if Length(AIdempotencyKey) > 80 then
      raise EDomainValidation.Create('invalid_field:idempotency_key');
    WarehouseId := LowerCase(AWarehouseId);
    RequireWarehouse(Context, WarehouseId);
    Notes := Trim(ANotes);
    if Length(Notes) > 255 then raise EDomainValidation.Create('invalid_field:notes');
    if Length(ALines) = 0 then raise EDomainValidation.Create('required_field:lines');
    if Length(ALines) > 200 then raise EDomainValidation.Create('invalid_field:lines');

    ExistingId := FRepository.CountIdByKey(Context.Scope.EstablishmentId, AIdempotencyKey);
    if ExistingId <> '' then
    begin
      if not FRepository.LoadCount(Context.Scope.EstablishmentId, ExistingId, Existing) then
        raise ERecordNotFound.Create('not_found');
      FWork.Commit;
      Exit(Existing);
    end;

    // Valida tudo antes de gravar qualquer linha: produto existente, quantidade plausível e
    // sem produto repetido na mesma contagem.
    for I := 0 to High(ALines) do
    begin
      ProductId := LowerCase(ALines[I].ProductId);
      if not IsCanonicalId(ProductId) or
        not FRepository.ResolveProduct(Context.Scope.CompanyId, ProductId, Code, Description) then
        raise EDomainValidation.Create('invalid_field:product_id');
      if (ALines[I].CountedMilli < 0) or (ALines[I].CountedMilli > MaxQuantityMilli) then
        raise EDomainValidation.Create('invalid_quantity');
      for J := 0 to I - 1 do
        if LowerCase(ALines[J].ProductId) = ProductId then
          raise EDomainValidation.Create('invalid_field:lines');
    end;

    At := UtcNowText;
    Result := Default(TStockCount);
    Result.Id := NewId;
    Result.WarehouseId := WarehouseId;
    Result.Notes := Notes;
    Result.ConfirmedAt := At;
    FRepository.InsertCount(Result, Context.Scope.CompanyId, Context.Scope.EstablishmentId,
      WarehouseId, AIdempotencyKey, Context.Identity.UserId);

    SetLength(Result.Lines, Length(ALines));
    for I := 0 to High(ALines) do
    begin
      ProductId := LowerCase(ALines[I].ProductId);
      FRepository.ResolveProduct(Context.Scope.CompanyId, ProductId, Code, Description);
      FRepository.LockBalance(Context.Scope.CompanyId, Context.Scope.EstablishmentId,
        WarehouseId, ProductId, BalanceId, Balance, Reserved, Cost, Version);
      Difference := TStockRules.CountDifferenceMilli(ALines[I].CountedMilli, Balance);
      Result.Lines[I] := Default(TStockCountLine);
      Result.Lines[I].ProductId := ProductId;
      Result.Lines[I].ProductCode := Code;
      Result.Lines[I].ProductDescription := Description;
      Result.Lines[I].BalanceMilli := Balance;
      Result.Lines[I].CountedMilli := ALines[I].CountedMilli;
      Result.Lines[I].DifferenceMilli := Difference;
      if Difference <> 0 then
      begin
        Reason := 'Inventário';
        if Notes <> '' then Reason := 'Inventário: ' + Notes;
        // Ajuste pela diferença no MESMO comando de escrita; entrada usa o custo médio vigente.
        Applied := ApplyMovement(Context, WarehouseId, ProductId, 'count_adjust', Difference,
          Cost, Copy(Reason, 1, 255), 'count', Result.Id, ProductId, '', '', At);
        Result.Lines[I].MovementId := Applied.Id;
      end;
      FRepository.InsertCountLine(Context.Scope.CompanyId, Context.Scope.EstablishmentId,
        Result.Id, Result.Lines[I]);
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
