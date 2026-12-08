unit RhemAliceFood.Desktop.Shell.Controllers;

// Sessão (contextos e encerramento), acesso (login) e vigia dos chamados das mesas.

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.Generics.Collections,
  RhemAliceFood.Desktop.Core.Tasks, RhemAliceFood.Desktop.Core.Http, RhemAliceFood.Desktop.Core.SessionClient,
  RhemAliceFood.Desktop.Shell.Gateway, RhemAliceFood.Desktop.SelfService.Gateway;

type
  TSessionController = class
  private
    FTasks: ITaskRunner;
    FGateway: TFunc<IShellGateway>;
  public
    OnStatus: TProc<string>;
    // Token e contextos; o ouvinte passa a ser dono de uma cópia que fizer.
    OnContexts: TProc<string, TJSONObject>;
    constructor Create(const ATasks: ITaskRunner; const AGateway: TFunc<IShellGateway>);
    destructor Destroy; override;
    procedure LoadContexts(const AToken: string);
    // Revoga em segundo plano; falha não impede o encerramento local.
    procedure SignOut(const AToken: string);
  end;

  TLoginController = class
  private
    FTasks: ITaskRunner;
    FIdentity: IIdentityClient;
    FHealth: IHealthClient;
    FBusy: Boolean;
  public
    OnMessage: TProc<string>;
    OnBusy: TProc<Boolean>;
    OnServer: TProc<Boolean>;
    OnSignedIn: TProc<string>;
    OnRejected: TProc;
    constructor Create(const ATasks: ITaskRunner; const AIdentity: IIdentityClient; const AHealth: IHealthClient);
    destructor Destroy; override;
    procedure CheckServer;
    // False quando nada foi enviado (campos vazios ou operação em andamento).
    function SignIn(const ALogin, APassword: string): Boolean;
    property Busy: Boolean read FBusy;
  end;

  TRequestsState = record
    Pending: Integer;
    // Texto do chamado novo ('' = nenhum novo) e do mais recente aguardando.
    Fresh, Latest: string;
  end;

  TRequestsController = class
  private
    FTasks: ITaskRunner;
    FGateway: TFunc<ISelfServiceGateway>;
    FKnown: TStringList;
  public
    // Estado e texto da coluna "Chamado" por mesa (válido só durante o evento).
    OnRequests: TProc<TRequestsState, TDictionary<string, string>>;
    constructor Create(const ATasks: ITaskRunner; const AGateway: TFunc<ISelfServiceGateway>);
    destructor Destroy; override;
    procedure Refresh;
    // Mudou a sessão: os chamados voltam a ser novos.
    procedure Forget;
  end;

implementation

uses
  System.DateUtils, RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.SelfService.Controllers;

{ TSessionController }

constructor TSessionController.Create(const ATasks: ITaskRunner; const AGateway: TFunc<IShellGateway>);
begin
  inherited Create;
  FTasks := ATasks;
  FGateway := AGateway;
end;

destructor TSessionController.Destroy;
begin
  FTasks := nil;
  inherited;
end;

procedure TSessionController.LoadContexts(const AToken: string);
var
  Gateway: IShellGateway;
  Token: string;
  Data: TJSONObject;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Token := AToken;
  Data := nil;
  OnStatus('Carregando empresas e permissões...');
  FTasks.Run(
    procedure
    begin
      Data := Gateway.Contexts(Token);
    end,
    procedure(AError: string)
    begin
      try
        if AError <> '' then
          OnStatus('Contextos não carregados: ' + AError)
        else
          OnContexts(Token, Data);
      finally
        FreeAndNil(Data);
      end;
    end);
end;

procedure TSessionController.SignOut(const AToken: string);
var
  Gateway: IShellGateway;
  Token: string;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Token := AToken;
  FTasks.Run(
    procedure
    begin
      Gateway.SignOut(Token);
    end,
    procedure(AError: string)
    begin
    end);
end;

{ TLoginController }

constructor TLoginController.Create(const ATasks: ITaskRunner; const AIdentity: IIdentityClient;
  const AHealth: IHealthClient);
begin
  inherited Create;
  FTasks := ATasks;
  FIdentity := AIdentity;
  FHealth := AHealth;
end;

destructor TLoginController.Destroy;
begin
  FTasks := nil;
  inherited;
end;

procedure TLoginController.CheckServer;
var
  Health: IHealthClient;
begin
  if (FHealth = nil) or FBusy then
    Exit;
  Health := FHealth;
  FBusy := True;
  OnBusy(True);
  FTasks.Run(
    procedure
    begin
      Health.Check;
    end,
    procedure(AError: string)
    begin
      FBusy := False;
      OnBusy(False);
      OnServer(AError = '');
    end);
end;

function TLoginController.SignIn(const ALogin, APassword: string): Boolean;
var
  Identity: IIdentityClient;
  Login, Password, Token, Failure: string;
begin
  Result := False;
  if (FIdentity = nil) or FBusy then
    Exit;
  if (Trim(ALogin) = '') or (APassword = '') then
  begin
    OnMessage('Informe usuário e senha.');
    Exit;
  end;
  Identity := FIdentity;
  Login := Trim(ALogin);
  Password := APassword;
  Failure := '';
  FBusy := True;
  OnMessage('Verificando credenciais...');
  OnBusy(True);
  FTasks.Run(
    procedure
    begin
      try
        try
          Token := Identity.SignIn(Login, Password).Token;
        except
          on E: Exception do
            Failure := E.Message; // mensagem da API, sem prefixo de comunicação
        end;
      finally
        Password := '';
      end;
    end,
    procedure(AError: string)
    begin
      FBusy := False;
      OnBusy(False);
      if AError <> '' then
        Failure := AError;
      if Failure <> '' then
      begin
        OnMessage(Failure);
        OnRejected();
      end
      else
        OnSignedIn(Token);
    end);
  Result := True;
end;

{ TRequestsController }

constructor TRequestsController.Create(const ATasks: ITaskRunner; const AGateway: TFunc<ISelfServiceGateway>);
begin
  inherited Create;
  FTasks := ATasks;
  FGateway := AGateway;
  FKnown := TStringList.Create;
end;

destructor TRequestsController.Destroy;
begin
  FTasks := nil;
  FKnown.Free;
  inherited;
end;

procedure TRequestsController.Forget;
begin
  FKnown.Clear;
end;

procedure TRequestsController.Refresh;
var
  Gateway: ISelfServiceGateway;
  Data: TJSONObject;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Data := nil;
  FTasks.Run(
    procedure
    begin
      Data := Gateway.ServiceRequests;
    end,
    procedure(AError: string)
    var
      Item: TJSONValue;
      Row: TJSONObject;
      Pending: TStringList;
      Calls: TDictionary<string, string>;
      State: TRequestsState;
      Status, Text: string;
    begin
      try
        if AError <> '' then
          Exit; // falha momentânea: mantém o último estado
        State := Default(TRequestsState);
        Pending := TStringList.Create;
        Calls := TDictionary<string, string>.Create;
        try
          for Item in Data.GetValue('data') as TJSONArray do
          begin
            Row := Item as TJSONObject;
            Status := JsonText(Row, 'status');
            if (Status <> 'pending') and (Status <> 'acknowledged') then
              Continue;
            // Um texto por mesa (o mais recente prevalece).
            Text := RequestKindLabel(JsonText(Row, 'kind'));
            if Status = 'pending' then
              Calls.AddOrSetValue(JsonText(Row, 'table_id'), 'Aguardando: ' + Text)
            else
              Calls.AddOrSetValue(JsonText(Row, 'table_id'), 'Visto: ' + Text);
            if Status <> 'pending' then
              Continue;
            Pending.Add(JsonText(Row, 'id'));
            State.Latest := 'Mesa ' + JsonText(Row, 'table_identification') + ' · ' + JsonText(Row, 'room_name') +
              ': ' + Text + ' (' + FormatDateTime('hh:nn', ISO8601ToDate(JsonText(Row, 'created_at'), False)) + ')';
            if FKnown.IndexOf(JsonText(Row, 'id')) < 0 then
              State.Fresh := State.Latest;
          end;
          State.Pending := Pending.Count;
          FKnown.Assign(Pending);
          OnRequests(State, Calls);
        finally
          Calls.Free;
          Pending.Free;
        end;
      finally
        FreeAndNil(Data);
      end;
    end);
end;

end.
