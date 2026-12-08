unit RhemAliceFood.Application.Printing.ReprintJob;

// Caso de uso: ReprintJob.

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Domain.Printing.Rules, RhemAliceFood.Application.Printing.Ports,
  RhemAliceFood.Application.Printing.UseCase;

type
  TReprintJob = class(TPrintUseCase)
  public
    function Execute(const AToken, AEstablishmentId, AId, ARequestId, AOrigin: string): TPrintJob;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, System.Generics.Collections,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.Core.Formats;

function TReprintJob.Execute(const AToken, AEstablishmentId, AId, ARequestId, AOrigin: string): TPrintJob;
const
  Mark = '*** REIMPRESSÃO ***';
var
  Context: TAccessContext;
  Source: TPrintJob;
  Width: Integer;
begin
  Context := Start(AToken, AEstablishmentId, 'print_jobs.write', ARequestId, AOrigin);
  try
    Source := LoadJob(Context, AId);
    Result := Source;
    Result.Id := NewId;
    Result.Origin := 'manual';
    Result.Status := 'pending';
    Result.Reprint := True;
    Result.ReprintOf := Source.Id;
    Result.Attempts := 0;
    Result.LastError := '';
    Result.PrintedBy := '';
    Result.PrintedAt := '';
    Result.CreatedBy := Context.Identity.UserId;
    // O texto é o mesmo do original (o pedido pode ter mudado), com a marca no topo.
    // Trabalho de rastreio: volta ao marcador antes de persistir; o token é cifrado de novo.
    if Source.TrackingToken <> '' then
      Result.Content := Result.Content.Replace(Source.TrackingToken, '{{TRACKING_TOKEN}}');
    if Pos(Mark, Source.Content) = 0 then
    begin
      Width := Source.Columns;
      Result.Content := StringOfChar(' ', (Width - Length(Mark)) div 2) + Mark + sLineBreak + Result.Content;
    end;
    FRepository.InsertJob(Result);
    FRecords.Audit('print_jobs.reprint', Result.Id, Context);
    Result := LoadJob(Context, Result.Id);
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
