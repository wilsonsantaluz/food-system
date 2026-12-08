unit RhemAliceFood.Application.SelfService.AddTerminal;

// Fase 9.9: o cadastro não escolhe mesa; o nome é um apelido opcional (vazio = sugerido).

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Identity.Types, RhemAliceFood.Application.Identity.Ports,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views,
  RhemAliceFood.Application.Orders.Ports, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.SelfService.TerminalRules,
  RhemAliceFood.Application.SelfService.Ports, RhemAliceFood.Application.SelfService.UseCase;

type
  TAddTerminal = class(TTableTerminalUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AName: string; const AActive: Boolean;
      const ARequestId, AOrigin: string; const AKind: string = 'tablet'): TTableTerminal;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.Hash, System.DateUtils, RhemAliceFood.Domain.Core.Exceptions,
  RhemAliceFood.Domain.Core.Formats;

function TAddTerminal.Execute(const AToken, AEstablishmentId, AName: string;
  const AActive: Boolean; const ARequestId, AOrigin, AKind: string): TTableTerminal;
var
  Context: TAccessContext;
  Terminal: TTableTerminal;
begin
  Context := Start(AToken, AEstablishmentId, 'terminals.write', ARequestId, AOrigin);
  try
    if (AKind <> 'tablet') and (AKind <> 'display') then
      raise EDomainValidation.Create('invalid_field:kind');
    ValidateFields(Context, AName);
    Terminal := Default(TTableTerminal);
    Terminal.Id := NewId;
    Terminal.CompanyId := Context.Scope.CompanyId;
    Terminal.EstablishmentId := Context.Scope.EstablishmentId;
    // A mesa não faz parte do cadastro (Fase 9.9): vem sempre da sessão iniciada pelo garçom.
    Terminal.TableId := '';
    Terminal.Nickname := Trim(AName);
    Terminal.AutoName := False;
    Terminal.Name := Terminal.Nickname;
    Terminal.Kind := AKind;
    Terminal.Active := AActive;
    Terminal.Version := 1;
    Terminal.UpdatedAt := UtcNowText;
    FRepository.Insert(Terminal);
    FRecords.Audit('terminals.create', Terminal.Id, Context);
    Result := Load(Context, Terminal.Id);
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
