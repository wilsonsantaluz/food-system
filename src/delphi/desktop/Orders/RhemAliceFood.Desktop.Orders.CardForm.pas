unit RhemAliceFood.Desktop.Orders.CardForm;

// Modal "Maquininha": pede a cobrança de uma forma integrada e acompanha as do pedido.
// Fechar não cancela nada. Sem forma escolhida, só mostra as cobranças.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  Vcl.ExtCtrls, RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Orders.CardController,
  RhemAliceFood.UI.Controls, RhemAliceFood.UI.DataGrid;

type
  TCardChargeRequest = record
    OrderId: string;
    // '' = só acompanhar.
    MethodId, MethodName, Kind: string;
    Amount, Balance: Int64;
    Items: string;
    // A filial aceita lançar a forma sem a maquininha.
    AllowManual: Boolean;
  end;

  TCardForm = class(TForm)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    ChargeCard: TRhemCard;
    FieldTerminal: TRhemFormField;
    ComboTerminal: TComboBox;
    FieldInstallments: TRhemFormField;
    ComboInstallments: TComboBox;
    FieldAmount: TRhemFormField;
    EditAmount: TEdit;
    ButtonCharge: TRhemButton;
    ButtonManual: TRhemButton;
    ListCard: TRhemCard;
    GridCharges: TRhemDataGrid;
    ActionsCard: TRhemCard;
    ButtonSync: TRhemButton;
    ButtonCancelCharge: TRhemButton;
    ButtonRecord: TRhemButton;
    ButtonRefund: TRhemButton;
    FooterCard: TRhemCard;
    LabelMessage: TLabel;
    ButtonBack: TRhemButton;
    PollTimer: TTimer;
    procedure FormShow(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ButtonChargeClick(Sender: TObject);
    procedure ButtonManualClick(Sender: TObject);
    procedure ButtonCommandClick(Sender: TObject);
    procedure PollTimerTimer(Sender: TObject);
  private
    FRequest: TCardChargeRequest;
    FController: TCardController;
    FTerminalIds: TArray<string>;
    FStarted, FRecorded, FManual: Boolean;
    procedure Bind(ASession: TDesktopSession; const AOptions: TJSONObject);
    procedure ShowRows;
  public
    destructor Destroy; override;
    // AOptions não muda de dono. ARecorded: houve recebimento (recarregar o pedido).
    // Devolve True se a cobrança pedida foi aceita (a divisão de itens foi consumida).
    // AManual: o operador preferiu lançar sem a maquininha.
    class function Execute(ASession: TDesktopSession; const AOptions: TJSONObject;
      const ARequest: TCardChargeRequest; out ARecorded, AManual: Boolean): Boolean;
  end;

implementation

{$R *.dfm}

uses
  RhemAliceFood.Desktop.Core.Tasks, RhemAliceFood.Desktop.Orders.Gateway, RhemAliceFood.UI.Dialog;

class function TCardForm.Execute(ASession: TDesktopSession; const AOptions: TJSONObject;
  const ARequest: TCardChargeRequest; out ARecorded, AManual: Boolean): Boolean;
var
  Form: TCardForm;
begin
  Form := TCardForm.Create(nil);
  try
    Form.FRequest := ARequest;
    Form.Bind(ASession, AOptions);
    Form.ShowModal;
    ARecorded := Form.FRecorded;
    AManual := Form.FManual;
    Result := Form.FStarted;
  finally
    Form.Free;
  end;
end;

procedure TCardForm.Bind(ASession: TDesktopSession; const AOptions: TJSONObject);
var
  Value: TJSONValue;
  I: Integer;
begin
  FController := TCardController.Create(NewTaskRunner, NewTaskRunner,
    function: IOrdersGateway
    begin
      Result := NewOrdersGateway(ASession);
    end, FRequest.OrderId);
  FController.OnRows := procedure begin ShowRows; end;
  FController.OnStatus := procedure(AText: string) begin LabelMessage.Caption := AText; end;
  FController.OnStarted := procedure begin FStarted := True; ButtonCharge.Enabled := False; end;
  FController.OnRecorded :=
    procedure
    begin
      FRecorded := True;
      // A cobrança pedida aqui foi recebida: volta para a tela de pagamento.
      if FStarted then
        ModalResult := mrOk
      else
        LabelMessage.Caption := 'Pedido atualizado.';
    end;

  if (AOptions <> nil) and (AOptions.GetValue('terminals') is TJSONArray) then
    for Value in TJSONArray(AOptions.GetValue('terminals')) do
      if JsonBool(Value as TJSONObject, 'active') then
      begin
        FTerminalIds := FTerminalIds + [JsonText(Value as TJSONObject, 'id')];
        ComboTerminal.Items.Add(JsonText(Value as TJSONObject, 'name'));
      end;
  if ComboTerminal.Items.Count > 0 then
    ComboTerminal.ItemIndex := 0;
  for I := 1 to 12 do
    ComboInstallments.Items.Add(IntToStr(I) + 'x');
  ComboInstallments.ItemIndex := 0;

  ChargeCard.Visible := FRequest.MethodId <> '';
  ButtonManual.Visible := FRequest.AllowManual;
  FieldInstallments.Visible := FRequest.Kind = 'CREDIT';
  EditAmount.Text := FormatCents(FRequest.Amount);
  if not FieldInstallments.Visible then
  begin
    I := FieldInstallments.Height + FieldInstallments.Margins.Bottom;
    ChargeCard.Height := ChargeCard.Height - I;
    ClientHeight := ClientHeight - I;
  end;
  if FRequest.MethodId <> '' then
    HeaderCard.Title := 'Maquininha - ' + FRequest.MethodName
  else
    ClientHeight := ClientHeight - ChargeCard.Height;
  if (AOptions <> nil) and (JsonText(AOptions, 'environment') = 'simulation') then
    HeaderCard.Description := 'SIMULAÇÃO - SEM VALIDADE FINANCEIRA';
end;

destructor TCardForm.Destroy;
begin
  FreeAndNil(FController);
  inherited;
end;

procedure TCardForm.ShowRows;
begin
  GridCharges.SetRows(FController.Rows);
end;

procedure TCardForm.FormShow(Sender: TObject);
begin
  if ChargeCard.Visible then
  begin
    EditAmount.SetFocus;
    EditAmount.SelectAll;
  end;
  FController.Refresh;
  PollTimer.Enabled := True;
end;

procedure TCardForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    ModalResult := mrCancel;
  end
  else if (Key = VK_RETURN) and ChargeCard.Visible and ButtonCharge.Enabled and (ActiveControl = EditAmount) then
  begin
    Key := 0;
    ButtonChargeClick(nil);
  end;
end;

procedure TCardForm.ButtonChargeClick(Sender: TObject);
var
  Terminal: string;
  Installments: Integer;
begin
  Terminal := '';
  if ComboTerminal.ItemIndex >= 0 then
    Terminal := FTerminalIds[ComboTerminal.ItemIndex];
  Installments := 1;
  if FieldInstallments.Visible then
    Installments := ComboInstallments.ItemIndex + 1;
  FController.Start(FRequest.MethodId, Terminal, EditAmount.Text, Installments, FRequest.Balance, FRequest.Items);
end;

procedure TCardForm.ButtonManualClick(Sender: TObject);
begin
  FManual := True;
  ModalResult := mrCancel;
end;

procedure TCardForm.ButtonCommandClick(Sender: TObject);
var
  Verbs: array[0..3] of string;
  Row: TJSONObject;
  Id, Verb: string;
begin
  Verbs[0] := 'sync';
  Verbs[1] := 'cancel';
  Verbs[2] := 'record';
  Verbs[3] := 'refund';
  Row := GridCharges.FocusedRow;
  if Row = nil then
  begin
    LabelMessage.Caption := 'Selecione uma cobrança.';
    Exit;
  end;
  Id := JsonText(Row, 'id');
  Verb := Verbs[(Sender as TComponent).Tag];
  if (Verb = 'refund') and FController.CanRun(Id, Verb) and not TRhemDialog.Confirm('Estornar',
    'Estornar na maquininha? O recebimento é desfeito e a NFC-e, se houver, é cancelada.', rdkWarning, 'Estornar', 'Voltar') then
    Exit;
  FController.Command(Id, Verb);
end;

procedure TCardForm.PollTimerTimer(Sender: TObject);
begin
  FController.Poll;
end;

end.
