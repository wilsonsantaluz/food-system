unit RhemAliceFood.Api.Operations.SupportController;

// Chamados de suporte. Qualquer sessão válida abre e acompanha os chamados da instalação.
//   GET  /v1/support/tickets                  {tickets[]}
//   POST /v1/support/tickets                  {title, description, contact, establishment,
//                                              include_logs, attachments[{name, content}]}
//   POST /v1/support/tickets/{id}/messages    {body}
// Sem acesso ao serviço remoto: 503 {error: support_unavailable, package_file}.

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TSupportController = class(TApiController)
  private
    procedure List(Req: THorseRequest; Res: THorseResponse);
    procedure Open(Req: THorseRequest; Res: THorseResponse);
    procedure Reply(Req: THorseRequest; Res: THorseResponse);
  public
    procedure RegisterRoutes; override;
  end;

implementation

uses
  System.SysUtils, System.JSON, RhemAliceFood.Application.Core.Access,
  RhemAliceFood.Application.Operations.Ports, RhemAliceFood.Application.Identity.AuthenticateSession,
  RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext;

function Author(const ARequest: THorseRequest): string;
var
  Context: TApiRequestContext;
begin
  Context := TApiRequestContext.Current(ARequest);
  Result := TApiScope.Resolve<TAuthenticateSession>(ARequest)
    .Authenticate(BearerToken(ARequest), Context.RemoteIp, Context.RequestId).DisplayName;
end;

procedure Unavailable(const AResponse: THorseResponse; const AError: ESupportUnavailable);
var
  Body: TJSONObject;
begin
  Body := TJSONObject.Create;
  Body.AddPair('error', 'support_unavailable');
  Body.AddPair('package_file', AError.PackageFile);
  WriteJson(AResponse, 503, Body);
end;

procedure TSupportController.RegisterRoutes;
begin
  THorse.Get('/v1/support/tickets', List);
  THorse.Post('/v1/support/tickets', Open);
  THorse.Post('/v1/support/tickets/:ticket_id/messages', Reply);
end;

procedure TSupportController.List(Req: THorseRequest; Res: THorseResponse);
begin
  Author(Req);
  try
    WriteJson(Res, 200, TApiScope.Resolve<TSupportDesk>(Req).Tickets);
  except
    on E: ESupportUnavailable do
      Unavailable(Res, E);
  end;
end;

procedure TSupportController.Open(Req: THorseRequest; Res: THorseResponse);
var
  Name: string;
  Body: TJSONObject;
begin
  Name := Author(Req);
  Body := ReadJsonObject(Req, MaxSupportBytes);
  try
    if (Trim(Body.GetValue<string>('title', '')) = '') then
      raise EApiBadRequest.Create('required_field:title');
    if (Trim(Body.GetValue<string>('description', '')) = '') then
      raise EApiBadRequest.Create('required_field:description');
    try
      WriteJson(Res, 201, TApiScope.Resolve<TSupportDesk>(Req).Open(Name, Body));
    except
      on E: ESupportUnavailable do
        Unavailable(Res, E);
    end;
  finally
    Body.Free;
  end;
end;

procedure TSupportController.Reply(Req: THorseRequest; Res: THorseResponse);
var
  Name, Text: string;
  Ticket: Integer;
  Body: TJSONObject;
begin
  Name := Author(Req);
  if not TryStrToInt(Req.Params['ticket_id'], Ticket) or (Ticket < 1) then
    raise EApiNotFound.Create('not_found');
  Body := ReadJsonObject(Req);
  try
    Text := Trim(Body.GetValue<string>('body', ''));
  finally
    Body.Free;
  end;
  if Text = '' then
    raise EApiBadRequest.Create('required_field:body');
  try
    WriteJson(Res, 201, TApiScope.Resolve<TSupportDesk>(Req).Reply(Ticket, Name, Text));
  except
    on E: ESupportUnavailable do
      Unavailable(Res, E);
  end;
end;

end.
