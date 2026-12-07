unit RhemAliceFood.Desktop.Cash.MovementForm;

// Modal "Novo lançamento" do caixa (como no Consumer): suprimento (entrada de dinheiro) ou
// sangria (retirada), com valor e motivo. Devolve o corpo do POST .../cash-sessions/{id}/movements.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  RhemAliceFood.Desktop.Cash.Gateway, RhemAliceFood.UI.Controls;

type
  TCashMovementForm = class(TForm)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    FieldKind: TRhemFormField;
    ComboKind: TComboBox;
    FieldAmount: TRhemFormField;
    EditAmount: TEdit;
    FieldReason: TRhemFormField;
    EditReason: TEdit;
    FooterCard: TRhemCard;
    LabelMessage: TLabel;
    ButtonCancel: TRhemButton;
    ButtonSave: TRhemButton;
    procedure FormShow(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ButtonSaveClick(Sender: TObject);
  private
    FInput: TCashMovementInput;
  public
    // False se cancelado.
    class function Execute(out AInput: TCashMovementInput): Boolean;
  end;

implementation

{$R *.dfm}

uses
  RhemAliceFood.Desktop.Core.Api;

class function TCashMovementForm.Execute(out AInput: TCashMovementInput): Boolean;
var
  Form: TCashMovementForm;
begin
  Form := TCashMovementForm.Create(nil);
  try
    Form.ComboKind.ItemIndex := 0;
    Result := Form.ShowModal = mrOk;
    AInput := Form.FInput;
  finally
    Form.Free;
  end;
end;

procedure TCashMovementForm.FormShow(Sender: TObject);
begin
  EditAmount.SetFocus;
end;

procedure TCashMovementForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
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

procedure TCashMovementForm.ButtonSaveClick(Sender: TObject);
var
  Cents: Int64;
begin
  FieldAmount.ErrorText := '';
  FieldReason.ErrorText := '';
  if not ParseCents(Trim(EditAmount.Text), Cents) or (Cents <= 0) then
  begin
    FieldAmount.ErrorText := 'Informe um valor maior que zero.';
    Exit;
  end;
  if Length(Trim(EditReason.Text)) < 3 then
  begin
    FieldReason.ErrorText := 'Informe o motivo (mínimo 3 letras).';
    Exit;
  end;
  FInput.Withdrawal := ComboKind.ItemIndex = 1;
  FInput.AmountCents := Cents;
  FInput.Reason := Trim(EditReason.Text);
  ModalResult := mrOk;
end;

end.
