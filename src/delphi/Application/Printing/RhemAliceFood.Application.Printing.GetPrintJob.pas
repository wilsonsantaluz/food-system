unit RhemAliceFood.Application.Printing.GetPrintJob;

// Caso de uso: GetPrintJob.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Domain.Rules.Printing, RhemAliceFood.Application.Printing.Ports,
  RhemAliceFood.Application.Printing.UseCase;

type
  TGetPrintJob = class(TPrintUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId, ARequestId, AOrigin: string): TPrintJob;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, System.Generics.Collections,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Rules.Orders, RhemAliceFood.Domain.Core.Formats;

function TGetPrintJob.Execute(const AToken, AEstablishmentId, AId, ARequestId, AOrigin: string): TPrintJob;
var Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'print_jobs.read', ARequestId, AOrigin);
  try
    Result := LoadJob(Context, AId);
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
