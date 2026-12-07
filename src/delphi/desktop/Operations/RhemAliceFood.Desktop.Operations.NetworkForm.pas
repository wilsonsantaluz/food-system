unit RhemAliceFood.Desktop.Operations.NetworkForm;

// Modal "Rede e tablets" (Fase 9.6, ADR-0018), aberta em Salão e mesas › Terminais: assistente de
// implantação dos tablets. Mostra o que GET /v1/establishments/{e}/deployment diagnostica no
// servidor (serviço do Windows, portas HTTP/HTTPS, certificado, publicação do React, firewall,
// endereços de rede, CA interna) e o endereço da PWA com QR Code (ou o do certificado da CA, que o
// tablet instala uma vez). "Testar HTTPS" chama /health pelo endereço escolhido a partir desta
// máquina, validando o certificado como o navegador faria. Sem regra de negócio: a API decide as
// pendências; aqui só se traduz para o português. O QR Code é desenhado (dado dinâmico) com o
// codificador do ACBr (DelphiZXingQRCode), já presente no build.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  Vcl.ExtCtrls, Vcl.Graphics, RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Core.Tasks, RhemAliceFood.UI.Theme, RhemAliceFood.UI.Controls,
  RhemAliceFood.UI.DataGrid;

type
  TNetworkForm = class(TForm)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    QrCard: TRhemCard;
    TabQr: TRhemTabBar;
    ImageQr: TImage;
    LabelQr: TLabel;
    FieldAddress: TRhemFormField;
    ComboAddress: TComboBox;
    GridStatus: TRhemDataGrid;
    LabelIssues: TLabel;
    FooterCard: TRhemCard;
    LabelMessage: TLabel;
    ButtonClose: TRhemButton;
    ButtonCopy: TRhemButton;
    ButtonTest: TRhemButton;
    ButtonRefresh: TRhemButton;
    procedure FormShow(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ButtonRefreshClick(Sender: TObject);
    procedure ButtonTestClick(Sender: TObject);
    procedure ButtonCopyClick(Sender: TObject);
    procedure ComboAddressChange(Sender: TObject);
    procedure TabQrChange(Sender: TObject);
    procedure GridStatusGetCellTone(Sender: TObject; ARow: TJSONObject; AColumn: TRhemGridColumn;
      var ATone: TRhemTone);
  private
    FSession: TDesktopSession;
    FTasks: ITaskRunner;
    FCaUrl: string;
    FCaFingerprint: string;
    FHttpPort: Integer;
    procedure Load;
    procedure ShowReport(const AReport: TJSONObject);
    procedure UpdateQr;
    function SelectedUrl: string;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    class procedure Execute(ASession: TDesktopSession);
    // Pré-visualização de layout (diagnóstico visual, sem sessão).
    procedure Preview;
    // Linhas da grade (item, situação, tom, detalhe) a partir do relatório da API.
    class function StatusRows(const AReport: TJSONObject): TJSONArray; static;
    // Pendência (código estável da API) em português, com a ação sugerida.
    class function IssueText(const ACode: string): string; static;
    // Desenha o QR Code de AText em ABitmap (módulos pretos sobre branco, com margem).
    class procedure PaintQr(const AText: string; const ABitmap: TBitmap; const AModule: Integer); static;
  end;

implementation

{$R *.dfm}

uses
  System.StrUtils, Vcl.Clipbrd, ACBrDelphiZXingQRCode, RhemAliceFood.Desktop.Operations.Gateway,
  RhemAliceFood.Desktop.Operations.NetworkReport;

constructor TNetworkForm.Create(AOwner: TComponent);
begin
  inherited;
  FTasks := NewTaskRunner;
end;

destructor TNetworkForm.Destroy;
begin
  FTasks := nil;
  inherited;
end;

class procedure TNetworkForm.Execute(ASession: TDesktopSession);
var
  Form: TNetworkForm;
begin
  Form := TNetworkForm.Create(nil);
  try
    Form.FSession := ASession;
    Form.ShowModal;
  finally
    Form.Free;
  end;
end;

class function TNetworkForm.IssueText(const ACode: string): string;
begin
  Result := NetworkIssueText(ACode);
end;

class function TNetworkForm.StatusRows(const AReport: TJSONObject): TJSONArray;
begin
  Result := NetworkStatusRows(AReport);
end;

class procedure TNetworkForm.PaintQr(const AText: string; const ABitmap: TBitmap; const AModule: Integer);
const
  Quiet = 2;
var
  Encoder: TDelphiZXingQRCode;
  Row, Column, Size: Integer;
begin
  Encoder := TDelphiZXingQRCode.Create;
  try
    Encoder.Encoding := qrUTF8NoBOM;
    Encoder.QuietZone := Quiet;
    Encoder.Data := AText;
    Size := Encoder.Columns * AModule;
    ABitmap.SetSize(Size, Encoder.Rows * AModule);
    ABitmap.Canvas.Brush.Color := clWhite;
    ABitmap.Canvas.FillRect(Rect(0, 0, ABitmap.Width, ABitmap.Height));
    ABitmap.Canvas.Brush.Color := clBlack;
    for Row := 0 to Encoder.Rows - 1 do
      for Column := 0 to Encoder.Columns - 1 do
        if Encoder.IsBlack[Row, Column] then
          ABitmap.Canvas.FillRect(Rect(Column * AModule, Row * AModule, (Column + 1) * AModule, (Row + 1) * AModule));
  finally
    Encoder.Free;
  end;
end;

procedure TNetworkForm.Preview;
const
  Sample =
    '{"server":{"host_name":"servidor","process":"console"},' +
    '"service":{"name":"RhemAliceFoodServer","installed":true,"state":"running"},' +
    '"http":{"bind":"0.0.0.0","port":8090},' +
    '"https":{"enabled":true,"port":8443,"certificate":{"thumbprint":"","store":"My","found":true,' +
    '"subject":"CN=192.168.1.143","issuer":"RhemAlice-Food CA","not_after":"2027-12-02T00:00:00Z",' +
    '"days_left":365,"dns_names":[]}},' +
    '"web":{"root":"web","published":true,"index":true,"manifest":true,"service_worker":true,"updated_at":"2026-12-02T00:00:00Z"},' +
    '"addresses":["192.168.1.143"],' +
    '"tablet_urls":["https://192.168.1.143:8443/tablet"],' +
    '"setup_urls":["http://192.168.1.143:8090/setup"],' +
    '"ca_certificate":{"available":true,"url":"http://192.168.1.143:8090/rhemalice-food-ca.crt",' +
    '"fingerprint_sha256":"AA:BB:CC:DD:EE:FF:00:11:22:33:44:55:66:77:88:99"},' +
    '"firewall":{"checked":true,"http_open":true,"https_open":true},' +
    '"issues":[]}';
var
  Report: TJSONObject;
begin
  Report := TJSONObject.ParseJSONValue(Sample) as TJSONObject;
  try
    if Report <> nil then ShowReport(Report);
  finally
    Report.Free;
  end;
end;

procedure TNetworkForm.FormShow(Sender: TObject);
begin
  if FSession <> nil then
    HeaderCard.Description := 'Endereço dos tablets da filial ' + FSession.EstablishmentName +
      ' e situação do servidor (serviço, HTTPS, certificado, firewall). F5: atualizar.';
  Load;
end;

procedure TNetworkForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  case Key of
    VK_ESCAPE: ModalResult := mrCancel;
    VK_F5: Load;
  else
    Exit;
  end;
  Key := 0;
end;

procedure TNetworkForm.Load;
var
  Gateway: IOperationsGateway;
  Data: TJSONObject;
begin
  Gateway := NewOperationsGateway(FSession);
  if Gateway = nil then
    Exit;
  Data := nil;
  LabelMessage.Caption := 'Consultando o servidor...';
  FTasks.Run(
    procedure
    begin
      Data := Gateway.Deployment;
    end,
    procedure(AError: string)
    begin
      try
        if AError <> '' then
          LabelMessage.Caption := 'Diagnóstico indisponível: ' + AError
        else
          ShowReport(Data);
      finally
        FreeAndNil(Data);
      end;
    end);
end;

procedure TNetworkForm.ShowReport(const AReport: TJSONObject);
var
  Rows, Issues: TJSONArray;
  Value: TJSONValue;
  Ca: TJSONObject;
  Text, Previous, Url: string;
begin
  if AReport = nil then
    Exit;
  Rows := StatusRows(AReport);
  try
    GridStatus.SetRows(Rows);
  finally
    Rows.Free;
  end;
  Previous := SelectedUrl;
  ComboAddress.Items.Clear;
  for Url in SetupAddresses(AReport, FHttpPort) do
    ComboAddress.Items.Add(Url);
  ComboAddress.ItemIndex := ComboAddress.Items.IndexOf(Previous);
  if (ComboAddress.ItemIndex < 0) and (ComboAddress.Items.Count > 0) then
    ComboAddress.ItemIndex := 0;
  Ca := nil;
  if AReport.GetValue('ca_certificate') is TJSONObject then
    Ca := TJSONObject(AReport.GetValue('ca_certificate'));
  FCaUrl := '';
  FCaFingerprint := '';
  if Ca <> nil then
  begin
    FCaUrl := JsonText(Ca, 'url');
    FCaFingerprint := JsonText(Ca, 'fingerprint_sha256');
  end;
  Issues := nil;
  if AReport.GetValue('issues') is TJSONArray then
    Issues := TJSONArray(AReport.GetValue('issues'));
  Text := '';
  if Issues <> nil then
    for Value in Issues do
      Text := Text + '• ' + IssueText(Value.Value) + sLineBreak;
  if Text = '' then
    Text := 'Tudo pronto para os tablets. No tablet: abra o endereço no Chrome, instale o aplicativo e ' +
      'informe o código de pareamento gerado nesta tela.';
  LabelIssues.Caption := Trim(Text);
  if (Issues = nil) or (Issues.Count = 0) then
    LabelMessage.Caption := 'Servidor pronto para os tablets.'
  else
    LabelMessage.Caption := Format('%d pendência(s) encontrada(s).', [Issues.Count]);
  UpdateQr;
end;

function TNetworkForm.SelectedUrl: string;
begin
  if ComboAddress.ItemIndex >= 0 then
    Result := ComboAddress.Items[ComboAddress.ItemIndex]
  else
    Result := '';
end;

procedure TNetworkForm.UpdateQr;
var
  Text: string;
  Bitmap: TBitmap;
begin
  Text := SelectedUrl;
  if (TabQr.TabIndex = 1) and (Text <> '') and (FCaUrl <> '') then
    Text := CaCertificateUrl(Text, FHttpPort)
  else if TabQr.TabIndex = 1 then
    Text := '';
  if Text = '' then
  begin
    ImageQr.Picture := nil;
    if TabQr.TabIndex = 1 then
      LabelQr.Caption := 'Sem CA interna: com certificado de domínio próprio os tablets já confiam no HTTPS.'
    else
      LabelQr.Caption := 'Sem endereço de rede para os tablets.';
    Exit;
  end;
  Bitmap := TBitmap.Create;
  try
    PaintQr(Text, Bitmap, 6);
    ImageQr.Picture.Assign(Bitmap);
  finally
    Bitmap.Free;
  end;
  if TabQr.TabIndex = 1 then
    LabelQr.Caption := Text + sLineBreak + 'Uma vez por tablet: baixe e instale em Configurações › Segurança › ' +
      'Criptografia e credenciais › Instalar certificado › Certificado CA.' +
      IfThen(FCaFingerprint <> '', sLineBreak + 'Impressão digital SHA-256: ' + FCaFingerprint, '')
  else
    LabelQr.Caption := Text + sLineBreak + 'Conecte o aparelho ao mesmo Wi-Fi do restaurante e escaneie o código. ' +
      'O assistente mostra a plataforma e as etapas de instalação.' +
      IfThen(FCaFingerprint <> '', sLineBreak + 'Impressão digital da CA: ' + FCaFingerprint, '');
end;

procedure TNetworkForm.ComboAddressChange(Sender: TObject);
begin
  UpdateQr;
end;

procedure TNetworkForm.TabQrChange(Sender: TObject);
begin
  UpdateQr;
end;

procedure TNetworkForm.GridStatusGetCellTone(Sender: TObject; ARow: TJSONObject; AColumn: TRhemGridColumn;
  var ATone: TRhemTone);
var
  Tone: string;
begin
  Tone := JsonText(ARow, 'tone');
  if Tone = ToneOk then ATone := rtSuccess
  else if Tone = ToneWarning then ATone := rtWarning
  else if Tone = ToneDanger then ATone := rtDanger
  else ATone := rtNeutral;
end;

procedure TNetworkForm.ButtonRefreshClick(Sender: TObject);
begin
  Load;
end;

procedure TNetworkForm.ButtonCopyClick(Sender: TObject);
begin
  if SelectedUrl = '' then
    Exit;
  Clipboard.AsText := SelectedUrl;
  LabelMessage.Caption := 'Endereço copiado: ' + SelectedUrl;
end;

procedure TNetworkForm.ButtonTestClick(Sender: TObject);
begin
  if SelectedUrl = '' then
    Exit;
  Screen.Cursor := crHourGlass;
  try
    LabelMessage.Caption := TestAddress(SelectedUrl);
  finally
    Screen.Cursor := crDefault;
  end;
end;

end.
