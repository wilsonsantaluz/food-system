unit RhemAliceFood.Desktop.Orders.PaymentEntryForm;

// Modal do valor de um pagamento (como no Consumer, aberta por cada botão de forma):
//  - valor, "Faltando" para preencher o que falta, cédulas rápidas (clique preenche;
//    Shift+clique soma), Limpar e observação;
//  - cartão (crédito, débito, vales): bandeira [V] Visa, [M] Master, [X] Amex, [S] Outra,
//    Nº de autorização e NSU (vão para a referência do pagamento);
//  - Pix: identificador da transação (o QR Code com a chave da filial fica para depois);
//  - Outros: lista das demais formas ativas para escolher.
// Não grava nada: devolve os dados para a modal Receber enviar à API.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.UI.Controls, RhemAliceFood.UI.DataGrid;

type
  TPaymentEntryKind = (pekCash, pekCard, pekPix, pekOther);

  TPaymentEntry = record
    MethodId: string;
    AmountCents: Int64;
    Reference, Note: string;
  end;

  TPaymentEntryForm = class(TForm)
    PageBody: TRhemCard;
    FooterCard: TRhemCard;
    LabelMessage: TLabel;
    ButtonBack: TRhemButton;
    ButtonSave: TRhemButton;
    ValueCard: TRhemCard;
    FieldAmount: TRhemFormField;
    EditAmount: TEdit;
    ButtonBalance: TRhemButton;
    BillsRow1: TRhemCard;
    ButtonBill2: TRhemButton;
    ButtonBill5: TRhemButton;
    BillsRow2: TRhemCard;
    ButtonBill10: TRhemButton;
    ButtonBill20: TRhemButton;
    BillsRow3: TRhemCard;
    ButtonBill50: TRhemButton;
    ButtonBill100: TRhemButton;
    LabelBillsHint: TLabel;
    ButtonClear: TRhemButton;
    FieldNote: TRhemFormField;
    EditNote: TEdit;
    DetailCard: TRhemCard;
    BrandCard: TRhemCard;
    ButtonVisa: TRhemButton;
    ButtonMaster: TRhemButton;
    ButtonAmex: TRhemButton;
    ButtonOtherBrand: TRhemButton;
    FieldAuthorization: TRhemFormField;
    EditAuthorization: TEdit;
    FieldNsu: TRhemFormField;
    EditNsu: TEdit;
    FieldReference: TRhemFormField;
    EditReference: TEdit;
    GridOthers: TRhemDataGrid;
    procedure FormShow(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure FormKeyPress(Sender: TObject; var Key: Char);
    procedure ButtonBalanceClick(Sender: TObject);
    procedure ButtonBillClick(Sender: TObject);
    procedure ButtonClearClick(Sender: TObject);
    procedure ButtonBrandClick(Sender: TObject);
    procedure ButtonSaveClick(Sender: TObject);
  private
    FKind: TPaymentEntryKind;
    FBalance: Int64;
    FMethod: TJSONObject;
    FBrand: string;
    FEntry: TPaymentEntry;
    procedure SelectBrand(const AButton: TRhemButton);
    function CurrentMethod: TJSONObject;
  public
    // AMethod: forma escolhida (nil em pekOther: escolhe na lista AOthers).
    class function Execute(const AKind: TPaymentEntryKind; const AMethod: TJSONObject; const AOthers: TJSONArray;
      const ABalance: Int64; out AEntry: TPaymentEntry): Boolean;
  end;

implementation

{$R *.dfm}

class function TPaymentEntryForm.Execute(const AKind: TPaymentEntryKind; const AMethod: TJSONObject;
  const AOthers: TJSONArray; const ABalance: Int64; out AEntry: TPaymentEntry): Boolean;
var
  Form: TPaymentEntryForm;
  Title: string;
begin
  Form := TPaymentEntryForm.Create(nil);
  try
    Form.FKind := AKind;
    Form.FMethod := AMethod;
    Form.FBalance := ABalance;
    if AMethod <> nil then
      Title := JsonText(AMethod, 'description')
    else
      Title := 'Outras formas';
    Form.Caption := 'Pagamento · ' + Title;
    Form.ButtonBalance.Caption := '[A] ' + FormatCents(ABalance) + ' (Faltando)';
    Form.EditAmount.Text := FormatCents(ABalance);
    // Painel da direita conforme a forma.
    Form.DetailCard.Visible := AKind <> pekCash;
    Form.BrandCard.Visible := AKind = pekCard;
    Form.FieldAuthorization.Visible := AKind = pekCard;
    Form.FieldNsu.Visible := AKind = pekCard;
    Form.FieldReference.Visible := AKind in [pekPix, pekOther];
    Form.GridOthers.Visible := AKind = pekOther;
    case AKind of
      pekCard: Form.DetailCard.Title := 'Selecione a bandeira';
      pekPix:
        begin
          Form.DetailCard.Title := 'Pix';
          Form.DetailCard.Description := 'Confira o Pix recebido. O QR Code com a chave da filial ainda não está ' +
            'configurado.';
          Form.FieldReference.Caption := 'Identificador da transação (opcional)';
        end;
      pekOther:
        begin
          Form.DetailCard.Title := 'Escolha a forma';
          Form.GridOthers.SetRows(AOthers);
        end;
    end;
    if AKind = pekCash then
      Form.ClientWidth := Form.ValueCard.Width + Form.PageBody.Padding.Left + Form.PageBody.Padding.Right;
    Result := Form.ShowModal = mrOk;
    if Result then
      AEntry := Form.FEntry;
  finally
    Form.Free;
  end;
end;

procedure TPaymentEntryForm.FormShow(Sender: TObject);
begin
  EditAmount.SetFocus;
  EditAmount.SelectAll;
end;

procedure TPaymentEntryForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    ModalResult := mrCancel;
  end
  else if Key = VK_RETURN then
  begin
    Key := 0;
    ButtonSaveClick(nil);
  end;
end;

procedure TPaymentEntryForm.FormKeyPress(Sender: TObject; var Key: Char);
begin
  // Atalhos só fora dos campos de texto livre.
  if (ActiveControl is TEdit) and (ActiveControl <> EditAmount) then
    Exit;
  case UpCase(Key) of
    'A': ButtonBalanceClick(nil);
    'V': if BrandCard.Visible then SelectBrand(ButtonVisa) else Exit;
    'M': if BrandCard.Visible then SelectBrand(ButtonMaster) else Exit;
    'X': if BrandCard.Visible then SelectBrand(ButtonAmex) else Exit;
    'S': if BrandCard.Visible then SelectBrand(ButtonOtherBrand) else Exit;
  else
    Exit;
  end;
  Key := #0;
end;

procedure TPaymentEntryForm.ButtonBalanceClick(Sender: TObject);
begin
  EditAmount.Text := FormatCents(FBalance);
  EditAmount.SetFocus;
  EditAmount.SelectAll;
end;

procedure TPaymentEntryForm.ButtonBillClick(Sender: TObject);
var
  Current, Bill: Int64;
begin
  // Tag = valor da cédula em reais. Shift soma ao valor digitado.
  Bill := Int64((Sender as TComponent).Tag) * 100;
  if (GetKeyState(VK_SHIFT) < 0) and ParseCents(Trim(EditAmount.Text), Current) then
    Bill := Bill + Current;
  EditAmount.Text := FormatCents(Bill);
end;

procedure TPaymentEntryForm.ButtonClearClick(Sender: TObject);
begin
  EditAmount.Text := FormatCents(0);
  EditAmount.SetFocus;
  EditAmount.SelectAll;
end;

procedure TPaymentEntryForm.SelectBrand(const AButton: TRhemButton);
begin
  for var Button in [ButtonVisa, ButtonMaster, ButtonAmex, ButtonOtherBrand] do
    if Button = AButton then Button.Kind := bkPrimary else Button.Kind := bkSecondary;
  FBrand := AButton.Hint;
end;

procedure TPaymentEntryForm.ButtonBrandClick(Sender: TObject);
begin
  SelectBrand(Sender as TRhemButton);
end;

function TPaymentEntryForm.CurrentMethod: TJSONObject;
begin
  if FKind = pekOther then
    Result := GridOthers.FocusedRow
  else
    Result := FMethod;
end;

procedure TPaymentEntryForm.ButtonSaveClick(Sender: TObject);
var
  Amount: Int64;
  Method: TJSONObject;
  Reference: string;
begin
  if not ParseCents(Trim(EditAmount.Text), Amount) or (Amount <= 0) then
  begin
    FieldAmount.ErrorText := 'Informe o valor recebido.';
    EditAmount.SetFocus;
    Exit;
  end;
  FieldAmount.ErrorText := '';
  Method := CurrentMethod;
  if Method = nil then
  begin
    LabelMessage.Caption := 'Escolha a forma na lista.';
    Exit;
  end;
  if (Amount > FBalance) and not JsonBool(Method, 'allows_change') then
  begin
    FieldAmount.ErrorText := 'Esta forma não dá troco: no máximo ' + FormatCents(FBalance) + '.';
    Exit;
  end;
  Reference := '';
  case FKind of
    pekCard:
      begin
        Reference := FBrand;
        if Trim(EditAuthorization.Text) <> '' then
          Reference := Trim(Reference + ' AUT ' + Trim(EditAuthorization.Text));
        if Trim(EditNsu.Text) <> '' then
          Reference := Trim(Reference + ' NSU ' + Trim(EditNsu.Text));
      end;
    pekPix, pekOther:
      Reference := Trim(EditReference.Text);
  end;
  if JsonBool(Method, 'requires_reference') and (Reference = '') then
  begin
    LabelMessage.Caption := 'Esta forma exige a referência (autorização, NSU ou número do documento).';
    Exit;
  end;
  FEntry.MethodId := JsonText(Method, 'id');
  FEntry.AmountCents := Amount;
  FEntry.Reference := Reference;
  FEntry.Note := Trim(EditNote.Text);
  ModalResult := mrOk;
end;

end.
