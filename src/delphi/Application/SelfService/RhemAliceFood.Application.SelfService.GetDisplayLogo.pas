unit RhemAliceFood.Application.SelfService.GetDisplayLogo;

// Caso de uso: GetDisplayLogo.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.SelfService.TerminalRules,
  RhemAliceFood.Application.SelfService.Ports, RhemAliceFood.Application.SelfService.UseCase;

type
  TGetDisplayLogo = class(TTableTerminalUseCase)
  public
    function Execute(const ASecret, ARequestId, AOrigin: string; out AMediaType: string): TBytes;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.Hash, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

function TGetDisplayLogo.Execute(const ASecret, ARequestId, AOrigin: string;
  out AMediaType: string): TBytes;
var
  Identity_: TTerminalIdentity;
begin
  FWork.BeginTransaction;
  try
    if not IdentityKind(ASecret, 'display', Identity_) then
      raise ETerminalDenied.Create('invalid_terminal');
    if not FRepository.ReadLogo(Identity_.CompanyId, AMediaType, Result) then
      raise ERecordNotFound.Create('not_found');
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
