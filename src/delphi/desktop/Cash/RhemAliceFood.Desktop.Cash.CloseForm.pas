unit RhemAliceFood.Desktop.Cash.CloseForm;

// Modal "Fechar caixa" (fechamento cego, CX-04): o operador informa o valor contado de cada forma
// (escolhe a forma na lista, digita o valor e tecla Enter). Forma sem valor conta zero. O esperado
// e a diferença só aparecem depois de fechar, na tela Caixa. Devolve o corpo do POST .../close.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.UI.Controls, RhemAliceFood.UI.DataGrid;

type
  TCashCloseForm = class(TForm)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    GridCount: TRhemDataGrid;
    CountRow: TRhemCard;
    FieldCounted: TRhemFormField;
    EditCounted: TEdit;
    ButtonSet: TRhemButton;
    FieldNote: TRhemFormField;
    EditNote: TEdit;
    FooterCard: TRhemCard;
    LabelMessage: TLabel;
    ButtonBack: TRhemButton;
    ButtonClose: TRhemButton;
    procedure FormShow(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure GridCountSelectionChanged(Sender: TObject);
    procedure GridCountRowActivate(Sender: TObject; ARow: TJSONObject);
    procedure ButtonSetClick(Sender: TObject);
    procedure ButtonCloseClick(Sender: TObject);
  private
    FBody: string;
  public
    // AMethods: "id=descrição" das formas que entram no fechamento. Devolve o JSON ou ''.
    class function Execute(const AMethods: TStringList): string;
  end;

implementation

{$R *.dfm}

uses
  Vcl.Dialogs, RhemAliceFood.UI.Dialog;

class function TCashCloseForm.Execute(const AMethods: TStringList): string;
var
  Form: TCashCloseForm;
  Rows: TJSONArray;
  I: Integer;
begin
  Form := TCashCloseForm.Create(nil);
  try
    Rows := TJSONArray.Create;
    try
      for I := 0 to AMethods.Count - 1 do
        Rows.AddElement(TJSONObject.Create.AddPair('id', AMethods.Names[I])
          .AddPair('description', AMethods.ValueFromIndex[I]).AddPair('counted', ''));
      Form.GridCount.SetRows(Rows);
    finally
      Rows.Free;
    end;
    if Form.ShowModal = mrOk then
      Result := Form.FBody
    else
      Result := '';
  finally
    Form.Free;
  end;
end;

procedure TCashCloseForm.FormShow(Sender: TObject);
begin
  GridCount.SetFocus;
end;

procedure TCashCloseForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    ModalResult := mrCancel;
  end
  else if (Key = VK_RETURN) and (ActiveControl = EditCounted) then
  begin
    Key := 0;
    ButtonSetClick(nil);
  end;
end;

procedure TCashCloseForm.GridCountSelectionChanged(Sender: TObject);
var
  Row: TJSONObject;
begin
  Row := GridCount.FocusedRow;
  if Row = nil then
    Exit;
  FieldCounted.Caption := 'Valor contado · ' + JsonText(Row, 'description');
  EditCounted.Text := JsonText(Row, 'counted');
end;

procedure TCashCloseForm.GridCountRowActivate(Sender: TObject; ARow: TJSONObject);
begin
  EditCounted.SetFocus;
  EditCounted.SelectAll;
end;

procedure TCashCloseForm.ButtonSetClick(Sender: TObject);
var
  Row: TJSONObject;
  Cents: Int64;
begin
  Row := GridCount.FocusedRow;
  if Row = nil then
  begin
    LabelMessage.Caption := 'Escolha a forma na lista.';
    Exit;
  end;
  if (Trim(EditCounted.Text) <> '') and (not ParseCents(Trim(EditCounted.Text), Cents) or (Cents < 0)) then
  begin
    FieldCounted.ErrorText := 'Valor inválido.';
    Exit;
  end;
  FieldCounted.ErrorText := '';
  Row.RemovePair('counted').Free;
  if Trim(EditCounted.Text) = '' then
    Row.AddPair('counted', '')
  else
    Row.AddPair('counted', FormatCents(Cents));
  GridCount.Rebuild;
  GridCount.SetFocus;
end;

procedure TCashCloseForm.ButtonCloseClick(Sender: TObject);
var
  Body, Line: TJSONObject;
  Counted: TJSONArray;
  Row: TJSONObject;
  Cents: Int64;
begin
  if not TRhemDialog.Confirm('Fechar caixa',
    'Fechar o caixa com os valores informados? Depois de fechado não é possível alterar.',
    rdkWarning, 'Fechar caixa', 'Cancelar') then
    Exit;
  Body := TJSONObject.Create;
  try
    Counted := TJSONArray.Create;
    Body.AddPair('counted', Counted);
    // Forma sem valor conta zero.
    for Row in GridCount.Model.Rows do
      if (JsonText(Row, 'counted') <> '') and ParseCents(JsonText(Row, 'counted'), Cents) then
      begin
        Line := TJSONObject.Create;
        Line.AddPair('payment_method_id', JsonText(Row, 'id'));
        Line.AddPair('amount_cents', TJSONNumber.Create(Cents));
        Counted.AddElement(Line);
      end;
    if Trim(EditNote.Text) <> '' then
      Body.AddPair('note', Trim(EditNote.Text));
    FBody := Body.ToJSON;
  finally
    Body.Free;
  end;
  ModalResult := mrOk;
end;

end.
