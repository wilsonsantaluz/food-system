unit RhemAliceFood.Application.Stock.ListStockProductions;

// Caso de uso: ListStockProductions.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, System.DateUtils, System.Hash,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Stock.Rules, RhemAliceFood.Domain.Stock.NfeRules,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Stock.UseCase;

type
  TListStockProductions = class(TStockUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const ALimit: Integer;
      const ARequestId, AOrigin: string): TArray<TStockProduction>;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors;

// ---------------------------------------------------------------------------------------------
// ST07 — fichas e produção.
// ---------------------------------------------------------------------------------------------

function TListStockProductions.Execute(const AToken, AEstablishmentId: string; const ALimit: Integer;
  const ARequestId, AOrigin: string): TArray<TStockProduction>;
var
  Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'stock.read', ARequestId, AOrigin);
  try
    if (ALimit < 1) or (ALimit > 200) then raise EDomainValidation.Create('invalid_field:limit');
    Result := FRepository.ListProductions(Context.Scope.EstablishmentId, ALimit);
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
