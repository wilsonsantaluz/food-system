unit RhemAliceFood.Desktop.AccessCenter;

// Central de acesso: endereços reais do servidor para abrir cada módulo Web (PDV, pedidos,
// cozinha, painel, tablet, retaguarda) em outro dispositivo. O servidor continua sendo a
// autoridade de autenticação/permissões; aqui só se mostra o que a implantação informa.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  Vcl.ExtCtrls, Vcl.Graphics, RhemAliceFood.Desktop.Api, RhemAliceFood.UI.Controls;

type
  TAccessCenterForm = class(TForm)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    ScrollCards: TScrollBox;
    FooterCard: TRhemCard;
    LabelMessage: TLabel;
    ButtonNetwork: TRhemButton;
    ButtonRefresh: TRhemButton;
    ButtonClose: TRhemButton;
    procedure FormShow(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ButtonRefreshClick(Sender: TObject);
    procedure ButtonNetworkClick(Sender: TObject);
    procedure FormResize(Sender: TObject);
  private
    FSession: TDesktopSession;
    FRunner: TApiRunner;
    FOrigin: string;
    FLoaded: Boolean;
    FRefreshPending: Boolean;
    procedure Load;
    procedure ShowDeployment(const AReport: TJSONObject);
    procedure BuildCards;
    procedure ClearCards;
    function BaseUrl: string;
    function ModuleUrl(const APath: string): string;
    procedure AddCard(const AIndex: Integer; const ATitle, ADescription, AIcon, APath: string);
    function CardWidth: Integer;
    function CardHeight: Integer;
    procedure OpenUrl(const AUrl: string);
    procedure CopyUrl(const AUrl: string);
    procedure LinkButtonClick(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    class procedure Execute(ASession: TDesktopSession);
    // Para layout e captura sem sessão: desenha os cartões com o endereço do servidor local.
    procedure Preview;
  end;

implementation

{$R *.dfm}

uses
  System.StrUtils, Winapi.ShellAPI, Vcl.Clipbrd, RhemAliceFood.UI.Theme,
  RhemAliceFood.Desktop.Network;

type
  TAccessLinkButton = class(TRhemButton)
  public
    Url: string;
    CopyMode: Boolean;
  end;

const
  CardGap = 16;
  CardMinWidth = 450;

constructor TAccessCenterForm.Create(AOwner: TComponent);
begin
  inherited;
  FRunner := TApiRunner.Create(Self);
end;

class procedure TAccessCenterForm.Execute(ASession: TDesktopSession);
var
  Form: TAccessCenterForm;
begin
  Form := TAccessCenterForm.Create(nil);
  try
    Form.FSession := ASession;
    Form.ShowModal;
  finally
    Form.Free;
  end;
end;

procedure TAccessCenterForm.Preview;
begin
  FSession := nil;
  FOrigin := 'http://192.168.1.143:8090';
  FLoaded := True;
  BuildCards;
  LabelMessage.Caption := 'Pré-visualização: endereço de exemplo para conferir o layout.';
end;

procedure TAccessCenterForm.FormShow(Sender: TObject);
begin
  if not FLoaded then Load;
end;

procedure TAccessCenterForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_ESCAPE then ModalResult := mrCancel
  else if Key = VK_F5 then Load;
end;

procedure TAccessCenterForm.Load;
var
  Token, Path: string;
  Client: TApiClient;
begin
  if FSession = nil then
  begin
    if FOrigin = '' then Preview;
    Exit;
  end;
  if (FSession.Token = '') or (FSession.EstablishmentId = '') then
  begin
    LabelMessage.Caption := 'Entre e selecione o estabelecimento para ver os endereços.';
    Exit;
  end;
  if FRefreshPending then Exit;
  FRefreshPending := True;
  ButtonRefresh.Enabled := False;
  LabelMessage.Caption := 'Consultando os endereços do servidor...';
  Token := FSession.Token;
  Client := FSession.Client;
  Path := '/v1/establishments/' + FSession.EstablishmentId + '/deployment';
  FRunner.Run(
    function: TJSONValue begin Result := Client.Get(Token, Path); end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      FRefreshPending := False;
      ButtonRefresh.Enabled := True;
      if AError <> '' then
      begin
        LabelMessage.Caption := 'Não foi possível consultar os endereços: ' + AError;
        Exit;
      end;
      if AResult is TJSONObject then ShowDeployment(TJSONObject(AResult));
    end);
end;

function TAccessCenterForm.BaseUrl: string;
begin
  Result := FOrigin;
end;

function TAccessCenterForm.ModuleUrl(const APath: string): string;
begin
  Result := BaseUrl + APath;
end;

procedure TAccessCenterForm.ShowDeployment(const AReport: TJSONObject);
var
  TabletUrl, SetupUrl: string;
  Https: TJSONObject;
  Addresses: TJSONArray;
  Value: TJSONValue;
  Port: Integer;
  Origin, Prefix: string;
begin
  TabletUrl := JsonText(AReport, 'tablet_url');
  SetupUrl := JsonText(AReport, 'setup_url');
  Origin := '';
  if TabletUrl <> '' then
  begin
    Prefix := '/tablet';
    if EndsText(Prefix, TabletUrl) then Origin := Copy(TabletUrl, 1, Length(TabletUrl) - Length(Prefix));
  end;
  if (Origin = '') and (SetupUrl <> '') then
  begin
    Prefix := '/setup';
    if EndsText(Prefix, SetupUrl) then Origin := Copy(SetupUrl, 1, Length(SetupUrl) - Length(Prefix));
  end;
  if Origin = '' then
  begin
    Https := nil;
    if AReport.GetValue('https') is TJSONObject then Https := TJSONObject(AReport.GetValue('https'));
    if (Https <> nil) and JsonBool(Https, 'enabled') then
    begin
      Port := JsonInt(Https, 'port');
      Addresses := nil;
      if AReport.GetValue('addresses') is TJSONArray then
        Addresses := TJSONArray(AReport.GetValue('addresses'));
      if (Addresses <> nil) and (Addresses.Count > 0) then
      begin
        Value := Addresses.Items[0];
        Origin := 'https://' + Value.Value;
        if Port <> 443 then Origin := Origin + ':' + IntToStr(Port);
      end;
    end;
  end;
  if Origin = '' then
  begin
    LabelMessage.Caption := 'Nenhum endereço de rede disponível. Confira a conexão e as portas do servidor.';
    Exit;
  end;
  FOrigin := Origin;
  FLoaded := True;
  BuildCards;
  if TabletUrl = '' then
    LabelMessage.Caption := 'Endereços do servidor. O tablet ainda não foi publicado; use Rede e tablets.'
  else
    LabelMessage.Caption := 'Endereços reais deste servidor. Abra, copie ou escaneie o QR no dispositivo.';
end;

function TAccessCenterForm.CardWidth: Integer;
var
  Available: Integer;
begin
  Available := ScrollCards.ClientWidth - MulDiv(8, CurrentPPI, 96);
  Result := (Available - CardGap) div 2;
  if Result < MulDiv(CardMinWidth, CurrentPPI, 96) then
    Result := Available;
  if Result < MulDiv(300, CurrentPPI, 96) then Result := MulDiv(300, CurrentPPI, 96);
end;

function TAccessCenterForm.CardHeight: Integer;
begin
  Result := MulDiv(212, CurrentPPI, 96);
end;

procedure TAccessCenterForm.ClearCards;
begin
  while ScrollCards.ControlCount > 0 do ScrollCards.Controls[0].Free;
end;

procedure TAccessCenterForm.BuildCards;
begin
  ClearCards;
  if BaseUrl = '' then Exit;
  AddCard(0, 'Retaguarda administrativa', 'Empresa, usuários, catálogo, mesas, caixa e relatórios.', 'user', '/admin');
  AddCard(1, 'PDV e caixa', 'Venda de balcão, comandas, recebimento e fechamento.', 'revenue', '/pdv');
  AddCard(2, 'Pedidos e salão', 'Mesas abertas, chamados e acompanhamento do atendimento.', 'orders', '/pedidos');
  AddCard(3, 'Cozinha digital', 'Produção por estação, sem valores financeiros.', 'utensils', '/cozinha');
  AddCard(4, 'Atendimento dos garçons', 'Início de atendimento, cardápio e comandas pelo celular.', 'tablet', '/tablet');
  AddCard(5, 'Tablet e autoatendimento', 'Pareamento do aparelho e cardápio do cliente na mesa.', 'seat', '/tablet/pair');
  AddCard(6, 'Painel público', 'Acompanhamento dos pedidos em TV ou monitor.', 'ticket', '/painel');
  AddCard(7, 'Consultas administrativas', 'Consulta de pedidos, clientes e movimentos do dia.', 'catalog', '/admin');
  AddCard(8, 'Configuração de dispositivos', 'Pareamento, rede, certificado e diagnóstico do servidor.', 'key', '/tablet/pair');
  AddCard(9, 'Rastreamento do pedido', 'Link individual gerado em cada pedido; não use este endereço como link fixo.', 'floor', '/rastreio');
end;

procedure TAccessCenterForm.AddCard(const AIndex: Integer; const ATitle, ADescription, AIcon, APath: string);
var
  Card: TRhemCard;
  UrlLabel, NoteLabel: TLabel;
  ButtonOpen, ButtonCopy: TRhemButton;
  Bitmap: TBitmap;
  Image: TImage;
  Url: string;
  Column, Row, W, H, Left, Top, P: Integer;
begin
  W := CardWidth;
  H := CardHeight;
  P := MulDiv(16, CurrentPPI, 96);
  Column := AIndex mod 2;
  Row := AIndex div 2;
  Left := Column * (W + CardGap);
  Top := Row * (H + CardGap);
  Url := ModuleUrl(APath);

  Card := TRhemCard.Create(ScrollCards);
  Card.Parent := ScrollCards;
  Card.AutoSize := False;
  Card.SetBounds(Left, Top, W, H);
  Card.Title := ATitle;
  Card.Description := ADescription;
  Card.TitleIcon := AIcon;
  Card.Hint := ATitle + ': ' + Url;
  Card.ShowHint := True;

  UrlLabel := TLabel.Create(Card);
  UrlLabel.Parent := Card;
  UrlLabel.AutoSize := False;
  UrlLabel.WordWrap := False;
  UrlLabel.EllipsisPosition := epPathEllipsis;
  UrlLabel.Font.Name := 'Consolas';
  UrlLabel.Font.Size := 9;
  UrlLabel.Font.Color := TRhemTheme.Tokens.TextMuted;
  UrlLabel.Caption := Url;
  UrlLabel.Hint := Url;
  UrlLabel.ShowHint := True;
  UrlLabel.SetBounds(0, 0, W - P * 2 - MulDiv(100, CurrentPPI, 96), MulDiv(22, CurrentPPI, 96));

  ButtonOpen := TAccessLinkButton.Create(Card);
  ButtonOpen.Parent := Card;
  ButtonOpen.Kind := bkPrimary;
  ButtonOpen.Size := bsSmall;
  ButtonOpen.IconName := 'arrow-right';
  ButtonOpen.Caption := 'Abrir';
  ButtonOpen.Hint := 'Abrir no navegador padrão deste computador';
  ButtonOpen.SetBounds(0, MulDiv(30, CurrentPPI, 96), MulDiv(100, CurrentPPI, 96), MulDiv(30, CurrentPPI, 96));
  TAccessLinkButton(ButtonOpen).Url := Url;
  ButtonOpen.OnClick := LinkButtonClick;

  ButtonCopy := TAccessLinkButton.Create(Card);
  ButtonCopy.Parent := Card;
  ButtonCopy.Kind := bkGhost;
  ButtonCopy.Size := bsSmall;
  ButtonCopy.IconName := 'save';
  ButtonCopy.Caption := 'Copiar';
  ButtonCopy.Hint := 'Copiar o endereço completo';
  ButtonCopy.SetBounds(MulDiv(108, CurrentPPI, 96), MulDiv(30, CurrentPPI, 96),
    MulDiv(108, CurrentPPI, 96), MulDiv(30, CurrentPPI, 96));
  TAccessLinkButton(ButtonCopy).Url := Url;
  TAccessLinkButton(ButtonCopy).CopyMode := True;
  ButtonCopy.OnClick := LinkButtonClick;

  if APath = '/rastreio' then
  begin
    NoteLabel := TLabel.Create(Card);
    NoteLabel.Parent := Card;
    NoteLabel.AutoSize := False;
    NoteLabel.WordWrap := True;
    NoteLabel.Font.Color := TRhemTheme.Tokens.TextMuted;
    NoteLabel.Font.Size := 8;
    NoteLabel.Caption := 'Cada pedido tem seu próprio link; o QR vai no comprovante.';
    NoteLabel.SetBounds(0, MulDiv(70, CurrentPPI, 96), W - P * 2 - MulDiv(100, CurrentPPI, 96),
      MulDiv(34, CurrentPPI, 96));
  end;

  // QR com o endereço completo, para configurar o dispositivo sem digitar.
  Bitmap := TBitmap.Create;
  try
    TNetworkForm.PaintQr(Url, Bitmap, 4);
    Image := TImage.Create(Card);
    Image.Parent := Card;
    Image.Center := True;
    Image.Proportional := True;
    Image.Stretch := True;
    Image.Picture.Assign(Bitmap);
    Image.SetBounds(W - P - MulDiv(88, CurrentPPI, 96), 0,
      MulDiv(88, CurrentPPI, 96), MulDiv(88, CurrentPPI, 96));
    Image.Hint := 'Escaneie para abrir ' + ATitle;
    Image.ShowHint := True;
  finally
    Bitmap.Free;
  end;
end;

procedure TAccessCenterForm.LinkButtonClick(Sender: TObject);
begin
  if not (Sender is TAccessLinkButton) then Exit;
  if TAccessLinkButton(Sender).CopyMode then CopyUrl(TAccessLinkButton(Sender).Url)
  else OpenUrl(TAccessLinkButton(Sender).Url);
end;

procedure TAccessCenterForm.OpenUrl(const AUrl: string);
begin
  if AUrl = '' then Exit;
  ShellExecute(0, 'open', PChar(AUrl), nil, nil, SW_SHOWNORMAL);
  LabelMessage.Caption := 'Abrindo no navegador: ' + AUrl;
end;

procedure TAccessCenterForm.CopyUrl(const AUrl: string);
begin
  if AUrl = '' then Exit;
  Clipboard.AsText := AUrl;
  LabelMessage.Caption := 'Endereço copiado: ' + AUrl;
end;

procedure TAccessCenterForm.ButtonRefreshClick(Sender: TObject);
begin
  Load;
end;

procedure TAccessCenterForm.ButtonNetworkClick(Sender: TObject);
begin
  if FSession <> nil then TNetworkForm.Execute(FSession);
end;

procedure TAccessCenterForm.FormResize(Sender: TObject);
var
  I: Integer;
  Card: TRhemCard;
  W, H, Left, Top: Integer;
begin
  if ScrollCards = nil then Exit;
  W := CardWidth;
  H := CardHeight;
  for I := 0 to ScrollCards.ControlCount - 1 do
    if ScrollCards.Controls[I] is TRhemCard then
    begin
      Card := TRhemCard(ScrollCards.Controls[I]);
      Left := (I mod 2) * (W + CardGap);
      Top := (I div 2) * (H + CardGap);
      Card.SetBounds(Left, Top, W, H);
    end;
end;

end.
