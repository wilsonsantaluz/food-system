unit RhemAliceFood.Api.Controllers.Base;

// Base dos controllers HTTP (equivalente a ControllerBase do ASP.NET).
// O servidor pergunta a cada controller, em ordem, se ele atende a rota.
// Controllers não guardam estado de requisição: cada chamada pede à sua factory
// um serviço novo (escopo da requisição) e o libera no fim.
// Erros são levantados como exceções; o servidor as converte em respostas HTTP.

interface

uses
  IdCustomHTTPServer;

type
  TApiController = class abstract
  public
    // True quando a rota pertence a este controller (a resposta já foi escrita).
    function Handle(ARequest: TIdHTTPRequestInfo; AResponse: TIdHTTPResponseInfo;
      const ARequestId: string): Boolean; virtual; abstract;
  end;

implementation

end.
