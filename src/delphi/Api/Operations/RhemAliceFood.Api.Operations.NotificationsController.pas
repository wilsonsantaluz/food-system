unit RhemAliceFood.Api.Operations.NotificationsController;

// SMTP e fila de e-mails (administração): GET/PUT da configuração, teste real de envio e
// histórico resumido. A senha é cifrada com DPAPI e nunca volta na resposta.

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TNotificationsController = class(TApiController)
  private
    procedure ReadSmtp(Req: THorseRequest; Res: THorseResponse);
    procedure SaveSmtp(Req: THorseRequest; Res: THorseResponse);
    procedure TestSmtp(Req: THorseRequest; Res: THorseResponse);
    procedure Queue(Req: THorseRequest; Res: THorseResponse);
    procedure Authorize(Req: THorseRequest);
  public
    procedure RegisterRoutes; override;
  end;

implementation

uses
  RhemAliceFood.Application.SelfService.AuthorizeBackup,
  System.SysUtils, System.StrUtils, System.JSON, RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext,
  RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Application.SelfService.Ports,
  RhemAliceFood.Application.Operations.Ports;

const
  Base = '/v1/establishments/:establishment_id/notifications';

function OptionalText(const AObject: TJSONObject; const AName: string): string;
var
  Value: TJSONValue;
begin
  Value := AObject.GetValue(AName);
  if (Value = nil) or (Value is TJSONNull) then Exit('');
  if not (Value is TJSONString) then
    raise EResourceValidation.Create('invalid_field:' + AName);
  Result := Value.Value;
end;

procedure TNotificationsController.Authorize(Req: THorseRequest);
var
  Context: TApiRequestContext;
begin
  Context := TApiRequestContext.Current(Req);
  TApiScope.Resolve<TAuthorizeBackup>(Req).Execute(BearerToken(Req),
    Req.Params['establishment_id'], Context.RequestId, Context.RemoteIp);
end;

procedure TNotificationsController.RegisterRoutes;
begin
  THorse.Get(Base + '/smtp', ReadSmtp);
  THorse.Put(Base + '/smtp', SaveSmtp);
  THorse.Post(Base + '/smtp/test', TestSmtp);
  THorse.Get(Base + '/queue', Queue);
end;

procedure TNotificationsController.ReadSmtp(Req: THorseRequest; Res: THorseResponse);
begin
  Authorize(Req);
  WriteJson(Res, 200, TApiScope.Resolve<TMailControl>(Req).SettingsJson);
end;

procedure TNotificationsController.SaveSmtp(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Settings: TSmtpSettings;
  Error: string;
begin
  Authorize(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['enabled', 'host', 'port', 'security', 'username', 'password',
      'from_name', 'from_email', 'notify_email']);
    Settings := TApiScope.Resolve<TMailControl>(Req).LoadSettings;
    Settings.Enabled := BoolField(Body, 'enabled');
    Settings.Host := Trim(TextField(Body, 'host'));
    if not (Body.GetValue('port') is TJSONNumber) then
      raise EResourceValidation.Create('invalid_field:port');
    Settings.Port := TJSONNumber(Body.GetValue('port')).AsInt;
    Settings.Security := TextField(Body, 'security');
    Settings.Username := Trim(OptionalText(Body, 'username'));
    // Senha vazia no editor significa "manter a atual"; nunca volta para a tela.
    if OptionalText(Body, 'password') <> '' then Settings.Password := OptionalText(Body, 'password');
    Settings.FromName := Trim(TextField(Body, 'from_name'));
    Settings.FromEmail := Trim(TextField(Body, 'from_email'));
    Settings.NotifyEmail := Trim(OptionalText(Body, 'notify_email'));
    if not TApiScope.Resolve<TMailControl>(Req).ValidateSettings(Settings, Error) then
      raise EResourceValidation.Create('invalid_smtp_settings');
    TApiScope.Resolve<TMailControl>(Req).SaveSettings(Settings);
  finally
    Body.Free;
  end;
  WriteJson(Res, 200, TApiScope.Resolve<TMailControl>(Req).SettingsJson);
end;

procedure TNotificationsController.TestSmtp(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  ToEmail, Error: string;
  Ok: Boolean;
  Response: TJSONObject;
begin
  Authorize(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['to_email']);
    ToEmail := Trim(TextField(Body, 'to_email'));
  finally
    Body.Free;
  end;
  Ok := TApiScope.Resolve<TMailControl>(Req).SendTest(ToEmail, Error);
  Response := TJSONObject.Create;
  Response.AddPair('ok', TJSONBool.Create(Ok));
  if Ok then Response.AddPair('message', 'Mensagem de teste enviada.')
  else Response.AddPair('message', Error);
  if Ok then WriteJson(Res, 200, Response) else WriteJson(Res, 422, Response);
end;

procedure TNotificationsController.Queue(Req: THorseRequest; Res: THorseResponse);
var
  Items: TJSONArray;
  Row: TJSONObject;
  Result_: TJSONArray;
  I: Integer;
begin
  Authorize(Req);
  Items := TApiScope.Resolve<TMailControl>(Req).QueueJson;
  try
    Result_ := TJSONArray.Create;
    for I := 0 to Items.Count - 1 do
      if Items.Items[I] is TJSONObject then
      begin
        Row := TJSONObject(Items.Items[I]);
        Result_.AddElement(TJSONObject.Create
          .AddPair('id', Row.GetValue('id').Value)
          .AddPair('to_email', Row.GetValue('to_email').Value)
          .AddPair('subject', Row.GetValue('subject').Value)
          .AddPair('kind', Row.GetValue('kind').Value)
          .AddPair('status', Row.GetValue('status').Value)
          .AddPair('attempts', TJSONValue(Row.GetValue('attempts').Clone))
          .AddPair('created_at', Row.GetValue('created_at').Value)
          .AddPair('last_error', Row.GetValue('last_error').Value));
      end;
    WriteJson(Res, 200, TJSONObject.Create.AddPair('data', Result_));
  finally
    Items.Free;
  end;
end;

end.
