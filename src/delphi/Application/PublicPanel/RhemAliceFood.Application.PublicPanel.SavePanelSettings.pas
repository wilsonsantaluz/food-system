unit RhemAliceFood.Application.PublicPanel.SavePanelSettings;

// Caso de uso: SavePanelSettings.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Application.PublicPanel.Ports,
  RhemAliceFood.Application.PublicPanel.UseCase;

type
  TSavePanelSettings = class(TPublicPanelUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const ASettings: TPublicPanelSettings;
      const AExpectedVersion: Integer; const ARequestId, AOrigin: string): TPublicPanelSettings;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, System.Hash, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.SelfService.TerminalRules;

function TSavePanelSettings.Execute(const AToken, AEstablishmentId: string;
  const ASettings: TPublicPanelSettings; const AExpectedVersion: Integer; const ARequestId,
  AOrigin: string): TPublicPanelSettings;
var
  Context: TAccessContext;
  CompanyId, CompanyName, EstablishmentName: string;
  HasLogo: Boolean;
  Settings: TPublicPanelSettings;
begin
  Context := Start(AToken, AEstablishmentId, 'terminals.write', ARequestId, AOrigin);
  try
    Settings := ASettings;
    ValidateSettings(Settings);
    SettingsFor(Context.Scope.EstablishmentId, UtcNowText, CompanyId, CompanyName,
      EstablishmentName, HasLogo);
    FRepository.SaveSettings(Context.Scope.EstablishmentId, Context.Scope.CompanyId, Settings,
      AExpectedVersion, UtcNowText);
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
