unit RhemAliceFood.Desktop.Cash.Controller;

// Estado e comandos do caixa do operador. A API valida e calcula; aqui só a entrada.

interface

uses
  System.SysUtils, System.Classes, System.JSON, RhemAliceFood.Desktop.Core.Tasks,
  RhemAliceFood.Desktop.Cash.Gateway;

type
  TCashController = class
  private
    FTasks, FMethodTasks: ITaskRunner;
    FGateway: TFunc<ICashGateway>;
    FSession: TJSONObject;
    FMethods: TStringList;
    procedure Apply(const ASession: TJSONObject);
    procedure Send(const ACall: TFunc<ICashGateway, TJSONObject>; const ADone: string);
  public
    OnStatus: TProc<string>;
    // Caixa fechado; recebe o fechamento recém-feito (com totais) ou nil.
    OnClosed: TProc<TJSONObject>;
    OnOpen: TProc<TJSONObject>;
    constructor Create(const ATasks, AMethodTasks: ITaskRunner; const AGateway: TFunc<ICashGateway>);
    destructor Destroy; override;
    procedure Refresh;
    procedure LoadMethods;
    // False quando o texto não é um valor válido (zero é aceito).
    function Open(const AOpeningText, ANote: string): Boolean;
    procedure AddMovement(const AInput: TCashMovementInput);
    procedure Close(const AInput: TCashCloseInput);
    function IsOpen: Boolean;
    // Último caixa aberto exibido (para o resumo impresso); pode ser nil.
    property Session: TJSONObject read FSession;
    // "id=descrição" das formas que entram no fechamento.
    property Methods: TStringList read FMethods;
  end;

implementation

uses
  RhemAliceFood.Desktop.Core.Api;

constructor TCashController.Create(const ATasks, AMethodTasks: ITaskRunner; const AGateway: TFunc<ICashGateway>);
begin
  inherited Create;
  FTasks := ATasks;
  FMethodTasks := AMethodTasks;
  FGateway := AGateway;
  FMethods := TStringList.Create;
end;

destructor TCashController.Destroy;
begin
  FTasks := nil;
  FMethodTasks := nil;
  FSession.Free;
  FMethods.Free;
  inherited;
end;

function TCashController.IsOpen: Boolean;
begin
  Result := FSession <> nil;
end;

procedure TCashController.Apply(const ASession: TJSONObject);
begin
  FreeAndNil(FSession);
  if JsonText(ASession, 'status') = 'closed' then
  begin
    OnClosed(ASession);
    Exit;
  end;
  FSession := TJSONObject(ASession.Clone);
  OnOpen(FSession);
  if FMethods.Count = 0 then
    LoadMethods;
end;

procedure TCashController.Refresh;
var
  Gateway: ICashGateway;
  Found: TJSONObject;
begin
  FMethods.Clear;
  FreeAndNil(FSession);
  OnClosed(nil);
  Gateway := FGateway();
  if Gateway = nil then
  begin
    OnStatus('Entre no sistema e escolha a filial para usar o caixa.');
    Exit;
  end;
  OnStatus('Consultando o caixa...');
  Found := nil;
  FTasks.Run(
    procedure
    begin
      Found := Gateway.Current;
    end,
    procedure(AError: string)
    begin
      try
        if AError <> '' then
          OnStatus(AError)
        else if Found = nil then
          OnStatus('Caixa fechado. Informe o saldo inicial para abrir.')
        else
        begin
          Apply(Found);
          OnStatus('Caixa aberto.');
        end;
      finally
        FreeAndNil(Found);
      end;
    end);
end;

procedure TCashController.LoadMethods;
var
  Gateway: ICashGateway;
  Data: TJSONObject;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Data := nil;
  FMethodTasks.Run(
    procedure
    begin
      Data := Gateway.PaymentMethods;
    end,
    procedure(AError: string)
    var
      Item: TJSONValue;
      Method: TJSONObject;
    begin
      try
        if AError <> '' then
        begin
          OnStatus('Formas de pagamento não carregadas: ' + AError);
          Exit;
        end;
        FMethods.Clear;
        for Item in Data.GetValue('data') as TJSONArray do
        begin
          Method := Item as TJSONObject;
          // Fiado não entra no caixa: não há o que contar.
          if not JsonBool(Method, 'on_account') then
            FMethods.AddPair(JsonText(Method, 'id'), JsonText(Method, 'description'));
        end;
      finally
        FreeAndNil(Data);
      end;
    end);
end;

procedure TCashController.Send(const ACall: TFunc<ICashGateway, TJSONObject>; const ADone: string);
var
  Gateway: ICashGateway;
  Call: TFunc<ICashGateway, TJSONObject>;
  Done: string;
  Saved: TJSONObject;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Call := ACall;
  Done := ADone;
  Saved := nil;
  OnStatus('Enviando...');
  FTasks.Run(
    procedure
    begin
      Saved := Call(Gateway);
    end,
    procedure(AError: string)
    begin
      try
        if AError <> '' then
        begin
          OnStatus(AError);
          Exit;
        end;
        Apply(Saved);
        OnStatus(Done);
      finally
        FreeAndNil(Saved);
      end;
    end);
end;

function TCashController.Open(const AOpeningText, ANote: string): Boolean;
var
  Cents: Int64;
  Note: string;
begin
  Result := ParseCents(Trim(AOpeningText), Cents) and (Cents >= 0);
  if not Result then
    Exit;
  Note := ANote;
  Send(
    function(AGateway: ICashGateway): TJSONObject
    begin
      Result := AGateway.Open(Cents, Note);
    end, 'Caixa aberto.');
end;

procedure TCashController.AddMovement(const AInput: TCashMovementInput);
var
  Id: string;
  Input: TCashMovementInput;
begin
  if not IsOpen then
    Exit;
  Id := JsonText(FSession, 'id');
  Input := AInput;
  Send(
    function(AGateway: ICashGateway): TJSONObject
    begin
      Result := AGateway.AddMovement(Id, Input);
    end, 'Lançamento registrado.');
end;

procedure TCashController.Close(const AInput: TCashCloseInput);
var
  Id: string;
  Version: Integer;
  Input: TCashCloseInput;
begin
  if not IsOpen then
    Exit;
  Id := JsonText(FSession, 'id');
  Version := JsonInt(FSession, 'version');
  Input := AInput;
  Send(
    function(AGateway: ICashGateway): TJSONObject
    begin
      Result := AGateway.Close(Id, Version, Input);
    end, 'Caixa fechado.');
end;

end.
