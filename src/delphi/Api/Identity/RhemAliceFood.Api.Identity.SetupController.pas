unit RhemAliceFood.Api.Identity.SetupController;

// Primeira execução (como no Consumer: o sistema se prepara sozinho):
//   GET  /v1/setup                    {administrator_required} (sem sessão)
//   POST /v1/setup/administrator      {login, display_name, password} -> 201 {id}
// Criar o administrador inicial só é aceito da própria máquina do servidor (endereço de
// loopback real da conexão, sem considerar proxy) e só enquanto não existir nenhum usuário.
// Depois disso a rota responde 409 bootstrap_already_consumed. O banco é criado e migrado pelo
// servidor ao iniciar; o Desktop consulta esta rota e mostra a janela "Criar administrador".

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TSetupController = class(TApiController)
  private
    procedure Status(Req: THorseRequest; Res: THorseResponse);
    procedure CreateAdministrator(Req: THorseRequest; Res: THorseResponse);
  public
    procedure RegisterRoutes; override;
  end;

implementation

uses
  System.SysUtils, System.JSON, RhemAliceFood.Application.Identity.BootstrapAdministrator, RhemAliceFood.Api.Core.Http,
  RhemAliceFood.Api.Core.RequestContext;

function IsLoopback(const AAddress: string): Boolean;
begin
  Result := (AAddress = '127.0.0.1') or (AAddress = '::1') or AAddress.StartsWith('127.') or
    SameText(AAddress, '::ffff:127.0.0.1');
end;

procedure TSetupController.RegisterRoutes;
begin
  THorse.Get('/v1/setup', Status);
  THorse.Post('/v1/setup/administrator', CreateAdministrator);
end;

procedure TSetupController.Status(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
begin
  Body := TJSONObject.Create;
  Body.AddPair('administrator_required',
    TJSONBool.Create(TApiScope.Resolve<TBootstrapAdministrator>(Req).Available));
  WriteJson(Res, 200, Body);
end;

procedure TSetupController.CreateAdministrator(Req: THorseRequest; Res: THorseResponse);
var
  Context: TApiRequestContext;
  Json, Body: TJSONObject;
  Login, DisplayName, Password, Id: string;

  function Text(const AName: string): string;
  var
    Value: TJSONValue;
  begin
    Value := Json.GetValue(AName);
    if not (Value is TJSONString) then
      raise EApiBadRequest.Create('invalid_' + AName);
    Result := Value.Value;
  end;

begin
  // Endereço real da conexão (não o X-Forwarded-For): só quem está no servidor cria o primeiro acesso.
  if not IsLoopback(Req.RawWebRequest.RemoteAddr) then
    raise EApiForbidden.Create('setup_local_only');
  Context := TApiRequestContext.Current(Req);
  Json := ReadJsonObject(Req);
  try
    Login := Text('login');
    DisplayName := Text('display_name');
    Password := Text('password');
  finally
    Json.Free;
  end;
  try
    Id := TApiScope.Resolve<TBootstrapAdministrator>(Req).Execute(Login, DisplayName, Password, Context.RequestId);
  finally
    Password := '';
  end;
  Body := TJSONObject.Create;
  Body.AddPair('id', Id);
  WriteJson(Res, 201, Body);
end;

end.
