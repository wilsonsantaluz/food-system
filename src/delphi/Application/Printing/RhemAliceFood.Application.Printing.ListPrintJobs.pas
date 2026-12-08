unit RhemAliceFood.Application.Printing.ListPrintJobs;

// AStatus: '' (todos), open (pending + failed), pending, printed ou failed. AOrderId opcional. Mais antigos primeiro.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Domain.Rules.Printing, RhemAliceFood.Application.Printing.Ports,
  RhemAliceFood.Application.Printing.UseCase;

type
  TListPrintJobs = class(TPrintUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AStatus, AOrderId: string; const ALimit: Integer;
      const ARequestId, AOrigin: string): TArray<TPrintJob>;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, System.Generics.Collections,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Rules.Orders, RhemAliceFood.Domain.Core.Formats;

function TListPrintJobs.Execute(const AToken, AEstablishmentId, AStatus, AOrderId: string; const ALimit: Integer;
  const ARequestId, AOrigin: string): TArray<TPrintJob>;
var Context: TAccessContext;
begin
  Context := Start(AToken, AEstablishmentId, 'print_jobs.read', ARequestId, AOrigin);
  try
    if (AStatus <> '') and (AStatus <> 'open') and (AStatus <> 'pending') and (AStatus <> 'printed') and
      (AStatus <> 'failed') then
      raise EDomainValidation.Create('invalid_field:status');
    if (AOrderId <> '') and not IsCanonicalId(LowerCase(AOrderId)) then
      raise EDomainValidation.Create('invalid_field:order_id');
    if (ALimit < 1) or (ALimit > 200) then
      raise EDomainValidation.Create('invalid_field:limit');
    Result := FRepository.ListJobs(Context.Scope.EstablishmentId, AStatus, LowerCase(AOrderId), ALimit);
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
