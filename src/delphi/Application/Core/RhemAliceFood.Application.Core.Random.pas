unit RhemAliceFood.Application.Core.Random;

// Porta de aleatoriedade criptográfica para credenciais emitidas pelo servidor.

interface

type
  ISecureRandom = interface
    ['{9C0E5A74-2B1D-4F63-A8D5-7E3B91C4F206}']
    function Digits(const ACount: Integer): string;
  end;

implementation

end.
