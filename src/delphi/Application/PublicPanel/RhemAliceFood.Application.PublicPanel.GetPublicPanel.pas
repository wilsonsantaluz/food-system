unit RhemAliceFood.Application.PublicPanel.GetPublicPanel;

// Chamadas somente após autenticar a credencial display no controller.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Application.PublicPanel.Ports,
  RhemAliceFood.Application.PublicPanel.UseCase;

type
  TGetPublicPanel = class(TPublicPanelUseCase)
  public
    function Execute(const AEstablishmentId, ANow: string): TPublicPanelSnapshot;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, System.Hash, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.SelfService.TerminalRules;

function TGetPublicPanel.Execute(const AEstablishmentId, ANow: string): TPublicPanelSnapshot;
begin
  Result := BuildSnapshot(AEstablishmentId, ANow);
end;

end.
