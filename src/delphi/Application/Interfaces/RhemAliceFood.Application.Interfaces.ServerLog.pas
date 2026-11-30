unit RhemAliceFood.Application.Interfaces.ServerLog;

// Log operacional do servidor (requisições, inicialização, falhas). Nunca recebe corpo,
// senha, token, hash nem conteúdo do banco. Implementações devem ser thread-safe.

interface

type
  IServerLog = interface
    ['{6B0E7C55-3C5B-4B6E-9D0B-2E8F7A1C4D21}']
    procedure Info(const AMessage: string);
    procedure Error(const AMessage: string);
    // Uma linha por requisição HTTP; somente arquivo (sem eco no console).
    procedure Request(const AMessage: string);
  end;

implementation

end.
