unit RhemAliceFood.Application.Production.GetProductionBoard;

// Caso de uso: GetProductionBoard.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, System.DateUtils,
  RhemAliceFood.Application.Core.UnitOfWork, RhemAliceFood.Application.Core.Scopes,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Production.Rules,
  RhemAliceFood.Application.Production.Ports, RhemAliceFood.Application.Production.UseCase;

type
  TGetProductionBoard = class(TProductionUseCase)
  public
    function Execute(const AToken, AEstablishmentId, ASectorId, AStatus: string; const ALimit: Integer;
      const ARequestId, AOrigin: string): TArray<TProductionItem>;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors;

function TGetProductionBoard.Execute(const AToken, AEstablishmentId, ASectorId, AStatus: string;
  const ALimit: Integer; const ARequestId, AOrigin: string): TArray<TProductionItem>;
var
  Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'production.read', ARequestId, AOrigin);
  try
    if (AStatus <> '') and (AStatus <> 'active') and (AStatus <> 'all') then
      TProductionRules.ParseStatus(AStatus);
    if (ALimit < 1) or (ALimit > 500) then
      raise EDomainValidation.Create('invalid_field:limit');
    if (ASectorId <> '') and (ASectorId <> 'unassigned') and not IsCanonicalId(LowerCase(ASectorId)) then
      raise EDomainValidation.Create('invalid_field:sector_id');
    Result := FRepository.ListBoard(Context.Scope.EstablishmentId, LowerCase(ASectorId), AStatus, ALimit);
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
