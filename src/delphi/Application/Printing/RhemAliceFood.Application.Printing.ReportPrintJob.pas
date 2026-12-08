unit RhemAliceFood.Application.Printing.ReportPrintJob;

// Resultado informado pelo Desktop: printed (final) ou failed (pode tentar de novo).

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Domain.Rules.Printing, RhemAliceFood.Application.Printing.Ports,
  RhemAliceFood.Application.Printing.UseCase;

type
  TReportPrintJob = class(TPrintUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId, AStatus, AError, ARequestId, AOrigin: string): TPrintJob;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, System.Generics.Collections,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Rules.Orders, RhemAliceFood.Domain.Core.Formats;

function UtcNowText: string;
begin
  Result := FormatDateTime('yyyy"-"mm"-"dd"T"hh":"nn":"ss"Z"',
    TTimeZone.Local.ToUniversalTime(Now));
end;

function TReportPrintJob.Execute(const AToken, AEstablishmentId, AId, AStatus, AError, ARequestId,
  AOrigin: string): TPrintJob;
var
  Context: TAccessContext;
  Job: TPrintJob;
  Error: string;
begin
  Context := Start(AToken, AEstablishmentId, 'print_jobs.write', ARequestId, AOrigin);
  try
    if (AStatus <> 'printed') and (AStatus <> 'failed') then
      raise EDomainValidation.Create('invalid_field:status');
    Error := Trim(AError);
    if AStatus = 'printed' then Error := '';
    if Length(Error) > 250 then Error := Copy(Error, 1, 250);
    if not IsCanonicalId(LowerCase(AId)) or not FRepository.LockJob(Context.Scope.EstablishmentId, LowerCase(AId)) then
      raise ERecordNotFound.Create('not_found');
    Job := LoadJob(Context, AId);
    if Job.Status = 'printed' then
      raise EOrderConflict.Create('job_already_printed');
    FRepository.SaveResult(Job.Id, AStatus, Error, Context.Identity.UserId, UtcNowText);
    FRecords.Audit('print_jobs.' + AStatus, Job.Id, Context);
    Result := LoadJob(Context, Job.Id);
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
