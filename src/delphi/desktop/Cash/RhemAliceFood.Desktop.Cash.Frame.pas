unit RhemAliceFood.Desktop.Cash.Frame;

// Tela "Caixa" do operador na filial selecionada (CX-01..04): abrir com saldo inicial,
// suprimento e sangria com motivo e fechamento cego (valor contado por forma; o esperado e a
// diferença só aparecem depois de fechar). Layout inteiro no .dfm. Sem regra de negócio aqui:
// a API valida e calcula.

interface

uses
  System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Cash.Controller,
  RhemAliceFood.UI.Controls, RhemAliceFood.UI.DataGrid;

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
    FController: TCashController;
    procedure ShowStatus(const AText: string);
    procedure ShowClosed(const ALast: TJSONObject);
    procedure ShowOpen(const ASession: TJSONObject);
    function SummaryText: string;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure AttachSession(ASession: TDesktopSession);
    procedure SessionChanged;
  end;

implementation

{$R *.dfm}

uses
  RhemAliceFood.UI.Dialog, RhemAliceFood.Desktop.Core.Tasks, RhemAliceFood.Desktop.Cash.Gateway,
  RhemAliceFood.Desktop.Cash.Grid, RhemAliceFood.Desktop.Cash.CloseForm, RhemAliceFood.Desktop.Cash.MovementForm,
  RhemAliceFood.Desktop.Printing.StationForm, RhemAliceFood.Desktop.Printing.EscPos;

constructor TCashFrame.Create(AOwner: TComponent);
begin
  inherited;
  FController := TCashController.Create(NewTaskRunner, NewTaskRunner,
    function: ICashGateway
    begin
      Result := NewCashGateway(FSession);
    end);
  FController.OnStatus := procedure(AText: string) begin ShowStatus(AText); end;
  FController.OnClosed := procedure(ALast: TJSONObject) begin ShowClosed(ALast); end;
  FController.OnOpen := procedure(ASession: TJSONObject) begin ShowOpen(ASession); end;
  ShowClosed(nil);
end;

destructor TCashFrame.Destroy;
begin
  FreeAndNil(FController);
  inherited;
end;

procedure TCashFrame.AttachSession(ASession: TDesktopSession);
begin
  FSession := ASession;
end;

procedure TCashFrame.SessionChanged;
begin
  FController.Refresh;
end;

procedure TCashFrame.ShowStatus(const AText: string);
begin
  LabelMessage.Caption := AText;
end;

procedure TCashFrame.ShowClosed(const ALast: TJSONObject);
begin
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
    ResultCard.Description := CashResultText(ALast);
  end;
end;

procedure TCashFrame.ShowOpen(const ASession: TJSONObject);
var
  Rows: TJSONArray;
begin
  MetricStatus.Title := 'Aberto';
  MetricOpening.Title := FormatCents(JsonInt(ASession, 'opening_cents'));
  MetricOpenedAt.Title := LocalDateTimeText(JsonText(ASession, 'opened_at'));
  OpenCard.Visible := False;
  ResultCard.Visible := False;
  SessionBody.Visible := True;
  Rows := CashMovementRows(ASession);
  try
    GridMovements.SetRows(Rows);
  finally
    Rows.Free;
  end;
  Rows := CashSummaryRows(ASession);
  try
    GridSummary.SetRows(Rows);
  finally
    Rows.Free;
  end;
end;

function TCashFrame.SummaryText: string;
begin
  Result := CashSummaryText(FController.Session, FSession.CompanyName, FSession.EstablishmentName, Now);
end;

procedure TCashFrame.ButtonPrintSummaryClick(Sender: TObject);
var
  Printer: string;
begin
  if not FController.IsOpen then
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

procedure TCashFrame.ButtonRefreshClick(Sender: TObject);
begin
  SessionChanged;
end;

procedure TCashFrame.ButtonOpenClick(Sender: TObject);
begin
  FieldOpening.ErrorText := '';
  if not FController.Open(EditOpening.Text, EditOpeningNote.Text) then
  begin
    FieldOpening.ErrorText := 'Informe o saldo inicial (ex.: 150,00).';
    Exit;
  end;
  EditOpening.Clear;
  EditOpeningNote.Clear;
end;

procedure TCashFrame.ButtonMovementClick(Sender: TObject);
var
  Input: TCashMovementInput;
begin
  // Suprimento ou sangria numa janela própria (como o "Novo lançamento" do Consumer).
  if FController.IsOpen and TCashMovementForm.Execute(Input) then
    FController.AddMovement(Input);
end;

procedure TCashFrame.ButtonCloseClick(Sender: TObject);
var
  Input: TCashCloseInput;
begin
  if not FController.IsOpen then
    Exit;
  if FController.Methods.Count = 0 then
  begin
    ShowStatus('Aguarde: carregando as formas de pagamento.');
    FController.LoadMethods;
    Exit;
  end;
  // Contagem por forma numa janela própria (fechamento cego).
  if TCashCloseForm.Execute(FController.Methods, Input) then
    FController.Close(Input);
end;

end.
