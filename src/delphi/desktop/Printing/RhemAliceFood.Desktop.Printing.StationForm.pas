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
    function TypedUrl: string;
  public
    // True quando o servidor mudou (quem chama reinicia o Desktop).
    class function Execute: Boolean;
  end;

// Impressora do caixa desta estação ('' = nenhuma, só prévia).
function StationCashPrinter: string;
procedure SaveStationCashPrinter(const APrinter: string);

implementation

{$R *.dfm}

uses
  System.IOUtils, RhemAliceFood.Desktop.Core.Http, RhemAliceFood.Desktop.Core.Theme, RhemAliceFood.Desktop.Printing.EscPos,
  RhemAliceFood.Desktop.Core.Crud;

const
  NoPrinter = '(nenhuma: só prévia)';

function PrintingFile: string;
begin
  // Mesmo arquivo da tela Impressão: linha 1 = impressora do caixa, linha 2 = impressão automática.
  Result := TPath.Combine(ExtractFilePath(TThemeManager.DefaultPreferenceFile), 'printing.txt');
end;

function StationCashPrinter: string;
var
  Lines: TArray<string>;
begin
  Result := '';
  try
    if TFile.Exists(PrintingFile) then
    begin
      Lines := TFile.ReadAllLines(PrintingFile, TEncoding.UTF8);
      if Length(Lines) > 0 then
        Result := Trim(Lines[0]);
    end;
  except
    Result := '';
  end;
end;

procedure SaveStationCashPrinter(const APrinter: string);
var
  Lines: TArray<string>;
begin
  Lines := ['', '0'];
  if TFile.Exists(PrintingFile) then
    Lines := TFile.ReadAllLines(PrintingFile, TEncoding.UTF8);
  if Length(Lines) = 0 then
    SetLength(Lines, 1);
  Lines[0] := APrinter;
  ForceDirectories(ExtractFilePath(PrintingFile));
  TFile.WriteAllLines(PrintingFile, Lines, TEncoding.UTF8);
end;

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

function TStationForm.TypedUrl: string;
begin
  Result := NormalizeServerUrl(EditServer.Text, TApiHealthClient.PortFromEnvironment);
end;

procedure TStationForm.ButtonTestClick(Sender: TObject);
var
  Url: string;
  Answer: THttpResult;
  Transport: IHttpTransport;
begin
  Transport := TNetHttpTransport.Create;
  Url := TypedUrl;
  if Url = '' then
    Url := 'http://127.0.0.1:' + IntToStr(TApiHealthClient.PortFromEnvironment);
  Screen.Cursor := crHourGlass;
  try
    try
      Answer := Transport.Get(Url + '/health');
      if Answer.StatusCode = 200 then
        LabelMessage.Caption := 'Servidor respondeu em ' + Url + '.'
      else
        LabelMessage.Caption := Format('O endereço respondeu com o código %d: confira se é o servidor do ' +
          'RhemAlice-Food.', [Answer.StatusCode]);
    except
      on E: Exception do
        LabelMessage.Caption := 'Sem resposta em ' + Url + ': ' + E.Message;
    end;
  finally
    Screen.Cursor := crDefault;
  end;
end;

procedure TStationForm.ButtonSaveClick(Sender: TObject);
var
  Url: string;
begin
  EditorChanged(nil);
  if not ButtonSave.Enabled then Exit;
  Url := TypedUrl;
  FServerChanged := Url <> StationServerUrl;
  SaveStationServerUrl(Url);
  if ComboPrinter.ItemIndex > 0 then
    SaveStationCashPrinter(ComboPrinter.Text)
  else
    SaveStationCashPrinter('');
  ModalResult := mrOk;
end;

end.
