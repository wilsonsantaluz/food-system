unit RhemAliceFood.Desktop.Identity.Controllers;

// Primeiro administrador e recuperação de senha. A resposta do pedido de código é sempre
// genérica, sem revelar se o login existe.

interface

uses
  System.SysUtils, System.JSON, RhemAliceFood.Desktop.Core.Tasks, RhemAliceFood.Desktop.Identity.Gateway;

type
  TFirstAdminController = class
  private
    FTasks: ITaskRunner;
    FGateway: TFunc<IIdentityGateway>;
    FBusy: Boolean;
  public
    OnStatus: TProc<string>;
    OnBusy: TProc<Boolean>;
    // Login criado.
    OnCreated: TProc<string>;
    constructor Create(const ATasks: ITaskRunner; const AGateway: TFunc<IIdentityGateway>);
    destructor Destroy; override;
    // EFieldError nas chaves 'login', 'name', 'password' e 'repeat'.
    procedure CreateAdministrator(const ALogin, AName, APassword, ARepeat: string);
  end;

  TPasswordRecoveryController = class
  private
    FTasks: ITaskRunner;
    FGateway: TFunc<IIdentityGateway>;
    procedure Send(const ACall: TProc<IIdentityGateway>; const AFailed, ADone: string; const AAfter: TProc);
  public
    OnStatus: TProc<string>;
    OnBusy: TProc<Boolean>;
    // Senha trocada: a view limpa os campos.
    OnReset: TProc;
    constructor Create(const ATasks: ITaskRunner; const AGateway: TFunc<IIdentityGateway>);
    destructor Destroy; override;
    procedure RequestCode(const ALogin: string);
    procedure Reset(const AToken, APassword, AConfirm: string);
  end;

// Servidor antigo ou indisponível: False (a tela de acesso mostra o problema).
function AdministratorRequired(const AGateway: IIdentityGateway): Boolean;

implementation

uses
  RhemAliceFood.Desktop.Core.Fields;

function AdministratorRequired(const AGateway: IIdentityGateway): Boolean;
begin
  try
    Result := AGateway.AdministratorRequired;
  except
    Result := False;
  end;
end;

function Pairs(const ANames, AValues: array of string): string;
var
  Body: TJSONObject;
  I: Integer;
begin
  Body := TJSONObject.Create;
  try
    for I := 0 to High(ANames) do
      Body.AddPair(ANames[I], AValues[I]);
    Result := Body.ToJSON;
  finally
    Body.Free;
  end;
end;

{ TFirstAdminController }

constructor TFirstAdminController.Create(const ATasks: ITaskRunner; const AGateway: TFunc<IIdentityGateway>);
begin
  inherited Create;
  FTasks := ATasks;
  FGateway := AGateway;
end;

destructor TFirstAdminController.Destroy;
begin
  FTasks := nil;
  inherited;
end;

procedure TFirstAdminController.CreateAdministrator(const ALogin, AName, APassword, ARepeat: string);
var
  Gateway: IIdentityGateway;
  Check: TFieldCheck;
  Login, Body: string;
begin
  Gateway := FGateway();
  if (Gateway = nil) or FBusy then
    Exit;
  Check := Default(TFieldCheck);
  if Trim(ALogin) = '' then
    Check.Fail('login', 'Informe o login.')
  else if Trim(AName) = '' then
    Check.Fail('name', 'Informe o nome.')
  else if Length(APassword) < 6 then
    Check.Fail('password', 'Mínimo de 6 caracteres.')
  else if APassword <> ARepeat then
    Check.Fail('repeat', 'As senhas não conferem.');
  Check.Done;
  Login := Trim(ALogin);
  Body := Pairs(['login', 'display_name', 'password'], [Login, Trim(AName), APassword]);
  FBusy := True;
  OnStatus('Criando o administrador...');
  OnBusy(True);
  FTasks.Run(
    procedure
    begin
      Gateway.CreateAdministrator(Body);
    end,
    procedure(AError: string)
    begin
      FBusy := False;
      OnBusy(False);
      if AError <> '' then
        OnStatus(AError)
      else
        OnCreated(Login);
    end);
end;

{ TPasswordRecoveryController }

constructor TPasswordRecoveryController.Create(const ATasks: ITaskRunner;
  const AGateway: TFunc<IIdentityGateway>);
begin
  inherited Create;
  FTasks := ATasks;
  FGateway := AGateway;
end;

destructor TPasswordRecoveryController.Destroy;
begin
  FTasks := nil;
  inherited;
end;

procedure TPasswordRecoveryController.Send(const ACall: TProc<IIdentityGateway>; const AFailed, ADone: string;
  const AAfter: TProc);
var
  Gateway: IIdentityGateway;
  Call: TProc<IIdentityGateway>;
  Failed, Done: string;
  After: TProc;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Call := ACall;
  Failed := AFailed;
  Done := ADone;
  After := AAfter;
  OnBusy(True);
  if not FTasks.Run(
    procedure
    begin
      Call(Gateway);
    end,
    procedure(AError: string)
    begin
      OnBusy(False);
      if AError <> '' then
      begin
        OnStatus(Failed + AError);
        Exit;
      end;
      OnStatus(Done);
      if Assigned(After) then
        After();
    end) then
    OnBusy(False);
end;

procedure TPasswordRecoveryController.RequestCode(const ALogin: string);
var
  Body: string;
begin
  if Trim(ALogin) = '' then
  begin
    OnStatus('Informe seu login.');
    Exit;
  end;
  Body := Pairs(['login'], [Trim(ALogin)]);
  OnStatus('Solicitando o código...');
  Send(
    procedure(AGateway: IIdentityGateway)
    begin
      AGateway.ForgotPassword(Body);
    end, 'Não foi possível solicitar: ',
    'Se o usuário existir e tiver e-mail cadastrado, o código será enviado. ' +
    'Peça ao administrador se não houver e-mail.', nil);
end;

procedure TPasswordRecoveryController.Reset(const AToken, APassword, AConfirm: string);
var
  Body: string;
begin
  if Trim(AToken) = '' then
  begin
    OnStatus('Informe o código recebido por e-mail.');
    Exit;
  end;
  if APassword <> AConfirm then
  begin
    OnStatus('As senhas não coincidem.');
    Exit;
  end;
  Body := Pairs(['token', 'new_password'], [Trim(AToken), APassword]);
  OnStatus('Alterando a senha...');
  Send(
    procedure(AGateway: IIdentityGateway)
    begin
      AGateway.ResetPassword(Body);
    end, 'Não foi possível alterar: ', 'Senha alterada. Feche esta janela e entre com a nova senha.',
    procedure
    begin
      OnReset();
    end);
end;

end.
