unit RhemAliceFood.Application.Production.GetProductionHistory;

// Caso de uso: GetProductionHistory.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, System.DateUtils,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Rules.Production,
  RhemAliceFood.Application.Production.Ports, RhemAliceFood.Application.Production.UseCase;

type
  TGetProductionHistory = class(TProductionUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AItemId, ARequestId, AOrigin: string): TArray<TProductionEvent>;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors;

function TGetProductionHistory.Execute(const AToken, AEstablishmentId, AItemId, ARequestId,
  AOrigin: string): TArray<TProductionEvent>;
var
  Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'production.read', ARequestId, AOrigin);
  try
    if not IsCanonicalId(LowerCase(AItemId)) then
      raise EDomainValidation.Create('invalid_field:item_id');
    Result := FRepository.Events(Context.Scope.EstablishmentId, LowerCase(AItemId));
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
