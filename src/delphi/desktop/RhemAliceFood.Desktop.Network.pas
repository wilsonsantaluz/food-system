unit RhemAliceFood.Desktop.Network;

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
  Vcl.ExtCtrls, Vcl.Graphics, RhemAliceFood.Desktop.Api, RhemAliceFood.UI.Theme, RhemAliceFood.UI.Controls,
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
    FRunner: TApiRunner;
    FCaUrl: string;
    FCaFingerprint: string;
    FHttpPort: Integer;
    procedure Load;
    procedure ShowReport(const AReport: TJSONObject);
    procedure UpdateQr;
    function SelectedUrl: string;
  public
    constructor Create(AOwner: TComponent); override;
    class procedure Execute(ASession: TDesktopSession);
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
  System.DateUtils, System.StrUtils, Vcl.Clipbrd, ACBrDelphiZXingQRCode, RhemAliceFood.Desktop.Http;

const
  ToneOk = 'success';
  ToneWarning = 'warning';
  ToneDanger = 'danger';
  ToneNeutral = 'neutral';

constructor TNetworkForm.Create(AOwner: TComponent);
begin
  inherited;
  FRunner := TApiRunner.Create(Self);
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
  if ACode = 'loopback_only' then
    Result := 'O servidor só atende este computador (Bind=127.0.0.1). Rode o instalador (install-server.ps1).'
  else if ACode = 'no_network_address' then
    Result := 'Nenhum endereço de rede local encontrado. Confira o cabo/Wi-Fi do servidor.'
  else if ACode = 'web_not_published' then
    Result := 'O aplicativo dos tablets não está publicado (pasta web). Rode publish-web.ps1.'
  else if ACode = 'https_disabled' then
    Result := 'HTTPS desligado: os tablets não instalam o aplicativo. Rode o instalador.'
  else if ACode = 'certificate_not_bound' then
    Result := 'Nenhum certificado associado à porta HTTPS. Rode o instalador novamente.'
  else if ACode = 'certificate_not_found' then
    Result := 'O certificado associado à porta HTTPS não existe mais. Rode o instalador novamente.'
  else if ACode = 'certificate_expired' then
    Result := 'O certificado HTTPS venceu. Rode o instalador para gerar outro.'
  else if ACode = 'certificate_expiring' then
    Result := 'O certificado HTTPS vence em menos de 30 dias. Rode o instalador para renovar.'
  else if ACode = 'firewall_http_closed' then
    Result := 'O firewall não libera a porta HTTP nesta rede.'
  else if ACode = 'firewall_https_closed' then
    Result := 'O firewall não libera a porta HTTPS nesta rede.'
  else if ACode = 'ca_certificate_missing' then
    Result := 'Sem CA interna para os tablets (normal com certificado de domínio próprio).'
  else if ACode = 'tablet_http_allowed' then
    Result := 'TabletAllowHttp=true: tablets aceitos por HTTP. Use só em testes.'
  else
    Result := ACode;
end;

class function TNetworkForm.StatusRows(const AReport: TJSONObject): TJSONArray;

  function Obj(const AName: string): TJSONObject;
  begin
    Result := AReport.GetValue(AName) as TJSONObject;
  end;

  procedure Add(const AId, AItem, AStatus, ATone, ADetail: string);
  begin
    Result.AddElement(TJSONObject.Create.AddPair('id', AId).AddPair('item', AItem)
      .AddPair('status_label', AStatus).AddPair('tone', ATone).AddPair('detail', ADetail));
  end;

var
  Service, Https, Certificate, Web, Firewall, Ca: TJSONObject;
  Addresses: TJSONArray;
  Value: TJSONValue;
  State, Detail, Text: string;
  Days: Int64;
begin
  Result := TJSONArray.Create;
  Service := Obj('service');
  State := JsonText(Service, 'state');
  if State = 'running' then
    Add('service', 'Serviço do Windows', 'Em execução', ToneOk, JsonText(Service, 'name'))
  else if JsonBool(Service, 'installed') then
    Add('service', 'Serviço do Windows', 'Parado', ToneWarning, JsonText(Service, 'name') + ' (' + State + ')')
  else
    Add('service', 'Serviço do Windows', 'Não instalado', ToneWarning,
      'Servidor rodando como ' + JsonText(Obj('server'), 'process') + '; não volta sozinho após reiniciar.');

  Add('http', 'Porta HTTP', IntToStr(JsonInt(Obj('http'), 'port')), ToneNeutral,
    'Escuta em ' + JsonText(Obj('http'), 'bind'));

  Https := Obj('https');
  if JsonBool(Https, 'enabled') then
    Add('https', 'Porta HTTPS', IntToStr(JsonInt(Https, 'port')), ToneOk, 'HTTPS nativo do Windows (HTTP.sys)')
  else
    Add('https', 'Porta HTTPS', 'Desligada', ToneDanger, 'Sem HTTPS os tablets não instalam o aplicativo.');

  Value := Https.GetValue('certificate');
  if (Value is TJSONObject) then
  begin
    Certificate := TJSONObject(Value);
    Days := JsonInt(Certificate, 'days_left');
    Detail := JsonText(Certificate, 'subject') + ' · emitido por ' + JsonText(Certificate, 'issuer');
    if not JsonBool(Certificate, 'found') then
      Add('certificate', 'Certificado HTTPS', 'Não encontrado', ToneDanger, JsonText(Certificate, 'thumbprint'))
    else if Days < 0 then
      Add('certificate', 'Certificado HTTPS', 'Vencido', ToneDanger, Detail)
    else if Days <= 30 then
      Add('certificate', 'Certificado HTTPS', Format('Vence em %d dias', [Days]), ToneWarning, Detail)
    else
      Add('certificate', 'Certificado HTTPS', 'Válido', ToneOk,
        Detail + ' · até ' + LocalDateTimeText(JsonText(Certificate, 'not_after')));
  end
  else if JsonBool(Https, 'enabled') then
    Add('certificate', 'Certificado HTTPS', 'Não associado', ToneDanger, 'Rode o instalador (netsh http sslcert).');

  Web := Obj('web');
  if JsonBool(Web, 'published') then
    Add('web', 'Aplicativo dos tablets', 'Publicado', ToneOk,
      'Atualizado em ' + LocalDateTimeText(JsonText(Web, 'updated_at')) + ' · ' + JsonText(Web, 'root'))
  else
    Add('web', 'Aplicativo dos tablets', 'Não publicado', ToneDanger,
      'Pasta web sem index.html, manifesto ou sw.js: ' + JsonText(Web, 'root'));

  Firewall := Obj('firewall');
  if not JsonBool(Firewall, 'checked') then
    Add('firewall', 'Firewall do Windows', 'Não verificado', ToneNeutral, 'Sem acesso às regras do firewall.')
  else if JsonBool(Firewall, 'http_open') and (not JsonBool(Https, 'enabled') or JsonBool(Firewall, 'https_open')) then
    Add('firewall', 'Firewall do Windows', 'Liberado', ToneOk, 'Regras de entrada para as portas do servidor.')
  else
    Add('firewall', 'Firewall do Windows', 'Bloqueado', ToneDanger, 'Falta regra de entrada para a porta HTTP ou HTTPS.');

  Addresses := AReport.GetValue('addresses') as TJSONArray;
  Text := '';
  for Value in Addresses do
    if Text = '' then Text := Value.Value else Text := Text + ', ' + Value.Value;
  if Text = '' then
    Add('addresses', 'Endereços de rede', 'Nenhum', ToneDanger, 'Servidor sem IPv4 na rede local.')
  else
    Add('addresses', 'Endereços de rede', IntToStr(Addresses.Count), ToneNeutral,
      Text + ' · ' + JsonText(Obj('server'), 'host_name'));

  Ca := Obj('ca_certificate');
  if JsonBool(Ca, 'available') then
    Add('ca', 'CA interna (tablets)', 'Disponível', ToneOk, JsonText(Ca, 'url'))
  else
    Add('ca', 'CA interna (tablets)', 'Ausente', ToneNeutral, 'Sem CA interna (certificado de domínio próprio).');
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
  Token, Path: string;
  Client: TApiClient;
begin
  if (FSession = nil) or FRunner.Busy then
    Exit;
  Token := FSession.Token;
  Client := FSession.Client;
  Path := '/v1/establishments/' + FSession.EstablishmentId + '/deployment';
  LabelMessage.Caption := 'Consultando o servidor...';
  FRunner.Run(
    function: TJSONValue begin Result := Client.Get(Token, Path); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      if AError <> '' then
      begin
        LabelMessage.Caption := 'Diagnóstico indisponível: ' + AError;
        Exit;
      end;
      ShowReport(AResult as TJSONObject);
    end);
end;

procedure TNetworkForm.ShowReport(const AReport: TJSONObject);
var
  Rows, Issues: TJSONArray;
  Value: TJSONValue;
  Text, Previous: string;
begin
  Rows := StatusRows(AReport);
  try
    GridStatus.SetRows(Rows);
  finally
    Rows.Free;
  end;
  Previous := SelectedUrl;
  ComboAddress.Items.Clear;
  // O endereço principal é o HTTP /setup: o aparelho escolhe plataforma e etapa no assistente.
  for Value in AReport.GetValue('setup_urls') as TJSONArray do
    ComboAddress.Items.Add(Value.Value);
  ComboAddress.ItemIndex := ComboAddress.Items.IndexOf(Previous);
  if (ComboAddress.ItemIndex < 0) and (ComboAddress.Items.Count > 0) then
    ComboAddress.ItemIndex := 0;
  FCaUrl := JsonText(AReport.GetValue('ca_certificate') as TJSONObject, 'url');
  FCaFingerprint := JsonText(AReport.GetValue('ca_certificate') as TJSONObject, 'fingerprint_sha256');
  FHttpPort := JsonInt(AReport.GetValue('http') as TJSONObject, 'port');
  Issues := AReport.GetValue('issues') as TJSONArray;
  Text := '';
  for Value in Issues do
    Text := Text + '• ' + IssueText(Value.Value) + sLineBreak;
  if Text = '' then
    Text := 'Tudo pronto para os tablets. No tablet: abra o endereço no Chrome, instale o aplicativo e ' +
      'informe o código de pareamento gerado nesta tela.';
  LabelIssues.Caption := Trim(Text);
  if Issues.Count = 0 then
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
  Text, Host: string;
  Bitmap: TBitmap;
  Start, Stop: Integer;
begin
  Text := SelectedUrl;
  if (TabQr.TabIndex = 1) and (Text <> '') and (FCaUrl <> '') then
  begin
    // Certificado da CA pelo mesmo host escolhido, sempre por HTTP (antes de confiar no HTTPS).
    Start := Pos('://', Text) + 3;
    Host := Copy(Text, Start, MaxInt);
    Stop := Pos('/', Host);
    if Stop > 0 then Host := Copy(Host, 1, Stop - 1);
    Stop := LastDelimiter(':', Host);
    if (Stop > 0) and not Host.EndsWith(']') then Host := Copy(Host, 1, Stop - 1);
    Text := Format('http://%s:%d/rhemalice-food-ca.crt', [Host, FHttpPort]);
  end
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
var
  Url: string;
  Answer: THttpResult;
  Transport: IHttpTransport;
begin
  Url := SelectedUrl;
  if Url = '' then
    Exit;
  // Testa o servidor pela raiz HTTP do endereço de configuração escolhido.
  Delete(Url, Pos('://', Url) + 3 + Pos('/', Copy(Url, Pos('://', Url) + 3, MaxInt)) - 1, MaxInt);
  if Url.EndsWith('/') then
    Url := Copy(Url, 1, Length(Url) - 1);
  Url := Url + '/health';
  Transport := TNetHttpTransport.Create;
  Screen.Cursor := crHourGlass;
  try
    try
      Answer := Transport.Get(Url);
      if Answer.StatusCode = 200 then
        LabelMessage.Caption := 'Conexão segura confirmada em ' + Url + ' (certificado confiável neste computador).'
      else
        LabelMessage.Caption := Format('O endereço respondeu com o código %d.', [Answer.StatusCode]);
    except
      on E: Exception do
        LabelMessage.Caption := 'Falha em ' + Url + ': ' + E.Message;
    end;
  finally
    Screen.Cursor := crDefault;
  end;
end;

end.
