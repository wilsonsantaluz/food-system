unit RhemAliceFood.Api.Core.RecordRoutes;

// Rotas REST de um cadastro servido por TRecordService (contrato HTTP comum a todos):
//   GET    <base>         ?page&page_size&active&q&sort + filtros declarados   200 envelope
//   POST   <base>         corpo = dados + active opcional                       201 Location/ETag
//   GET    <base>/:id                                                           200 ETag
//   PUT    <base>/:id     If-Match; corpo com active obrigatório                200 ETag
//   DELETE <base>/:id     If-Match opcional                                     204
// O escopo é o primeiro parâmetro da rota (:company_id ou :establishment_id).

interface

uses
  System.SysUtils, RhemAliceFood.Domain.Core.Entity;

type
  TRecordRoutes<TData: record; TEntity: TScopedEntity> = class
  private
    class function Service(const AReq: TObject; const AService: TClass): TObject; static;
  public
    // AService: classe registrada no escopo da requisição (Bootstrap.Services).
    // AReferences: filtros exatos por UUID; AChoices: filtros 'nome' ou 'nome=a,b,c'.
    class procedure Register(const ABase: string; const AService: TClass; const AReferences,
      AChoices: TArray<string>); static;
  end;

  TRecordRouteHelper = class
  public
    class function ScopeParam(const ABase: string): string; static;
  end;

  // Corpo JSON da requisição lido como DTO (o objeto JSON é liberado aqui).
  TRecordBody = class
  public
    class function ReadObject(const AReq: TObject): TObject; static;
    class function Read<T: record>(const AReq: TObject; const ARequireActive: Boolean): T; static;
  end;

implementation

uses
  System.JSON, Horse, Horse.Callback, RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Application.Core.Dto,
  RhemAliceFood.Application.Core.RecordService, RhemAliceFood.Api.Core.Http,
  RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Core.Resources, RhemAliceFood.Api.Core.Json;

class function TRecordRouteHelper.ScopeParam(const ABase: string): string;
begin
  if Pos(':establishment_id', ABase) > 0 then
    Result := 'establishment_id'
  else
    Result := 'company_id';
end;

class function TRecordBody.ReadObject(const AReq: TObject): TObject;
begin
  Result := ReadJsonObject(THorseRequest(AReq));
end;

class function TRecordBody.Read<T>(const AReq: TObject; const ARequireActive: Boolean): T;
var
  Json: TObject;
begin
  Json := ReadObject(AReq);
  try
    Result := TJson.Read<T>(TJSONObject(Json), ARequireActive);
  finally
    Json.Free;
  end;
end;

class function TRecordRoutes<TData, TEntity>.Service(const AReq: TObject; const AService: TClass): TObject;
begin
  Result := THorseRequest(AReq).Services.Resolve(AService);
  if not (Result is TRecordService<TData, TEntity>) then
    raise EInvalidOpException.Create('service_not_registered:' + AService.ClassName);
end;

class procedure TRecordRoutes<TData, TEntity>.Register(const ABase: string; const AService: TClass;
  const AReferences, AChoices: TArray<string>);
var
  Scope: string;
  References, Choices: TArray<string>;
  Handler: THorseCallbackRequestResponse;
  Key: TClass;
begin
  Scope := TRecordRouteHelper.ScopeParam(ABase);
  References := AReferences;
  Choices := AChoices;
  Key := AService;

  Handler :=
    procedure(Req: THorseRequest; Res: THorseResponse)
    var
      Query: TListQuery;
      Found: TListResult<TRecordDto<TData>>;
    begin
      Query := ReadListQuery(Req, References, Choices);
      Found := TRecordService<TData, TEntity>(Service(Req, Key)).List(RequestCaller(Req), RouteScope(Req, Scope),
        Query);
      WriteJson(Res, 200, ListEnvelope(TJson.FromArray<TRecordDto<TData>>(Found.Items), Query.Page,
        Query.PageSize, Found.Total));
    end;
  THorse.Get(ABase, Handler);

  Handler :=
    procedure(Req: THorseRequest; Res: THorseResponse)
    var
      Saved: TRecordDto<TData>;
    begin
      Saved := TRecordService<TData, TEntity>(Service(Req, Key)).Add(RequestCaller(Req), RouteScope(Req, Scope),
        TRecordBody.Read<TRecordInput<TData>>(Req, False));
      Res.AddHeader('Location', Req.RawWebRequest.PathInfo + '/' + Saved.Id);
      WriteEtag(Res, Saved.Version);
      WriteJson(Res, 201, TJson.From<TRecordDto<TData>>(Saved));
    end;
  THorse.Post(ABase, Handler);

  Handler :=
    procedure(Req: THorseRequest; Res: THorseResponse)
    var
      Found: TRecordDto<TData>;
    begin
      Found := TRecordService<TData, TEntity>(Service(Req, Key)).Get(RequestCaller(Req), RouteScope(Req, Scope),
        Req.Params['id']);
      WriteEtag(Res, Found.Version);
      WriteJson(Res, 200, TJson.From<TRecordDto<TData>>(Found));
    end;
  THorse.Get(ABase + '/:id', Handler);

  Handler :=
    procedure(Req: THorseRequest; Res: THorseResponse)
    var
      Expected: Integer;
      Saved: TRecordDto<TData>;
    begin
      Expected := ReadIfMatch(Req);
      Saved := TRecordService<TData, TEntity>(Service(Req, Key)).Change(RequestCaller(Req), RouteScope(Req, Scope),
        Req.Params['id'], TRecordBody.Read<TRecordInput<TData>>(Req, True), Expected);
      WriteEtag(Res, Saved.Version);
      WriteJson(Res, 200, TJson.From<TRecordDto<TData>>(Saved));
    end;
  THorse.Put(ABase + '/:id', Handler);

  Handler :=
    procedure(Req: THorseRequest; Res: THorseResponse)
    var
      Expected: Integer;
    begin
      Expected := ReadIfMatch(Req);
      TRecordService<TData, TEntity>(Service(Req, Key)).Remove(RequestCaller(Req), RouteScope(Req, Scope),
        Req.Params['id'], Expected);
      WriteNoContent(Res);
    end;
  THorse.Delete(ABase + '/:id', Handler);
end;

end.
