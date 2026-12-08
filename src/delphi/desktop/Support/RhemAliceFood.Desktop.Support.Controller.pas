unit RhemAliceFood.Desktop.Support.Controller;

// Chamados de suporte: gateway HTTP e controller da tela. A tela não conhece a API; recebe as
// linhas prontas e o texto da conversa.

interface

uses
  System.SysUtils, System.JSON, System.Generics.Collections,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Core.Tasks;

type
  TSupportFile = record
    Name: string;
    Content: TBytes;
  end;

  TSupportDraft = record
    Title, Description, Contact, Establishment: string;
    IncludeLogs: Boolean;
    Files: TArray<TSupportFile>;
  end;

  ISupportGateway = interface
    ['{3C0E5F8A-91D4-4B67-A2E3-7B5C1D9F4082}']
    function Tickets: TJSONObject;
    function Open(const ADraft: TSupportDraft): Integer;
    procedure Reply(const ATicketId: Integer; const ABody: string);
  end;

  TSupportController = class
  private
    FTasks: ITaskRunner;
    FGateway: TFunc<ISupportGateway>;
    FThreads: TDictionary<string, string>;
    procedure Execute(const AWork: TProc<ISupportGateway>; const ADone: TProc);
    procedure Show(const AData: TJSONObject);
  public
    OnStatus: TProc<string>;
    OnBusy: TProc<Boolean>;
    OnRows: TProc<TJSONArray>;
    // Chamado novo ou resposta gravados: a tela volta à consulta.
    OnSaved: TProc;
    constructor Create(const ATasks: ITaskRunner; const AGateway: TFunc<ISupportGateway>);
    destructor Destroy; override;
    procedure Load(const ADoneMessage: string = '');
    procedure Open(const ADraft: TSupportDraft);
    procedure Reply(const ATicketId: Integer; const ABody: string);
    function Conversation(const ATicketId: string): string;
  end;

// nil sem sessão.
function NewSupportGateway(const ASession: TDesktopSession): ISupportGateway;

implementation

type
  THttpSupportGateway = class(TInterfacedObject, ISupportGateway)
  private
    FClient: TApiClient;
    FToken: string;
  public
    constructor Create(const AClient: TApiClient; const AToken: string);
    function Tickets: TJSONObject;
    function Open(const ADraft: TSupportDraft): Integer;
    procedure Reply(const ATicketId: Integer; const ABody: string);
  end;

function NewSupportGateway(const ASession: TDesktopSession): ISupportGateway;
begin
  if (ASession = nil) or (ASession.Token = '') then
    Exit(nil);
  Result := THttpSupportGateway.Create(ASession.Client, ASession.Token);
end;

constructor THttpSupportGateway.Create(const AClient: TApiClient; const AToken: string);
begin
  inherited Create;
  FClient := AClient;
  FToken := AToken;
end;

function THttpSupportGateway.Tickets: TJSONObject;
begin
  Result := FClient.Get(FToken, '/v1/support/tickets');
end;

function THttpSupportGateway.Open(const ADraft: TSupportDraft): Integer;
var
  Body, Item, Response: TJSONObject;
  Files: TJSONArray;
  Source: TSupportFile;
begin
  Body := TJSONObject.Create;
  try
    Body.AddPair('title', ADraft.Title);
    Body.AddPair('description', ADraft.Description);
    Body.AddPair('contact', ADraft.Contact);
    Body.AddPair('establishment', ADraft.Establishment);
    Body.AddPair('include_logs', TJSONBool.Create(ADraft.IncludeLogs));
    Files := TJSONArray.Create;
    Body.AddPair('attachments', Files);
    for Source in ADraft.Files do
    begin
      Item := TJSONObject.Create;
      Files.AddElement(Item);
      Item.AddPair('name', Source.Name);
      Item.AddPair('content', EncodeBase64(Source.Content));
    end;
    Response := FClient.Post(FToken, '/v1/support/tickets', Body.ToJSON);
    try
      Result := JsonInt(Response, 'id', 0);
    finally
      Response.Free;
    end;
  finally
    Body.Free;
  end;
end;

procedure THttpSupportGateway.Reply(const ATicketId: Integer; const ABody: string);
var
  Body: TJSONObject;
begin
  Body := TJSONObject.Create;
  try
    Body.AddPair('body', ABody);
    FClient.Post(FToken, Format('/v1/support/tickets/%d/messages', [ATicketId]), Body.ToJSON).Free;
  finally
    Body.Free;
  end;
end;

constructor TSupportController.Create(const ATasks: ITaskRunner; const AGateway: TFunc<ISupportGateway>);
begin
  inherited Create;
  FTasks := ATasks;
  FGateway := AGateway;
  FThreads := TDictionary<string, string>.Create;
end;

destructor TSupportController.Destroy;
begin
  FTasks := nil;
  FThreads.Free;
  inherited;
end;

procedure TSupportController.Execute(const AWork: TProc<ISupportGateway>; const ADone: TProc);
var
  Gateway: ISupportGateway;
  Work: TProc<ISupportGateway>;
  Done: TProc;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Work := AWork;
  Done := ADone;
  OnBusy(True);
  if not FTasks.Run(
    procedure
    begin
      Work(Gateway);
    end,
    procedure(AError: string)
    begin
      OnBusy(False);
      if AError <> '' then
        OnStatus(AError)
      else
        Done();
    end) then
    OnBusy(False);
end;

procedure TSupportController.Show(const AData: TJSONObject);
var
  Value, Entry: TJSONValue;
  Ticket, Message_: TJSONObject;
  Rows: TJSONArray;
  Status, Who, Thread: string;
begin
  FThreads.Clear;
  Rows := TJSONArray.Create;
  try
    if AData.GetValue('tickets') is TJSONArray then
      for Value in TJSONArray(AData.GetValue('tickets')) do
      begin
        Ticket := Value as TJSONObject;
        Status := JsonText(Ticket, 'status');
        if Status = 'resolved' then Status := 'Resolvido'
        else if Status = 'in_progress' then Status := 'Em análise'
        else Status := 'Aberto';
        Thread := '';
        if Ticket.GetValue('messages') is TJSONArray then
          for Entry in TJSONArray(Ticket.GetValue('messages')) do
          begin
            Message_ := Entry as TJSONObject;
            if JsonInt(Message_, 'from_support', 0) = 1 then Who := 'Suporte'
            else Who := JsonText(Message_, 'author');
            Thread := Thread + Who + ' - ' + LocalDateTimeText(JsonText(Message_, 'created')) + sLineBreak +
              AdjustLineBreaks(JsonText(Message_, 'body')) + sLineBreak + sLineBreak;
          end;
        FThreads.AddOrSetValue(IntToStr(JsonInt(Ticket, 'id', 0)), Thread);
        Rows.AddElement(TJSONObject.Create
          .AddPair('id', IntToStr(JsonInt(Ticket, 'id', 0)))
          .AddPair('title', JsonText(Ticket, 'title'))
          .AddPair('status_label', Status)
          .AddPair('author', JsonText(Ticket, 'author'))
          .AddPair('updated', LocalDateTimeText(JsonText(Ticket, 'updated'))));
      end;
    OnRows(Rows);
  finally
    Rows.Free;
  end;
end;

procedure TSupportController.Load(const ADoneMessage: string);
var
  Data: TJSONObject;
  DoneMessage: string;
begin
  Data := nil;
  DoneMessage := ADoneMessage;
  Execute(
    procedure(AGateway: ISupportGateway)
    begin
      Data := AGateway.Tickets;
    end,
    procedure
    begin
      try
        Show(Data);
        OnStatus(DoneMessage);
      finally
        FreeAndNil(Data);
      end;
    end);
end;

procedure TSupportController.Open(const ADraft: TSupportDraft);
var
  Draft: TSupportDraft;
  Id: Integer;
begin
  if (Trim(ADraft.Title) = '') or (Trim(ADraft.Description) = '') then
  begin
    OnStatus('Informe o assunto e o que aconteceu.');
    Exit;
  end;
  Draft := ADraft;
  Id := 0;
  OnStatus('Enviando o chamado...');
  Execute(
    procedure(AGateway: ISupportGateway)
    begin
      Id := AGateway.Open(Draft);
    end,
    procedure
    begin
      OnSaved();
      Load(Format('Chamado #%d enviado.', [Id]));
    end);
end;

procedure TSupportController.Reply(const ATicketId: Integer; const ABody: string);
var
  Id: Integer;
  Body: string;
begin
  if Trim(ABody) = '' then
  begin
    OnStatus('Escreva a mensagem.');
    Exit;
  end;
  Id := ATicketId;
  Body := ABody;
  Execute(
    procedure(AGateway: ISupportGateway)
    begin
      AGateway.Reply(Id, Body);
    end,
    procedure
    begin
      OnSaved();
      Load('Mensagem enviada.');
    end);
end;

function TSupportController.Conversation(const ATicketId: string): string;
begin
  if not FThreads.TryGetValue(ATicketId, Result) then
    Result := '';
end;

end.
