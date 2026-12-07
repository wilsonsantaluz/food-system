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

uses
  RhemAliceFood.Desktop.Core.Fields, RhemAliceFood.Desktop.Orders.EntryControllers;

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
begin
  FieldDiscount.ErrorText := '';
  FieldReason.ErrorText := '';
  try
    FBody := CloseBody(CheckServiceFee.Visible, CheckServiceFee.Checked, EditDiscount.Text, EditReason.Text);
  except
    on E: EFieldError do
    begin
      FieldDiscount.ErrorText := E.HintFor('discount');
      FieldReason.ErrorText := E.HintFor('reason');
      if FieldReason.ErrorText <> '' then
        EditReason.SetFocus;
      Exit;
    end;
  end;
  ModalResult := mrOk;
end;

end.
