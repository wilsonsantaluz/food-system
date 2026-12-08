unit RhemAliceFood.Application.PublicPanel.GetPanelSettings;

// Caso de uso: GetPanelSettings.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Application.PublicPanel.Ports,
  RhemAliceFood.Application.PublicPanel.UseCase;

type
  TGetPanelSettings = class(TPublicPanelUseCase)
  public
    function Execute(const AToken, AEstablishmentId, ARequestId, AOrigin: string): TPublicPanelSettings;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, System.Hash, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.SelfService.TerminalRules;

function TGetPanelSettings.Execute(const AToken, AEstablishmentId, ARequestId,
  AOrigin: string): TPublicPanelSettings;
var
  Context: TAccessContext;
  CompanyId, CompanyName, EstablishmentName: string;
  HasLogo: Boolean;
begin
  Context := Start(AToken, AEstablishmentId, 'terminals.read', ARequestId, AOrigin);
  try
    Result := SettingsFor(Context.Scope.EstablishmentId, UtcNowText, CompanyId, CompanyName,
      EstablishmentName, HasLogo);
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
