unit RhemAliceFood.Application.SelfService.GetTabletMenu;

// Cardápio digital (Fase 9.3), sempre da filial da credencial.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.SelfService.TerminalRules,
  RhemAliceFood.Application.SelfService.Ports, RhemAliceFood.Application.SelfService.UseCase;

type
  TGetTabletMenu = class(TTableTerminalUseCase)
  public
    function Execute(const ASecret, ARequestId, AOrigin: string): TTabletMenu;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.Hash, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

function TGetTabletMenu.Execute(const ASecret, ARequestId, AOrigin: string): TTabletMenu;
var
  Scope: TRecordScope;
begin
  Scope := BeginTablet(ASecret);
  try
    Result.At := UtcNowText;
    Result.Items := SalonMenu(Scope, Result.At);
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
