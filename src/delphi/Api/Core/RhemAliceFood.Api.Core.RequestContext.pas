unit RhemAliceFood.Api.Core.RequestContext;

// Contexto por requisição (equivalente ao HttpContext do ASP.NET Core), guardado no
// mecanismo de escopo do próprio Horse (THorseRequest.Services): é criado pelo primeiro
// middleware e liberado pelo Horse ao fim da requisição, inclusive após exceções.
//
// Também é por Req.Services que os controllers obtêm os serviços de aplicação do escopo
// da requisição. A Composition Root registra factories preguiçosas (AddFactory): o serviço
// (com seu TAppDbContext/conexão próprios) só nasce se a rota o usar e é liberado pelo Horse.
// Não há estado de usuário global nem threadvar.

interface

uses
  System.SysUtils, Horse, RhemAliceFood.Application.Core.Service;

type
  TApiRequestContext = class
  private
    FRequestId: string;
    FRemoteIp: string;
    FStartedAt: UInt64;
    FSecure: Boolean;
  public
    constructor Create(const ARemoteIp: string; const ASecure: Boolean = False);
    property RequestId: string read FRequestId;
    // IP do cliente (X-Forwarded-For somente com TrustProxy).
    property RemoteIp: string read FRemoteIp;
    property StartedAt: UInt64 read FStartedAt;
    // Chegou por HTTPS: TLS no próprio HTTP.sys (Fase 9.6) ou X-Forwarded-Proto=https com TrustProxy.
    property Secure: Boolean read FSecure;
    class function Current(const ARequest: THorseRequest): TApiRequestContext; static;
  end;

  TApiScope = class
  public
    // Serviço registrado pela Composition Root para esta requisição. Pertence ao Horse.
    class function Resolve<T: class>(const ARequest: THorseRequest): T; static;
  end;

// Quem chama o serviço de aplicação: token Bearer, id da requisição e IP de origem.
function RequestCaller(const ARequest: THorseRequest): TCaller;

implementation

uses
  Winapi.Windows, RhemAliceFood.Api.Core.Http;

function RequestCaller(const ARequest: THorseRequest): TCaller;
var
  Context: TApiRequestContext;
begin
  Context := TApiRequestContext.Current(ARequest);
  Result := TCaller.Create(BearerToken(ARequest), Context.RequestId, Context.RemoteIp);
end;

constructor TApiRequestContext.Create(const ARemoteIp: string; const ASecure: Boolean);
var
  Id: TGUID;
begin
  inherited Create;
  CreateGUID(Id);
  FRequestId := GUIDToString(Id);
  FRemoteIp := ARemoteIp;
  FSecure := ASecure;
  FStartedAt := GetTickCount64;
end;

class function TApiRequestContext.Current(const ARequest: THorseRequest): TApiRequestContext;
begin
  Result := TApiRequestContext(ARequest.Services.Resolve(TApiRequestContext));
  if Result = nil then
    raise EInvalidOpException.Create('request_context_missing');
end;

class function TApiScope.Resolve<T>(const ARequest: THorseRequest): T;
var
  Instance: TObject;
begin
  Instance := ARequest.Services.Resolve(T);
  if not (Instance is T) then
    raise EInvalidOpException.Create('service_not_registered:' + T.ClassName);
  Result := T(Instance);
end;

end.
