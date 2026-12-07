unit RhemAliceFood.Desktop.Cash.Frame;

// Tela "Caixa" do operador na filial selecionada (CX-01..04): abrir com saldo inicial,
// suprimento e sangria com motivo e fechamento cego (valor contado por forma; o esperado e a
// diferença só aparecem depois de fechar). Layout inteiro no .dfm. Sem regra de negócio aqui:
// a API valida e calcula.

interface

uses
  System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.UI.Controls, RhemAliceFood.UI.DataGrid;

type
  TCashFrame = class(TFrame, IDesktopPage)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    ButtonRefresh: TRhemButton;
    MetricsRow: TRhemCard;
    MetricStatus: TRhemCard;
    MetricOpening: TRhemCard;
    MetricOpenedAt: TRhemCard;
    OpenCard: TRhemCard;
    FieldOpening: TRhemFormField;
    EditOpening: TEdit;
    FieldOpeningNote: TRhemFormField;
    EditOpeningNote: TEdit;
    ButtonOpen: TRhemButton;
    ResultCard: TRhemCard;
    GridTotals: TRhemDataGrid;
    SessionBody: TRhemCard;
    ButtonNewMovement: TRhemButton;
    ButtonClose: TRhemButton;
    ListCard: TRhemCard;
    GridMovements: TRhemDataGrid;
    SummaryCard: TRhemCard;
    GridSummary: TRhemDataGrid;
    ButtonPrintSummary: TRhemButton;
    FooterBar: TRhemCard;
    LabelMessage: TLabel;
    procedure ButtonRefreshClick(Sender: TObject);
    procedure ButtonOpenClick(Sender: TObject);
    procedure ButtonMovementClick(Sender: TObject);
    procedure ButtonCloseClick(Sender: TObject);
    procedure ButtonPrintSummaryClick(Sender: TObject);
  private
    FSession: TDesktopSession;
    FRunner, FMethodsRunner: TApiRunner;
    FSessionId: string;
    FVersion: Integer;
    FMethodIds: TStringList;
    FCurrent: TJSONObject; // último caixa exibido (para imprimir o resumo)
    function BasePath: string;
    function SummaryText: string;
    procedure ShowStatus(const AText: string);
    procedure ShowClosed(const ALast: TJSONObject);
    procedure ShowOpen(const ASession: TJSONObject);
    procedure LoadMethods;
    procedure Send(const APath, ABody: string; const AVersion: Integer; const ADone: string);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure AttachSession(ASession: TDesktopSession);
    procedure SessionChanged;
  end;

implementation

{$R *.dfm}

uses
  Vcl.Dialogs, RhemAliceFood.UI.Dialog, RhemAliceFood.Desktop.Cash.CloseForm, RhemAliceFood.Desktop.Cash.MovementForm, RhemAliceFood.Desktop.Printing.StationForm, RhemAliceFood.Desktop.Printing.EscPos;

const
  KindLabels: array[0..3, 0..1] of string = (('supply', 'Suprimento'), ('withdrawal', 'Sangria'),
    ('payment', 'Recebimento'), ('change', 'Troco'));

function KindLabel(const AKind: string): string;
var
  I: Integer;
begin
  for I := Low(KindLabels) to High(KindLabels) do
    if KindLabels[I, 0] = AKind then
      Exit(KindLabels[I, 1]);
  Result := AKind;
end;

function ReadMoney(const AEdit: TEdit; const AAllowZero: Boolean; out ACents: Int64): Boolean;
begin
  Result := ParseCents(Trim(AEdit.Text), ACents) and ((ACents > 0) or (AAllowZero and (ACents = 0)));
end;

constructor TCashFrame.Create(AOwner: TComponent);
begin
  inherited;
  FRunner := TApiRunner.Create(Self);
  FMethodsRunner := TApiRunner.Create(Self);
  FMethodIds := TStringList.Create;
  ShowClosed(nil);
end;

destructor TCashFrame.Destroy;
begin
  FCurrent.Free;
  FMethodIds.Free;
  inherited;
end;

procedure TCashFrame.AttachSession(ASession: TDesktopSession);
begin
  FSession := ASession;
end;

function TCashFrame.BasePath: string;
begin
  Result := '/v1/establishments/' + FSession.EstablishmentId + '/cash-sessions';
end;

procedure TCashFrame.ShowStatus(const AText: string);
begin
  LabelMessage.Caption := AText;
end;

procedure TCashFrame.ShowClosed(const ALast: TJSONObject);
begin
  FSessionId := '';
  FVersion := 0;
  MetricStatus.Title := 'Fechado';
  MetricOpening.Title := #8212;
  MetricOpenedAt.Title := #8212;
  SessionBody.Visible := False;
  OpenCard.Visible := True;
  // Depois do fechamento, a API mostra o esperado e a diferença por forma.
  ResultCard.Visible := (ALast <> nil) and (ALast.GetValue('totals') is TJSONArray);
  if ResultCard.Visible then
  begin
    GridTotals.SetRows(ALast.GetValue('totals') as TJSONArray);
    ResultCard.Description := Format('Esperado %s, contado %s, diferença %s.',
      [FormatCents(JsonInt(ALast, 'expected_cents')), FormatCents(JsonInt(ALast, 'counted_cents')),
       FormatCents(JsonInt(ALast, 'difference_cents'))]);
  end;
end;

function ChannelText(const AChannel, ATable: string): string;
begin
  if ATable <> '' then Result := 'Mesa ' + ATable
  else if AChannel = 'counter' then Result := 'Balcão'
  else if AChannel = 'pickup' then Result := 'Retirada'
  else if AChannel = 'delivery' then Result := 'Entrega'
  else Result := AChannel;
end;

// Descrição do movimento como no Consumer: "Pedido nº 6 (Mesa Z01)", "Sangria: motivo"...
function MovementText(const AMovement: TJSONObject): string;
var
  Kind, Order: string;
begin
  Kind := JsonText(AMovement, 'kind');
  Order := '';
  if JsonInt(AMovement, 'order_number') > 0 then
    Order := Format('nº %d (%s)', [JsonInt(AMovement, 'order_number'),
      ChannelText(JsonText(AMovement, 'order_channel'), JsonText(AMovement, 'table_identification'))]);
  if Kind = 'payment' then
  begin
    if Order <> '' then Result := 'Pedido ' + Order
    else if JsonText(AMovement, 'customer_id') <> '' then Result := 'Recebimento de fiado'
    else Result := 'Recebimento';
  end
  else if Kind = 'change' then
    Result := 'Troco do pedido ' + Order
  else
    Result := KindLabel(Kind) + ': ' + JsonText(AMovement, 'reason');
end;

procedure TCashFrame.ShowOpen(const ASession: TJSONObject);
var
  Rows, Summary: TJSONArray;
  Item: TJSONValue;
  Row, Movement: TJSONObject;
  Kind, Method: string;
  Methods: TStringList;
  Supplies, Withdrawals, Change, Cash: Int64;
  I: Integer;

  procedure Line(const ALabel: string; const ACents: Int64);
  begin
    Summary.AddElement(TJSONObject.Create.AddPair('label', ALabel).AddPair('value_cents', TJSONNumber.Create(ACents)));
  end;

begin
  FSessionId := JsonText(ASession, 'id');
  FVersion := JsonInt(ASession, 'version');
  FCurrent.Free;
  FCurrent := TJSONObject(ASession.Clone);
  MetricStatus.Title := 'Aberto';
  MetricOpening.Title := FormatCents(JsonInt(ASession, 'opening_cents'));
  MetricOpenedAt.Title := LocalDateTimeText(JsonText(ASession, 'opened_at'));
  OpenCard.Visible := False;
  ResultCard.Visible := False;
  SessionBody.Visible := True;
  // Movimentação: recebimentos dos pedidos, troco, suprimentos e sangrias.
  Supplies := 0;
  Withdrawals := 0;
  Change := 0;
  Methods := TStringList.Create; // "forma=centavos" dos recebimentos
  Rows := TJSONArray.Create;
  Summary := TJSONArray.Create;
  try
    for Item in ASession.GetValue('movements') as TJSONArray do
    begin
      Movement := Item as TJSONObject;
      Kind := JsonText(Movement, 'kind');
      Row := TJSONObject(Movement.Clone);
      Row.AddPair('description', MovementText(Movement));
      Row.AddPair('created_local', LocalDateTimeText(JsonText(Movement, 'created_at')));
      if (Kind = 'payment') or (Kind = 'supply') then
        Row.AddPair('in_cents', TJSONNumber.Create(JsonInt(Movement, 'amount_cents')))
      else
        Row.AddPair('out_cents', TJSONNumber.Create(JsonInt(Movement, 'amount_cents')));
      Rows.AddElement(Row);
      if Kind = 'supply' then
        Inc(Supplies, JsonInt(Movement, 'amount_cents'))
      else if Kind = 'withdrawal' then
        Inc(Withdrawals, JsonInt(Movement, 'amount_cents'))
      else if Kind = 'change' then
        Inc(Change, JsonInt(Movement, 'amount_cents'))
      else
      begin
        Method := JsonText(Movement, 'method_description');
        Methods.Values[Method] := IntToStr(StrToInt64Def(Methods.Values[Method], 0) +
          JsonInt(Movement, 'amount_cents'));
      end;
    end;
    GridMovements.SetRows(Rows);
    // Resumo (como no Consumer): saldo inicial, entradas por forma, saídas e saldo final.
    Line('(+) Saldo inicial', JsonInt(ASession, 'opening_cents'));
    for I := 0 to Methods.Count - 1 do
      Line('(+) ' + Methods.Names[I], StrToInt64Def(Methods.ValueFromIndex[I], 0));
    if Supplies > 0 then
      Line('(+) Suprimentos', Supplies);
    if Withdrawals > 0 then
      Line('(-) Sangrias', Withdrawals);
    if Change > 0 then
      Line('(-) Troco', Change);
    Cash := 0;
    if ASession.GetValue('totals') is TJSONArray then
      for Item in TJSONArray(ASession.GetValue('totals')) do
        if JsonText(Item as TJSONObject, 'method_code') = 'DIN' then
          Cash := JsonInt(Item as TJSONObject, 'expected_cents');
    Line('(=) Saldo final em dinheiro', Cash);
    Line('(=) Saldo final (tudo)', JsonInt(ASession, 'expected_cents'));
    GridSummary.SetRows(Summary);
  finally
    Summary.Free;
    Rows.Free;
    Methods.Free;
  end;
  if FMethodIds.Count = 0 then
    LoadMethods;
end;

function TCashFrame.SummaryText: string;
var
  Text: TStringList;
  Row: TJSONObject;
  Value: string;
begin
  // Cupom de 48 colunas: cabeçalho, resumo e movimentos.
  Text := TStringList.Create;
  try
    Text.Add('RESUMO DO CAIXA');
    if FSession <> nil then
      Text.Add(FSession.CompanyName + ' - ' + FSession.EstablishmentName);
    Text.Add('Operador: ' + JsonText(FCurrent, 'operator_name'));
    Text.Add('Aberto em: ' + LocalDateTimeText(JsonText(FCurrent, 'opened_at')));
    Text.Add('Impresso em: ' + FormatDateTime('dd/mm/yyyy hh:nn', Now));
    Text.Add(StringOfChar('-', 48));
    for Row in GridSummary.Model.Rows do
    begin
      Value := FormatCents(JsonInt(Row, 'value_cents'));
      Text.Add(Copy(JsonText(Row, 'label'), 1, 47 - Length(Value)).PadRight(48 - Length(Value)) + Value);
    end;
    Text.Add(StringOfChar('-', 48));
    Text.Add('MOVIMENTOS');
    for Row in GridMovements.Model.Rows do
    begin
      if JsonInt(Row, 'in_cents') > 0 then
        Value := '+' + FormatCents(JsonInt(Row, 'in_cents'))
      else
        Value := '-' + FormatCents(JsonInt(Row, 'out_cents'));
      Text.Add(Copy(JsonText(Row, 'created_local'), 12, 5) + ' ' +
        Copy(JsonText(Row, 'description'), 1, 41 - Length(Value)).PadRight(42 - Length(Value)) + Value);
    end;
    Text.Add('');
    Result := Text.Text;
  finally
    Text.Free;
  end;
end;

procedure TCashFrame.ButtonPrintSummaryClick(Sender: TObject);
var
  Printer: string;
begin
  if FCurrent = nil then
    Exit;
  Printer := StationCashPrinter;
  if Printer = '' then
  begin
    // Sem impressora configurada: mostra o texto (prévia) e orienta a configurar.
    TRhemDialog.Info('Impressora do caixa', SummaryText + sLineBreak +
      'Configure a impressora em "Configurar estação" (tela de acesso) ou na tela Impressão.');
    Exit;
  end;
  try
    TEscPos.SendToPrinter(Printer, TEscPos.Encode(SummaryText));
    ShowStatus('Resumo do caixa enviado para ' + Printer + '.');
  except
    on E: Exception do
      ShowStatus('Falha ao imprimir em ' + Printer + ': ' + E.Message);
  end;
end;

procedure TCashFrame.SessionChanged;
var
  Token, Path: string;
  Client: TApiClient;
begin
  FMethodIds.Clear;
  ShowClosed(nil);
  if (FSession = nil) or (FSession.Token = '') or (FSession.EstablishmentId = '') then
  begin
    ShowStatus('Entre no sistema e escolha a filial para usar o caixa.');
    Exit;
  end;
  Token := FSession.Token;
  Client := FSession.Client;
  Path := BasePath + '/current';
  ShowStatus('Consultando o caixa...');
  FRunner.Run(
    function: TJSONValue begin Result := Client.TryGet(Token, Path); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if (AError = '') and (AResult = nil) then // nenhum caixa aberto
      begin
        ShowStatus('Caixa fechado. Informe o saldo inicial para abrir.');
        Exit;
      end;
      if AError <> '' then
      begin
        ShowStatus(AError);
        Exit;
      end;
      ShowOpen(AResult as TJSONObject);
      ShowStatus('Caixa aberto.');
    end);
end;

procedure TCashFrame.LoadMethods;
var
  Token, Path: string;
  Client: TApiClient;
begin
  Token := FSession.Token;
  Client := FSession.Client;
  Path := '/v1/companies/' + FSession.CompanyId + '/payment-methods?page_size=100&active=true';
  FMethodsRunner.Run(
    function: TJSONValue begin Result := Client.Get(Token, Path); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var
      Item: TJSONValue;
      Method: TJSONObject;
    begin
      if AError <> '' then
      begin
        ShowStatus('Formas de pagamento não carregadas: ' + AError);
        Exit;
      end;
      FMethodIds.Clear;
      for Item in (AResult as TJSONObject).GetValue('data') as TJSONArray do
      begin
        Method := Item as TJSONObject;
        // Fiado não entra no caixa: não há o que contar.
        if not JsonBool(Method, 'on_account') then
          FMethodIds.AddPair(JsonText(Method, 'id'), JsonText(Method, 'description'));
      end;
    end);
end;

procedure TCashFrame.Send(const APath, ABody: string; const AVersion: Integer; const ADone: string);
var
  Token: string;
  Client: TApiClient;
begin
  if FRunner.Busy then
    Exit;
  Token := FSession.Token;
  Client := FSession.Client;
  ShowStatus('Enviando...');
  FRunner.Run(
    function: TJSONValue
    begin
      // Abrir e movimentar criam (201); fechar é ação com If-Match (200).
      if AVersion > 0 then
        Result := Client.PostAction(Token, APath, ABody, AVersion)
      else
        Result := Client.Post(Token, APath, ABody);
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var
      Session: TJSONObject;
    begin
      if AError <> '' then
      begin
        ShowStatus(AError);
        Exit;
      end;
      Session := AResult as TJSONObject;
      if JsonText(Session, 'status') = 'open' then
        ShowOpen(Session)
      else
        ShowClosed(Session);
      ShowStatus(ADone);
    end);
end;

procedure TCashFrame.ButtonRefreshClick(Sender: TObject);
begin
  SessionChanged;
end;

procedure TCashFrame.ButtonOpenClick(Sender: TObject);
var
  Cents: Int64;
  Body: TJSONObject;
begin
  if (FSession = nil) or (FSession.EstablishmentId = '') then
    Exit;
  FieldOpening.ErrorText := '';
  if not ReadMoney(EditOpening, True, Cents) then
  begin
    FieldOpening.ErrorText := 'Informe o saldo inicial (ex.: 150,00).';
    Exit;
  end;
  Body := TJSONObject.Create;
  try
    Body.AddPair('opening_cents', TJSONNumber.Create(Cents));
    if Trim(EditOpeningNote.Text) <> '' then
      Body.AddPair('note', Trim(EditOpeningNote.Text));
    Send(BasePath, Body.ToJSON, 0, 'Caixa aberto.');
  finally
    Body.Free;
  end;
  EditOpening.Clear;
  EditOpeningNote.Clear;
end;

procedure TCashFrame.ButtonMovementClick(Sender: TObject);
var
  Body: string;
begin
  if FSessionId = '' then
    Exit;
  // Suprimento ou sangria numa janela própria (como o "Novo lançamento" do Consumer).
  Body := TCashMovementForm.Execute;
  if Body <> '' then
    Send(BasePath + '/' + FSessionId + '/movements', Body, 0, 'Lançamento registrado.');
end;

procedure TCashFrame.ButtonCloseClick(Sender: TObject);
var
  Body: string;
begin
  if FSessionId = '' then
    Exit;
  if FMethodIds.Count = 0 then
  begin
    ShowStatus('Aguarde: carregando as formas de pagamento.');
    LoadMethods;
    Exit;
  end;
  // Contagem por forma numa janela própria (fechamento cego).
  Body := TCashCloseForm.Execute(FMethodIds);
  if Body <> '' then
    Send(BasePath + '/' + FSessionId + '/close', Body, FVersion, 'Caixa fechado.');
end;

end.
