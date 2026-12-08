unit RhemAliceFood.Application.Stock.GetStockIndicators;

// ST09: indicadores para o painel. Somente leitura; depósito opcional restringe os
// contadores derivados de saldo (a política/produtos rastreados é por filial).

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, System.DateUtils, System.Hash,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Stock.Rules, RhemAliceFood.Domain.Stock.NfeRules,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Stock.UseCase;

type
  TGetStockIndicators = class(TStockUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AWarehouseId: string;
      const ARequestId, AOrigin: string): TStockIndicators;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors;

// Indicadores agregados (ST09). Depósito é opcional; quando informado, precisa ser canônico e
// restringe os contadores de saldo no repositório.
function TGetStockIndicators.Execute(const AToken, AEstablishmentId, AWarehouseId: string;
  const ARequestId, AOrigin: string): TStockIndicators;
var
  Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'stock.read', ARequestId, AOrigin);
  try
    if (AWarehouseId <> '') and not IsCanonicalId(LowerCase(AWarehouseId)) then
      raise EDomainValidation.Create('invalid_field:warehouse_id');
    Result := FRepository.Indicators(Context.Scope.EstablishmentId, LowerCase(AWarehouseId));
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
