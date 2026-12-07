unit RhemAliceFood.Desktop.Orders.FeesForm;

// Modal "Taxas e descontos" do recebimento: taxa de serviço (salão) e desconto com motivo
// obrigatório. Não grava: devolve o corpo do POST .../close para a modal Receber enviar.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.UI.Controls;

type
  TOrderFeesForm = class(TForm)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    CheckServiceFee: TCheckBox;
    FieldDiscount: TRhemFormField;
    EditDiscount: TEdit;
    FieldReason: TRhemFormField;
    EditReason: TEdit;
    FooterCard: TRhemCard;
    LabelMessage: TLabel;
    ButtonBack: TRhemButton;
    ButtonSave: TRhemButton;
    procedure FormShow(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ButtonSaveClick(Sender: TObject);
  private
    FBody: string;
  public
    // ASalon: mostra a taxa de serviço. Devolve o JSON de fechamento ou '' se cancelado.
    class function Execute(const ASalon, AServiceFee: Boolean; const ADiscountCents: Int64;
      const AReason: string): string;
  end;

implementation

{$R *.dfm}

class function TOrderFeesForm.Execute(const ASalon, AServiceFee: Boolean; const ADiscountCents: Int64;
  const AReason: string): string;
var
  Form: TOrderFeesForm;
begin
  Form := TOrderFeesForm.Create(nil);
  try
    Form.CheckServiceFee.Visible := ASalon;
    Form.CheckServiceFee.Checked := AServiceFee;
    if ADiscountCents > 0 then
      Form.EditDiscount.Text := FormatCents(ADiscountCents);
    Form.EditReason.Text := AReason;
    if Form.ShowModal = mrOk then
      Result := Form.FBody
    else
      Result := '';
  finally
    Form.Free;
  end;
end;

procedure TOrderFeesForm.FormShow(Sender: TObject);
begin
  EditDiscount.SetFocus;
end;

procedure TOrderFeesForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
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

procedure TOrderFeesForm.ButtonSaveClick(Sender: TObject);
var
  Discount: Int64;
  Body: TJSONObject;
begin
  Discount := 0;
  if (Trim(EditDiscount.Text) <> '') and (not ParseCents(Trim(EditDiscount.Text), Discount) or (Discount < 0)) then
  begin
    FieldDiscount.ErrorText := 'Valor inválido.';
    Exit;
  end;
  FieldDiscount.ErrorText := '';
  if (Discount > 0) and (Trim(EditReason.Text) = '') then
  begin
    FieldReason.ErrorText := 'Informe o motivo do desconto.';
    EditReason.SetFocus;
    Exit;
  end;
  FieldReason.ErrorText := '';
  Body := TJSONObject.Create;
  try
    if CheckServiceFee.Visible then
      Body.AddPair('service_fee', TJSONBool.Create(CheckServiceFee.Checked));
    if Discount > 0 then
    begin
      Body.AddPair('discount_cents', TJSONNumber.Create(Discount));
      Body.AddPair('discount_reason', Trim(EditReason.Text));
    end;
    FBody := Body.ToJSON;
  finally
    Body.Free;
  end;
  ModalResult := mrOk;
end;

end.
