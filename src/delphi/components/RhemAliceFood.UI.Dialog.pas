unit RhemAliceFood.UI.Dialog;

// Diálogo modal reutilizável do produto (substitui MessageDlg/InputQuery/ShowMessage).
// Composição Rhema: card, ícone semântico, título, mensagem, entrada opcional e barra de
// ações. Variantes: informação, sucesso, aviso, erro, pergunta e entrada de texto.
// O ícone é desenhado na biblioteca central TRhemIcons, com a cor semântica do tema.

interface

uses
  System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls,
  RhemAliceFood.UI.Theme, RhemAliceFood.UI.Controls;

type
  TRhemDialogKind = (rdkInfo, rdkSuccess, rdkWarning, rdkError, rdkQuestion);

  TRhemDialogForm = class(TForm)
    PageBody: TRhemCard;
    // Fachada curta usada pelas telas: TRhemDialog.Confirm/AskText/Info/Error.
    // (Declarada ao final da unit.)
    DialogCard: TRhemCard;
    Actions: TRhemCard;
    ButtonCancel: TRhemButton;
    ButtonConfirm: TRhemButton;
    IconImage: TImage;
    LabelTitle: TLabel;
    LabelMessage: TLabel;
    FieldInput: TRhemFormField;
    EditInput: TEdit;
    FieldInput2: TRhemFormField;
    EditInput2: TEdit;
    FieldInput3: TRhemFormField;
    EditInput3: TEdit;
    FieldInput4: TRhemFormField;
    EditInput4: TEdit;
    procedure FormShow(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
  private
    FKind: TRhemDialogKind;
    FInputCount: Integer;
    procedure Setup(const ATitle, AMessage, AConfirmText, ACancelText: string;
      const AKind: TRhemDialogKind; const AInput: Boolean; const ADefault: string;
      const APassword: Boolean);
    procedure SetupFields(const ATitle, AMessage, AConfirmText, ACancelText: string;
      const AKind: TRhemDialogKind; const ALabels, ADefaults: TArray<string>;
      const APassword: Boolean);
    procedure ApplyKind;
  public
    class function ShowDialog(const ATitle, AMessage: string; const AKind: TRhemDialogKind;
      const AConfirmText, ACancelText: string; const AInput: Boolean = False;
      const ADefault: string = ''; const APassword: Boolean = False): Boolean;
    class function AskText(const ATitle, AMessage, ADefault: string; out AValue: string;
      const APassword: Boolean = False; const AConfirmText: string = 'Salvar';
      const ALabel: string = 'Valor'): Boolean;
    class function AskFields(const ATitle, AMessage: string; const ALabels, ADefaults: TArray<string>;
      out AValues: TArray<string>; const AConfirmText: string = 'Salvar'): Boolean;
    class procedure Info(const ATitle, AMessage: string);
    class procedure Success(const ATitle, AMessage: string);
    class procedure Warning(const ATitle, AMessage: string);
    class procedure Error(const ATitle, AMessage: string);
    class function Confirm(const ATitle, AMessage: string;
      const AKind: TRhemDialogKind = rdkWarning; const AConfirmText: string = 'Confirmar';
      const ACancelText: string = 'Cancelar'): Boolean;
  end;

  // Nome público curto; a implementação vinculada ao DFM continua em TRhemDialogForm.
  TRhemDialog = TRhemDialogForm;

implementation

{$R *.dfm}

uses
  System.SysUtils, System.UITypes, System.Types, System.Math, System.StrUtils,
  Winapi.Windows, Vcl.Graphics;

procedure TRhemDialogForm.ApplyKind;
var
  T: TRhemTokens;
  Strong, Soft: TColor;
  IconName: string;
  Bitmap: TBitmap;
  W, H: Integer;

  procedure PaintBadge(const AName: string; const AStrong, ASoft: TColor);
  begin
    Bitmap.Canvas.Brush.Color := T.SurfaceElevated;
    Bitmap.Canvas.FillRect(Rect(0, 0, W, H));
    RhemFillCircle(Bitmap.Canvas, Point(W div 2, H div 2), W / 2 - 2, ASoft);
    TRhemIcons.Draw(Bitmap.Canvas, AName, Rect(0, 0, W, H), W div 2, AStrong);
  end;

begin
  T := TRhemTheme.Tokens;
  case FKind of
    rdkSuccess: begin Strong := T.Success; Soft := T.SuccessSoft; IconName := 'check'; end;
    rdkWarning: begin Strong := T.Warning; Soft := T.WarningSoft; IconName := 'alert'; end;
    rdkError: begin Strong := T.Danger; Soft := T.DangerSoft; IconName := 'ban'; end;
    rdkQuestion: begin Strong := T.Accent; Soft := T.AccentSoft; IconName := 'info'; end;
  else
    Strong := T.Info; Soft := T.InfoSoft; IconName := 'info';
  end;
  W := MulDiv(64, CurrentPPI, 96);
  H := W;
  Bitmap := TBitmap.Create;
  try
    Bitmap.PixelFormat := pf32bit;
    Bitmap.SetSize(W, H);
    PaintBadge(IconName, Strong, Soft);
    IconImage.Picture.Assign(Bitmap);
  finally
    Bitmap.Free;
  end;
  IconImage.Width := W;
  IconImage.Height := H;
  IconImage.Visible := True;
end;

procedure TRhemDialogForm.Setup(const ATitle, AMessage, AConfirmText, ACancelText: string;
  const AKind: TRhemDialogKind; const AInput: Boolean; const ADefault: string;
  const APassword: Boolean);
var
  Labels, Defaults: TArray<string>;
begin
  if AInput then
  begin
    Labels := ['Valor'];
    Defaults := [ADefault];
  end
  else
  begin
    SetLength(Labels, 0);
    SetLength(Defaults, 0);
  end;
  SetupFields(ATitle, AMessage, AConfirmText, ACancelText, AKind, Labels, Defaults, APassword);
end;

procedure TRhemDialogForm.SetupFields(const ATitle, AMessage, AConfirmText, ACancelText: string;
  const AKind: TRhemDialogKind; const ALabels, ADefaults: TArray<string>;
  const APassword: Boolean);
var
  Fields: array[0..3] of TRhemFormField;
  Edits: array[0..3] of TEdit;
  I: Integer;
begin
  Fields[0] := FieldInput; Fields[1] := FieldInput2; Fields[2] := FieldInput3; Fields[3] := FieldInput4;
  Edits[0] := EditInput; Edits[1] := EditInput2; Edits[2] := EditInput3; Edits[3] := EditInput4;
  FKind := AKind;
  FInputCount := Length(ALabels);
  if FInputCount > 4 then FInputCount := 4;
  Caption := ATitle;
  LabelTitle.Caption := ATitle;
  LabelMessage.Caption := AMessage;
  ButtonConfirm.Caption := AConfirmText;
  ButtonConfirm.ModalResult := mrOk;
  ButtonCancel.Caption := ACancelText;
  ButtonCancel.ModalResult := mrCancel;
  ButtonCancel.Visible := (FInputCount > 0) or (AKind = rdkQuestion) or (ACancelText <> '');
  for I := 0 to High(Fields) do
  begin
    Fields[I].Visible := I < FInputCount;
    Fields[I].ErrorText := '';
    Edits[I].PasswordChar := #0;
    if APassword then Edits[I].PasswordChar := '*';
    if I < FInputCount then
    begin
      Fields[I].Caption := ALabels[I];
      if I <= High(ADefaults) then Edits[I].Text := ADefaults[I] else Edits[I].Text := '';
    end
    else Edits[I].Text := '';
  end;
  ClientHeight := MulDiv(300 + FInputCount * 78, CurrentPPI, 96);
  ApplyKind;
end;

procedure TRhemDialogForm.FormShow(Sender: TObject);
begin
  if FInputCount > 0 then
  begin
    ActiveControl := EditInput;
    EditInput.SelectAll;
  end
  else
    ActiveControl := ButtonConfirm;
end;

procedure TRhemDialogForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    ModalResult := mrCancel;
    Key := 0;
  end
  else if Key = VK_RETURN then
  begin
    ModalResult := mrOk;
    Key := 0;
  end;
end;

class function TRhemDialogForm.ShowDialog(const ATitle, AMessage: string; const AKind: TRhemDialogKind;
  const AConfirmText, ACancelText: string; const AInput: Boolean; const ADefault: string;
  const APassword: Boolean): Boolean;
var
  Form: TRhemDialogForm;
begin
  Form := TRhemDialogForm.Create(nil);
  try
    Form.Setup(ATitle, AMessage, AConfirmText, ACancelText, AKind, AInput, ADefault, APassword);
    Result := Form.ShowModal = mrOk;
  finally
    Form.Free;
  end;
end;

class function TRhemDialogForm.AskText(const ATitle, AMessage, ADefault: string; out AValue: string;
  const APassword: Boolean; const AConfirmText, ALabel: string): Boolean;
var
  Form: TRhemDialogForm;
begin
  AValue := ADefault;
  Form := TRhemDialogForm.Create(nil);
  try
    Form.Setup(ATitle, AMessage, AConfirmText, 'Cancelar', rdkQuestion, True, ADefault, APassword);
    Form.FieldInput.Caption := ALabel;
    Result := Form.ShowModal = mrOk;
    if Result then AValue := Form.EditInput.Text;
  finally
    Form.Free;
  end;
end;

class function TRhemDialogForm.AskFields(const ATitle, AMessage: string;
  const ALabels, ADefaults: TArray<string>; out AValues: TArray<string>;
  const AConfirmText: string): Boolean;
var
  Form: TRhemDialogForm;
  I: Integer;
begin
  AValues := Copy(ADefaults);
  SetLength(AValues, Length(ALabels));
  Form := TRhemDialogForm.Create(nil);
  try
    Form.SetupFields(ATitle, AMessage, AConfirmText, 'Cancelar', rdkQuestion,
      ALabels, ADefaults, False);
    Result := Form.ShowModal = mrOk;
    if Result then
    begin
      for I := 0 to High(ALabels) do
        case I of
          0: AValues[I] := Form.EditInput.Text;
          1: AValues[I] := Form.EditInput2.Text;
          2: AValues[I] := Form.EditInput3.Text;
        else
          AValues[I] := Form.EditInput4.Text;
        end;
    end;
  finally
    Form.Free;
  end;
end;

class procedure TRhemDialogForm.Info(const ATitle, AMessage: string);
var Form: TRhemDialogForm;
begin
  Form := TRhemDialogForm.Create(nil);
  try
    Form.Setup(ATitle, AMessage, 'Entendi', '', rdkInfo, False, '', False);
    Form.ShowModal;
  finally Form.Free; end;
end;

class procedure TRhemDialogForm.Success(const ATitle, AMessage: string);
var Form: TRhemDialogForm;
begin
  Form := TRhemDialogForm.Create(nil);
  try
    Form.Setup(ATitle, AMessage, 'OK', '', rdkSuccess, False, '', False);
    Form.ShowModal;
  finally Form.Free; end;
end;

class procedure TRhemDialogForm.Warning(const ATitle, AMessage: string);
var Form: TRhemDialogForm;
begin
  Form := TRhemDialogForm.Create(nil);
  try
    Form.Setup(ATitle, AMessage, 'Entendi', '', rdkWarning, False, '', False);
    Form.ShowModal;
  finally Form.Free; end;
end;

class procedure TRhemDialogForm.Error(const ATitle, AMessage: string);
var Form: TRhemDialogForm;
begin
  Form := TRhemDialogForm.Create(nil);
  try
    Form.Setup(ATitle, AMessage, 'Fechar', '', rdkError, False, '', False);
    Form.ShowModal;
  finally Form.Free; end;
end;

class function TRhemDialogForm.Confirm(const ATitle, AMessage: string; const AKind: TRhemDialogKind;
  const AConfirmText, ACancelText: string): Boolean;
begin
  Result := ShowDialog(ATitle, AMessage, AKind, AConfirmText, ACancelText, False);
end;

end.
