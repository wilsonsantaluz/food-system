unit RhemAliceFood.Desktop.Core.Tasks;

// Execução de chamadas fora da thread da tela, atrás de uma interface para que os controllers
// sejam testados de forma síncrona, sem janela.

interface

uses
  System.SysUtils;

type
  ITaskRunner = interface
    ['{7E3A9C51-4B80-4D26-9F17-5C2D8E6A1B04}']
    // AWork roda fora da tela; ADone recebe '' ou a mensagem de erro, já na thread da tela.
    // Falso quando há uma operação em andamento (nada é executado).
    function Run(const AWork: TProc; const ADone: TProc<string>): Boolean;
  end;

function NewTaskRunner: ITaskRunner;
// Para consultas de tela: um pedido feito durante outro roda em seguida, em vez de ser ignorado.
function NewLookupRunner: ITaskRunner;

implementation

uses
  System.JSON, RhemAliceFood.Desktop.Core.Api;

type
  TApiTaskRunner = class(TInterfacedObject, ITaskRunner)
  private
    FRunner: TApiRunner;
  public
    constructor Create;
    destructor Destroy; override;
    function Run(const AWork: TProc; const ADone: TProc<string>): Boolean;
  end;

constructor TApiTaskRunner.Create;
begin
  inherited Create;
  FRunner := TApiRunner.Create(nil);
end;

destructor TApiTaskRunner.Destroy;
begin
  FRunner.Free;
  inherited;
end;

function TApiTaskRunner.Run(const AWork: TProc; const ADone: TProc<string>): Boolean;
var
  Work: TProc;
  Done: TProc<string>;
begin
  Work := AWork;
  Done := ADone;
  Result := FRunner.Run(
    function: TJSONValue
    begin
      Work();
      Result := nil;
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      Done(AError);
    end);
end;

function NewTaskRunner: ITaskRunner;
begin
  Result := TApiTaskRunner.Create;
end;

function NewLookupRunner: ITaskRunner;
var
  Runner: TApiTaskRunner;
begin
  Runner := TApiTaskRunner.Create;
  Runner.FRunner.KeepLatest := True;
  Result := Runner;
end;

end.
