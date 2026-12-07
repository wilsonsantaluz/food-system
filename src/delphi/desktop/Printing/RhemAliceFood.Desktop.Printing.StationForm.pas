unit RhemAliceFood.Desktop.Printing.StationForm;

// Modal "Configurar estação": configuração desta máquina (cada computador do restaurante).
//  - Servidor: endereço da máquina servidora na rede (ex.: 192.168.0.10 ou servidor-pdv:8090).
//    Vazio = este computador (o Desktop sobe o servidor local sozinho). Grava em station.ini.
//  - Impressora do caixa: a mesma preferência da tela Impressão (printing.txt, 1ª linha).
// O caixa continua sendo do operador (um caixa aberto por usuário e filial), em qualquer máquina.
// Ao salvar um servidor diferente, o Desktop reinicia para conectar no novo endereço.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  RhemAliceFood.UI.Controls;

type
  TStationForm = class(TForm)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    FieldServer: TRhemFormField;
    EditServer: TEdit;
    ButtonTest: TRhemButton;
    FieldPrinter: TRhemFormField;
    ComboPrinter: TComboBox;
    FooterCard: TRhemCard;
    LabelMessage: TLabel;
    ButtonCancel: TRhemButton;
    ButtonSave: TRhemButton;
    procedure FormShow(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ButtonTestClick(Sender: TObject);
    procedure ButtonSaveClick(Sender: TObject);
    procedure EditorChanged(Sender: TObject);
  private
    FServerChanged: Boolean;
    FOriginalState: string;
  public
    // True quando o servidor mudou (quem chama reinicia o Desktop).
    class function Execute: Boolean;
  end;

implementation

{$R *.dfm}

uses
  RhemAliceFood.Desktop.Core.Http, RhemAliceFood.Desktop.Printing.EscPos, RhemAliceFood.Desktop.Core.Crud,
  RhemAliceFood.Desktop.Printing.Preferences, RhemAliceFood.Desktop.Printing.StationController;

const
  NoPrinter = '(nenhuma: só prévia)';

class function TStationForm.Execute: Boolean;
var
  Form: TStationForm;
  Printer: string;
begin
  Form := TStationForm.Create(nil);
  try
    Form.EditServer.Text := StationServerUrl;
    Form.ComboPrinter.Items.Clear;
    Form.ComboPrinter.Items.Add(NoPrinter);
    for Printer in TEscPos.InstalledPrinters do
      Form.ComboPrinter.Items.Add(Printer);
    Form.ComboPrinter.ItemIndex := Form.ComboPrinter.Items.IndexOf(StationCashPrinter);
    if Form.ComboPrinter.ItemIndex < 0 then
      Form.ComboPrinter.ItemIndex := 0;
    Form.ShowModal;
    Result := Form.FServerChanged;
  finally
    Form.Free;
  end;
end;

procedure TStationForm.FormShow(Sender: TObject);
begin
  FOriginalState := CaptureEditorState([EditServer, ComboPrinter]);
  EditorChanged(nil);
  if EditServer.CanFocus then EditServer.SetFocus;
end;

procedure TStationForm.EditorChanged(Sender: TObject);
begin
  if ButtonSave = nil then Exit;
  ButtonSave.Enabled := CaptureEditorState([EditServer, ComboPrinter]) <> FOriginalState;
  ButtonCancel.Enabled := True;
end;

procedure TStationForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then
  begin
    Key := 0;
    ModalResult := mrCancel;
  end;
end;

procedure TStationForm.ButtonTestClick(Sender: TObject);
begin
  Screen.Cursor := crHourGlass;
  try
    LabelMessage.Caption := TestStationServer(EditServer.Text);
  finally
    Screen.Cursor := crDefault;
  end;
end;

procedure TStationForm.ButtonSaveClick(Sender: TObject);
var
  Printer: string;
begin
  EditorChanged(nil);
  if not ButtonSave.Enabled then Exit;
  Printer := '';
  if ComboPrinter.ItemIndex > 0 then
    Printer := ComboPrinter.Text;
  FServerChanged := SaveStation(EditServer.Text, Printer);
  ModalResult := mrOk;
end;

end.
