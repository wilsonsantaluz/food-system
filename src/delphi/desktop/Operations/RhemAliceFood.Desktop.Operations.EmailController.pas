unit RhemAliceFood.Desktop.Operations.EmailController;

// Configuração de SMTP e teste de envio. A senha nunca volta do servidor.

interface

uses
  System.SysUtils, System.JSON, RhemAliceFood.Desktop.Core.Tasks, RhemAliceFood.Desktop.Operations.Gateway;

type
  TEmailSettings = record
    Enabled, HasPassword: Boolean;
    Host, Port, Security, Username, Password, FromName, FromEmail, NotifyEmail: string;
  end;

  TEmailController = class
  private
    FTasks: ITaskRunner;
    FGateway: TFunc<IOperationsGateway>;
    procedure Request(const ACall: TFunc<IOperationsGateway, TJSONObject>; const AFailed: string;
      const ADone: TProc<TJSONObject>);
    procedure ShowState(const AState: TJSONObject);
  public
    OnStatus: TProc<string>;
    OnBusy: TProc<Boolean>;
    OnSettings: TProc<TEmailSettings>;
    constructor Create(const ATasks: ITaskRunner; const AGateway: TFunc<IOperationsGateway>);
    destructor Destroy; override;
    procedure Load;
    procedure Save(const ASettings: TEmailSettings);
    // Envia para o e-mail de notificação, ou para o remetente.
    procedure Test(const ANotifyEmail, AFromEmail: string);
  end;

const
  SecurityCodes: array[0..2] of string = ('starttls', 'tls', 'none');

implementation

uses
  RhemAliceFood.Desktop.Core.Api;

constructor TEmailController.Create(const ATasks: ITaskRunner; const AGateway: TFunc<IOperationsGateway>);
begin
  inherited Create;
  FTasks := ATasks;
  FGateway := AGateway;
end;

destructor TEmailController.Destroy;
begin
  FTasks := nil;
  inherited;
end;

procedure TEmailController.ShowState(const AState: TJSONObject);
var
  Settings: TEmailSettings;
begin
  Settings := Default(TEmailSettings);
  Settings.Enabled := JsonBool(AState, 'enabled');
  Settings.HasPassword := JsonBool(AState, 'has_password');
  Settings.Host := JsonText(AState, 'host');
  Settings.Port := IntToStr(JsonInt(AState, 'port', 587));
  Settings.Security := JsonText(AState, 'security');
  Settings.Username := JsonText(AState, 'username');
  Settings.FromName := JsonText(AState, 'from_name');
  Settings.FromEmail := JsonText(AState, 'from_email');
  Settings.NotifyEmail := JsonText(AState, 'notify_email');
  OnSettings(Settings);
end;

procedure TEmailController.Request(const ACall: TFunc<IOperationsGateway, TJSONObject>; const AFailed: string;
  const ADone: TProc<TJSONObject>);
var
  Gateway: IOperationsGateway;
  Call: TFunc<IOperationsGateway, TJSONObject>;
  Done: TProc<TJSONObject>;
  Failed: string;
  Data: TJSONObject;
begin
  Gateway := FGateway();
  if Gateway = nil then
  begin
    OnStatus('Entre e selecione o estabelecimento para configurar o e-mail.');
    Exit;
  end;
  Call := ACall;
  Done := ADone;
  Failed := AFailed;
  Data := nil;
  OnBusy(True);
  if not FTasks.Run(
    procedure
    begin
      Data := Call(Gateway);
    end,
    procedure(AError: string)
    begin
      try
        OnBusy(False);
        if AError <> '' then
          OnStatus(Failed + AError)
        else
          Done(Data);
      finally
        FreeAndNil(Data);
      end;
    end) then
    OnBusy(False);
end;

procedure TEmailController.Load;
begin
  Request(
    function(AGateway: IOperationsGateway): TJSONObject
    begin
      Result := AGateway.EmailSettings;
    end, 'Não foi possível carregar: ',
    procedure(AState: TJSONObject)
    begin
      ShowState(AState);
      OnStatus('Configuração carregada. A senha armazenada nunca é exibida.');
    end);
end;

procedure TEmailController.Save(const ASettings: TEmailSettings);
var
  Port: Integer;
  Body: TJSONObject;
  Text: string;
begin
  if not TryStrToInt(Trim(ASettings.Port), Port) then
  begin
    OnStatus('Porta SMTP inválida.');
    Exit;
  end;
  Body := TJSONObject.Create;
  try
    Body.AddPair('enabled', TJSONBool.Create(ASettings.Enabled))
      .AddPair('host', Trim(ASettings.Host))
      .AddPair('port', TJSONNumber.Create(Port))
      .AddPair('security', ASettings.Security)
      .AddPair('username', Trim(ASettings.Username))
      .AddPair('password', ASettings.Password)
      .AddPair('from_name', Trim(ASettings.FromName))
      .AddPair('from_email', Trim(ASettings.FromEmail))
      .AddPair('notify_email', Trim(ASettings.NotifyEmail));
    Text := Body.ToJSON;
  finally
    Body.Free;
  end;
  Request(
    function(AGateway: IOperationsGateway): TJSONObject
    begin
      Result := AGateway.SaveEmailSettings(Text);
    end, 'Não foi possível salvar: ',
    procedure(AState: TJSONObject)
    begin
      ShowState(AState);
      OnStatus('Configuração de e-mail salva.');
    end);
end;

procedure TEmailController.Test(const ANotifyEmail, AFromEmail: string);
var
  Address, Text: string;
  Body: TJSONObject;
begin
  Address := Trim(ANotifyEmail);
  if Address = '' then
    Address := Trim(AFromEmail);
  if Address = '' then
  begin
    OnStatus('Informe o e-mail de notificação ou o remetente para testar.');
    Exit;
  end;
  Body := TJSONObject.Create.AddPair('to_email', Address);
  try
    Text := Body.ToJSON;
  finally
    Body.Free;
  end;
  OnStatus('Enviando mensagem de teste para ' + Address + '...');
  Request(
    function(AGateway: IOperationsGateway): TJSONObject
    begin
      Result := AGateway.TestEmail(Text);
    end, 'Teste falhou: ',
    procedure(AResult: TJSONObject)
    begin
      if JsonBool(AResult, 'ok') then
        OnStatus('Mensagem de teste enviada para ' + Address + '.')
      else
        OnStatus('Teste falhou: ' + JsonText(AResult, 'message'));
    end);
end;

end.
