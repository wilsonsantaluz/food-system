unit RhemAliceFood.Api.Operations.BackupController;

// Backup local (administração da instalação).
//   GET  /v1/establishments/{e}/backup            configuração + histórico + estado
//   PUT  /v1/establishments/{e}/backup/settings   salva diretório/agendamento/retenção
//   POST /v1/establishments/{e}/backup/run        inicia backup manual em segundo plano
// O agendamento e a execução pertencem ao serviço do Windows; o Desktop só configura e acompanha.

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TBackupController = class(TApiController)
  private
    procedure Read(Req: THorseRequest; Res: THorseResponse);
    procedure SaveSettings(Req: THorseRequest; Res: THorseResponse);
    procedure Run(Req: THorseRequest; Res: THorseResponse);
    procedure Restore(Req: THorseRequest; Res: THorseResponse);
    procedure Authorize(Req: THorseRequest);
  public
    procedure RegisterRoutes; override;
  end;

implementation

uses
  RhemAliceFood.Application.SelfService.AuthorizeBackup,
  System.SysUtils, System.JSON, System.IOUtils, RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext,
  RhemAliceFood.Domain.Core.Formats,
  RhemAliceFood.Application.SelfService.Ports,
  RhemAliceFood.Application.Operations.Ports;

const
  Base = '/v1/establishments/:establishment_id/backup';

function IntField(const AObject: TJSONObject; const AName: string): Integer;
var
  Value: TJSONValue;
begin
  Value := AObject.GetValue(AName);
  if not (Value is TJSONNumber) then
    raise EResourceValidation.Create('invalid_field:' + AName);
  Result := TJSONNumber(Value).AsInt;
end;

procedure TBackupController.Authorize(Req: THorseRequest);
var
  Context: TApiRequestContext;
begin
  Context := TApiRequestContext.Current(Req);
  TApiScope.Resolve<TAuthorizeBackup>(Req).Execute(BearerToken(Req),
    Req.Params['establishment_id'], Context.RequestId, Context.RemoteIp);
end;

procedure TBackupController.RegisterRoutes;
begin
  THorse.Get(Base, Read);
  THorse.Put(Base + '/settings', SaveSettings);
  THorse.Post(Base + '/run', Run);
  THorse.Post(Base + '/restore', Restore);
end;

procedure TBackupController.Read(Req: THorseRequest; Res: THorseResponse);
begin
  Authorize(Req);
  WriteJson(Res, 200, TApiScope.Resolve<TBackupControl>(Req).StateJson);
end;

procedure TBackupController.SaveSettings(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Settings: TBackupSettings;
  Error: string;
begin
  Authorize(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['enabled', 'directory', 'frequency', 'time', 'weekday', 'retention',
      'notify_on_failure']);
    Settings.Enabled := BoolField(Body, 'enabled');
    Settings.Directory := Trim(TextField(Body, 'directory'));
    Settings.Frequency := TextField(Body, 'frequency');
    Settings.Time := TextField(Body, 'time');
    Settings.Weekday := IntField(Body, 'weekday');
    Settings.Retention := IntField(Body, 'retention');
    Settings.NotifyOnFailure := BoolField(Body, 'notify_on_failure');
    if not TApiScope.Resolve<TBackupControl>(Req).ValidateSettings(Settings, Error) then
      raise EResourceValidation.Create('invalid_backup_settings');
    TDirectory.CreateDirectory(Settings.Directory);
    TApiScope.Resolve<TBackupControl>(Req).SaveSettings(Settings);
  finally
    Body.Free;
  end;
  WriteJson(Res, 200, TApiScope.Resolve<TBackupControl>(Req).StateJson);
end;

procedure TBackupController.Restore(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Folder, Error: string;
begin
  Authorize(Req);
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['folder']);
    Folder := Trim(TextField(Body, 'folder'));
  finally
    Body.Free;
  end;
  if not TApiScope.Resolve<TBackupControl>(Req).StartRestore(Folder, Error) then
    raise EResourceValidation.Create('restore_unavailable');
  WriteJson(Res, 202, TApiScope.Resolve<TBackupControl>(Req).StateJson);
end;

procedure TBackupController.Run(Req: THorseRequest; Res: THorseResponse);
var
  Error: string;
begin
  Authorize(Req);
  if not TApiScope.Resolve<TBackupControl>(Req).StartBackup('manual', Error) then
    raise EResourceValidation.Create('backup_busy');
  WriteJson(Res, 202, TApiScope.Resolve<TBackupControl>(Req).StateJson);
end;

end.
