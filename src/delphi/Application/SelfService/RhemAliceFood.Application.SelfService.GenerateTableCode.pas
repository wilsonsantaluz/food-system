unit RhemAliceFood.Application.SelfService.GenerateTableCode;

// Fase 9.7: créditos do garçom/mesa (floor.write gera o código da mesa; users.write define o PIN).

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.SelfService.TerminalRules,
  RhemAliceFood.Application.SelfService.Ports, RhemAliceFood.Application.SelfService.UseCase;

type
  TGenerateTableCode = class(TTableTerminalUseCase)
  public
    function Execute(const AToken, AEstablishmentId, ATableId, ARequestId, AOrigin: string): TTableCode;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.Hash, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

function TGenerateTableCode.Execute(const AToken, AEstablishmentId, ATableId, ARequestId,
  AOrigin: string): TTableCode;
var
  Context: TAccessContext;
  TableId: string;
  TableActive: Boolean;
begin
  Context := Start(AToken, AEstablishmentId, 'floor.write', ARequestId, AOrigin);
  try
    TableId := LowerCase(ATableId);
    Result := Default(TTableCode);
    if not IsCanonicalId(TableId) or
      not FRepository.TableDetails(Context.Scope.EstablishmentId, TableId, Result.TableIdentification,
        Result.RoomName, TableActive) then
      raise ERecordNotFound.Create('not_found');
    if not TableActive then
      raise ETerminalConflict.Create('table_inactive');
    // O código é o identificador já cadastrado da mesa; não há geração nem alteração.
    Result.Code := Result.TableIdentification;
    Result.TableId := TableId;
    Result.CreatedAt := UtcNowText;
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
