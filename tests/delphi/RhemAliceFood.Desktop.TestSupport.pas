unit RhemAliceFood.Desktop.TestSupport;

// Execução síncrona dos comandos de tela: os controllers são testados sem janela nem thread.

interface

uses
  System.SysUtils, RhemAliceFood.Desktop.Core.Tasks;

type
  TImmediateRunner = class(TInterfacedObject, ITaskRunner)
  public
    function Run(const AWork: TProc; const ADone: TProc<string>): Boolean;
  end;

implementation

function TImmediateRunner.Run(const AWork: TProc; const ADone: TProc<string>): Boolean;
var
  Error: string;
begin
  Error := '';
  try
    AWork();
  except
    on E: Exception do
      Error := E.Message;
  end;
  ADone(Error);
  Result := True;
end;

end.
