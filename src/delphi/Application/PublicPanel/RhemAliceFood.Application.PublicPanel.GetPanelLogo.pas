unit RhemAliceFood.Application.PublicPanel.GetPanelLogo;

// Caso de uso: GetPanelLogo.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Application.PublicPanel.Ports,
  RhemAliceFood.Application.PublicPanel.UseCase;

type
  TGetPanelLogo = class(TPublicPanelUseCase)
  public
    function Execute(const ACompanyId: string; out AMediaType: string): TBytes;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, System.Hash, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.SelfService.TerminalRules;

function TGetPanelLogo.Execute(const ACompanyId: string; out AMediaType: string): TBytes;
begin
  if not FRepository.ReadLogo(ACompanyId, AMediaType, Result) then
    raise EPublicPanelNotFound.Create('not_found');
end;

end.
