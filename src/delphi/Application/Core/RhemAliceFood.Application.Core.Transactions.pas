unit RhemAliceFood.Application.Core.Transactions;

// Encerramento de transação dos casos de uso após uma falha.

interface

uses
  System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork;

// Negações de acesso são auditadas e a auditoria precisa ser gravada; o resto é desfeito.
procedure EndFailedTransaction(const AWork: IUnitOfWork; const AError: Exception);

implementation

uses
  RhemAliceFood.Application.Core.Errors;

procedure EndFailedTransaction(const AWork: IUnitOfWork; const AError: Exception);
begin
  if not AWork.IsActive then
    Exit;
  if (AError is EAccessForbidden) or (AError is ESessionDenied) then
    AWork.Commit
  else
    AWork.Rollback;
end;

end.
