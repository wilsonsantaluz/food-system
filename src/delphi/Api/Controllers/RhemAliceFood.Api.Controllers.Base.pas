unit RhemAliceFood.Api.Controllers.Base;

// Base dos controllers HTTP (equivalente a ControllerBase + MapControllers do ASP.NET Core).
// Cada controller registra as próprias rotas no Horse (verbo + caminho + método handler).
// Handlers não guardam estado de requisição: obtêm o contexto (TApiRequestContext) e os
// serviços do escopo da requisição por TApiScope.Resolve<T>(Req); o Horse os libera no fim.
// Erros são levantados como exceções; o middleware de erros os converte em respostas HTTP.

interface

type
  TApiController = class abstract
  public
    procedure RegisterRoutes; virtual; abstract;
  end;

implementation

end.
