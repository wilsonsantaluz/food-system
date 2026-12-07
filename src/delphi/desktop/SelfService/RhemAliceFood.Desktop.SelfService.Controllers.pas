unit RhemAliceFood.Desktop.SelfService.Controllers;

// Pareamento, cadastro de terminal e chamados das mesas. A API valida as transições.

interface

uses
  System.SysUtils, System.JSON, RhemAliceFood.Desktop.Core.Tasks, RhemAliceFood.Desktop.SelfService.Gateway;

type
  TPairingController = class
  private
    FTasks: ITaskRunner;
    FGateway: TFunc<ISelfServiceGateway>;
    FCode: string;
  public
    OnStatus: TProc<string>;
    // Código ('' enquanto gera) e validade em segundos.
    OnCode: TProc<string, Integer>;
    constructor Create(const ATasks: ITaskRunner; const AGateway: TFunc<ISelfServiceGateway>);
    destructor Destroy; override;
    procedure Generate(const ATerminalId: string);
    property Code: string read FCode;
  end;

  TTerminalEditController = class
  private
    FTasks: ITaskRunner;
    FGateway: TFunc<ISelfServiceGateway>;
    FBusy: Boolean;
  public
    OnError: TProc<string>;
    OnSaved: TProc;
    // Fim da chamada (a view reavalia o botão Salvar).
    OnIdle: TProc;
    constructor Create(const ATasks: ITaskRunner; const AGateway: TFunc<ISelfServiceGateway>);
    destructor Destroy; override;
    procedure Save(const AId, ABody: string; const AVersion: Integer);
    property Busy: Boolean read FBusy;
  end;

  TServiceRequestsController = class
  private
    FTasks: ITaskRunner;
    FGateway: TFunc<ISelfServiceGateway>;
  public
    OnStatus: TProc<string>;
    OnRows: TProc<TJSONArray>;
    constructor Create(const ATasks: ITaskRunner; const AGateway: TFunc<ISelfServiceGateway>);
    destructor Destroy; override;
    procedure Load;
    procedure Acknowledge(const AId: string);
    procedure Resolve(const AId: string);
  private
    procedure Act(const AId, AAction, ADone: string);
  end;

// EFieldError na chave 'name'. AId vazio inclui o tipo do aparelho.
function TerminalBody(const AId, AName: string; const ADisplay, AActive: Boolean): string;
function RequestKindLabel(const AKind: string): string;
function RequestStatusLabel(const AStatus: string): string;

implementation

uses
  System.DateUtils, RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Core.Fields;

function TerminalBody(const AId, AName: string; const ADisplay, AActive: Boolean): string;
var
  Check: TFieldCheck;
  Body: TJSONObject;
begin
  Check := Default(TFieldCheck);
  if Trim(AName) = '' then
    Check.Fail('name', 'Informe o nome do terminal.')
  else if Length(Trim(AName)) > 60 then
    Check.Fail('name', 'Máximo de 60 caracteres.');
  Check.Done;
  Body := TJSONObject.Create;
  try
    Body.AddPair('name', Trim(AName));
    if AId = '' then
      if ADisplay then
        Body.AddPair('kind', 'display')
      else
        Body.AddPair('kind', 'tablet');
    Body.AddPair('active', TJSONBool.Create(AActive));
    Result := Body.ToJSON;
  finally
    Body.Free;
  end;
end;

function RequestKindLabel(const AKind: string): string;
begin
  if AKind = 'waiter' then Result := 'Chamar atendente'
  else if AKind = 'bill' then Result := 'Pedir a conta'
  else if AKind = 'help' then Result := 'Ajuda'
  else Result := AKind;
end;

function RequestStatusLabel(const AStatus: string): string;
begin
  if AStatus = 'pending' then Result := 'Aguardando'
  else if AStatus = 'acknowledged' then Result := 'Visto'
  else if AStatus = 'resolved' then Result := 'Resolvido'
  else if AStatus = 'cancelled' then Result := 'Cancelado pela mesa'
  else Result := AStatus;
end;

{ TPairingController }

constructor TPairingController.Create(const ATasks: ITaskRunner; const AGateway: TFunc<ISelfServiceGateway>);
begin
  inherited Create;
  FTasks := ATasks;
  FGateway := AGateway;
end;

destructor TPairingController.Destroy;
begin
  FTasks := nil;
  inherited;
end;

procedure TPairingController.Generate(const ATerminalId: string);
var
  Gateway: ISelfServiceGateway;
  Id: string;
  Data: TJSONObject;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Id := ATerminalId;
  Data := nil;
  FCode := '';
  OnCode('', 0);
  OnStatus('Gerando código...');
  if not FTasks.Run(
    procedure
    begin
      Data := Gateway.PairingCode(Id);
    end,
    procedure(AError: string)
    begin
      try
        if AError <> '' then
        begin
          OnStatus('Código não gerado: ' + AError);
          Exit;
        end;
        FCode := JsonText(Data, 'code_display');
        OnCode(FCode, JsonInt(Data, 'expires_in'));
        OnStatus('');
      finally
        FreeAndNil(Data);
      end;
    end) then
    OnStatus('Aguarde a operação em andamento.');
end;

{ TTerminalEditController }

constructor TTerminalEditController.Create(const ATasks: ITaskRunner; const AGateway: TFunc<ISelfServiceGateway>);
begin
  inherited Create;
  FTasks := ATasks;
  FGateway := AGateway;
end;

destructor TTerminalEditController.Destroy;
begin
  FTasks := nil;
  inherited;
end;

procedure TTerminalEditController.Save(const AId, ABody: string; const AVersion: Integer);
var
  Gateway: ISelfServiceGateway;
  Id, Body: string;
  Version: Integer;
begin
  Gateway := FGateway();
  if (Gateway = nil) or FBusy then
    Exit;
  Id := AId;
  Body := ABody;
  Version := AVersion;
  FBusy := True;
  FTasks.Run(
    procedure
    begin
      Gateway.SaveTerminal(Id, Body, Version);
    end,
    procedure(AError: string)
    begin
      FBusy := False;
      OnIdle();
      if AError <> '' then
        OnError('Não foi salvo: ' + AError)
      else
        OnSaved();
    end);
end;

{ TServiceRequestsController }

constructor TServiceRequestsController.Create(const ATasks: ITaskRunner;
  const AGateway: TFunc<ISelfServiceGateway>);
begin
  inherited Create;
  FTasks := ATasks;
  FGateway := AGateway;
end;

destructor TServiceRequestsController.Destroy;
begin
  FTasks := nil;
  inherited;
end;

procedure TServiceRequestsController.Load;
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
      Rows: TJSONArray;
      Item: TJSONValue;
      Row: TJSONObject;
    begin
      try
        if AError <> '' then
        begin
          OnStatus(AError);
          Exit;
        end;
        Rows := TJSONArray.Create;
        try
          for Item in Data.GetValue('data') as TJSONArray do
          begin
            Row := TJSONObject(Item.Clone);
            Row.AddPair('table_label', 'Mesa ' + JsonText(Row, 'table_identification') + ' · ' +
              JsonText(Row, 'room_name'));
            Row.AddPair('kind_label', RequestKindLabel(JsonText(Row, 'kind')));
            Row.AddPair('status_label', RequestStatusLabel(JsonText(Row, 'status')));
            Row.AddPair('time_label', FormatDateTime('hh:nn', ISO8601ToDate(JsonText(Row, 'created_at'), False)));
            Rows.AddElement(Row);
          end;
          OnStatus(Format('%d chamado(s) aberto(s).', [Rows.Count]));
          OnRows(Rows);
        finally
          Rows.Free;
        end;
      finally
        FreeAndNil(Data);
      end;
    end);
end;

procedure TServiceRequestsController.Act(const AId, AAction, ADone: string);
var
  Gateway: ISelfServiceGateway;
  Id, Action, Done: string;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Id := AId;
  Action := AAction;
  Done := ADone;
  FTasks.Run(
    procedure
    begin
      Gateway.ActOnRequest(Id, Action);
    end,
    procedure(AError: string)
    begin
      // Conflito: outro funcionário já viu/resolveu; a lista recarregada mostra a situação atual.
      Load;
      if AError <> '' then
        OnStatus(AError)
      else
        OnStatus(Done);
    end);
end;

procedure TServiceRequestsController.Acknowledge(const AId: string);
begin
  Act(AId, 'acknowledge', 'Chamado marcado como visto: o tablet avisa que alguém está indo.');
end;

procedure TServiceRequestsController.Resolve(const AId: string);
begin
  Act(AId, 'resolve', 'Chamado resolvido.');
end;

end.
