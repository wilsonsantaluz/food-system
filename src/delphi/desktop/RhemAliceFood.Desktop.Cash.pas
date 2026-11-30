unit RhemAliceFood.Desktop.Cash;

// Tela "Caixa" do operador na filial selecionada (CX-01..04): abrir com saldo inicial,
// suprimento e sangria com motivo e fechamento cego (valor contado por forma; o esperado e a
// diferença só aparecem depois de fechar). Layout inteiro no .dfm. Sem regra de negócio aqui:
// a API valida e calcula.

interface

uses
  System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls,
  Vcl.Grids, RhemAliceFood.Desktop.Api, RhemAliceFood.UI.Controls, RhemAliceFood.UI.DataGrid;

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
    SideCard: TRhemCard;
    MovementCard: TRhemCard;
    FieldKind: TRhemFormField;
    ComboKind: TComboBox;
    FieldAmount: TRhemFormField;
    EditAmount: TEdit;
    FieldReason: TRhemFormField;
    EditReason: TEdit;
    ButtonMovement: TRhemButton;
    CloseCard: TRhemCard;
    GridCount: TStringGrid;
    FieldClosingNote: TRhemFormField;
    EditClosingNote: TEdit;
    ButtonClose: TRhemButton;
    ListCard: TRhemCard;
    GridMovements: TRhemDataGrid;
    FooterBar: TRhemCard;
    LabelMessage: TLabel;
    procedure ButtonRefreshClick(Sender: TObject);
    procedure ButtonOpenClick(Sender: TObject);
    procedure ButtonMovementClick(Sender: TObject);
    procedure ButtonCloseClick(Sender: TObject);
  private
    FSession: TDesktopSession;
    FRunner, FMethodsRunner: TApiRunner;
    FSessionId: string;
    FVersion: Integer;
    FMethodIds: TStringList;
    function BasePath: string;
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
  Vcl.Dialogs;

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
  GridCount.Cells[0, 0] := 'Forma';
  GridCount.Cells[1, 0] := 'Valor contado (R$)';
  ShowClosed(nil);
end;

destructor TCashFrame.Destroy;
begin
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

procedure TCashFrame.ShowOpen(const ASession: TJSONObject);
var
  Rows: TJSONArray;
  Item: TJSONValue;
  Row: TJSONObject;
begin
  FSessionId := JsonText(ASession, 'id');
  FVersion := JsonInt(ASession, 'version');
  MetricStatus.Title := 'Aberto';
  MetricOpening.Title := FormatCents(JsonInt(ASession, 'opening_cents'));
  MetricOpenedAt.Title := JsonText(ASession, 'opened_at');
  OpenCard.Visible := False;
  ResultCard.Visible := False;
  SessionBody.Visible := True;
  // Caixa aberto: a API só devolve suprimentos e sangrias (fechamento cego).
  Rows := TJSONArray.Create;
  try
    for Item in ASession.GetValue('movements') as TJSONArray do
    begin
      Row := TJSONObject(Item.Clone);
      Row.AddPair('kind_label', KindLabel(JsonText(Row, 'kind')));
      Rows.AddElement(Row);
    end;
    GridMovements.SetRows(Rows);
  finally
    Rows.Free;
  end;
  if FMethodIds.Count = 0 then
    LoadMethods;
end;

procedure TCashFrame.SessionChanged;
var
  Token, Path: string;
  Client: TApiClient;
begin
  FMethodIds.Clear;
  GridCount.RowCount := 2;
  GridCount.Rows[1].Clear;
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
    function: TJSONValue begin Result := Client.Get(Token, Path); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AStatus = 404 then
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
      Row: Integer;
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
      GridCount.RowCount := FMethodIds.Count + 1;
      for Row := 1 to FMethodIds.Count do
      begin
        GridCount.Cells[0, Row] := FMethodIds.ValueFromIndex[Row - 1];
        GridCount.Cells[1, Row] := '';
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
  Cents: Int64;
  Body: TJSONObject;
begin
  if FSessionId = '' then
    Exit;
  FieldAmount.ErrorText := '';
  FieldReason.ErrorText := '';
  if not ReadMoney(EditAmount, False, Cents) then
  begin
    FieldAmount.ErrorText := 'Informe um valor maior que zero.';
    Exit;
  end;
  if Length(Trim(EditReason.Text)) < 3 then
  begin
    FieldReason.ErrorText := 'Informe o motivo (mínimo 3 letras).';
    Exit;
  end;
  Body := TJSONObject.Create;
  try
    if ComboKind.ItemIndex = 1 then
      Body.AddPair('kind', 'withdrawal')
    else
      Body.AddPair('kind', 'supply');
    Body.AddPair('amount_cents', TJSONNumber.Create(Cents));
    Body.AddPair('reason', Trim(EditReason.Text));
    Send(BasePath + '/' + FSessionId + '/movements', Body.ToJSON, 0, 'Movimento registrado.');
  finally
    Body.Free;
  end;
  EditAmount.Clear;
  EditReason.Clear;
end;

procedure TCashFrame.ButtonCloseClick(Sender: TObject);
var
  Body, Line: TJSONObject;
  Counted: TJSONArray;
  Row: Integer;
  Cents: Int64;
begin
  if FSessionId = '' then
    Exit;
  Body := TJSONObject.Create;
  try
    Counted := TJSONArray.Create;
    Body.AddPair('counted', Counted);
    // Forma em branco conta zero.
    for Row := 1 to FMethodIds.Count do
    begin
      if Trim(GridCount.Cells[1, Row]) = '' then
        Continue;
      if not ParseCents(Trim(GridCount.Cells[1, Row]), Cents) or (Cents < 0) then
      begin
        ShowStatus('Valor contado inválido em ' + GridCount.Cells[0, Row] + '.');
        Exit;
      end;
      Line := TJSONObject.Create;
      Line.AddPair('payment_method_id', FMethodIds.Names[Row - 1]);
      Line.AddPair('amount_cents', TJSONNumber.Create(Cents));
      Counted.AddElement(Line);
    end;
    if Trim(EditClosingNote.Text) <> '' then
      Body.AddPair('note', Trim(EditClosingNote.Text));
    if MessageDlg('Fechar o caixa com os valores informados? Depois de fechado não é possível alterar.',
      mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
      Exit;
    Send(BasePath + '/' + FSessionId + '/close', Body.ToJSON, FVersion, 'Caixa fechado.');
  finally
    Body.Free;
  end;
  EditClosingNote.Clear;
end;

end.
