unit RhemAliceFood.Desktop.Users.AccessCenterFrame;

// Tela "Central de acesso" do menu (frame, não modal): endereços reais do servidor para abrir cada
// módulo Web (PDV, pedidos, cozinha, painel, tablet, retaguarda) em outro dispositivo. Os cartões
// quebram em linhas conforme a largura e nunca geram rolagem horizontal. O servidor continua sendo a
// autoridade de autenticação/permissões; aqui só se mostra o que a implantação informa.

interface

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls,
  Vcl.ExtCtrls, Vcl.Graphics, RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Users.AccessController, RhemAliceFood.UI.Controls;

type
  TAccessCenterFrame = class(TFrame, IDesktopPage)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    ScrollCards: TScrollBox;
    FooterCard: TRhemCard;
    LabelMessage: TLabel;
    ButtonNetwork: TRhemButton;
    ButtonRefresh: TRhemButton;
    procedure ButtonRefreshClick(Sender: TObject);
    procedure ButtonNetworkClick(Sender: TObject);
    procedure FrameResize(Sender: TObject);
  private
    FSession: TDesktopSession;
    FController: TAccessController;
    FOrigin: string;
    procedure Load;
    procedure ShowOrigin(const AOrigin: string);
    procedure BuildCards;
    procedure ClearCards;
    function BaseUrl: string;
    function ModuleUrl(const APath: string): string;
    procedure AddCard(const AIndex: Integer; const ATitle, ADescription, AIcon, APath: string);
    function ColumnCount: Integer;
    function CardWidth: Integer;
    function CardHeight: Integer;
    procedure LayoutCards;
    procedure OpenUrl(const AUrl: string);
    procedure CopyUrl(const AUrl: string);
    procedure LinkButtonClick(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure AttachSession(ASession: TDesktopSession);
    procedure SessionChanged;
    // Para layout e conferência sem sessão: desenha os cartões com um endereço de exemplo.
    procedure Preview;
  end;

implementation

{$R *.dfm}

uses
  Winapi.ShellAPI, Vcl.Clipbrd, RhemAliceFood.UI.Theme,
  RhemAliceFood.Desktop.Operations.NetworkForm, RhemAliceFood.Desktop.Core.Tasks, RhemAliceFood.Desktop.Users.Gateway;

type
  TAccessLinkButton = class(TRhemButton)
  public
    Url: string;
    CopyMode: Boolean;
  end;

const
  CardGap = 16;
  CardMinWidth = 450;

constructor TAccessCenterFrame.Create(AOwner: TComponent);
begin
  inherited;
  FController := TAccessController.Create(NewTaskRunner,
    function: IUsersGateway
    begin
      Result := NewUsersGateway(FSession);
    end);
  FController.OnStatus := procedure(AText: string) begin LabelMessage.Caption := AText; end;
  FController.OnBusy := procedure(ABusy: Boolean) begin ButtonRefresh.Enabled := not ABusy; end;
  FController.OnOrigin := procedure(AOrigin: string) begin ShowOrigin(AOrigin); end;
end;

destructor TAccessCenterFrame.Destroy;
begin
  FreeAndNil(FController);
  inherited;
end;

procedure TAccessCenterFrame.AttachSession(ASession: TDesktopSession);
begin
  FSession := ASession;
end;

procedure TAccessCenterFrame.SessionChanged;
begin
  Load;
end;

procedure TAccessCenterFrame.Preview;
begin
  FSession := nil;
  FOrigin := 'http://192.168.1.143:8090';
  BuildCards;
  LabelMessage.Caption := 'Pré-visualização: endereço de exemplo para conferir o layout.';
end;

procedure TAccessCenterFrame.Load;
begin
  if (FSession = nil) or (FSession.Token = '') then
  begin
    FOrigin := '';
    ClearCards;
    LabelMessage.Caption := 'Entre no sistema para ver os endereços deste servidor.';
    Exit;
  end;
  FController.LoadAddresses(FSession.EstablishmentId);
end;

function TAccessCenterFrame.BaseUrl: string;
begin
  Result := FOrigin;
end;

function TAccessCenterFrame.ModuleUrl(const APath: string): string;
begin
  Result := BaseUrl + APath;
end;

procedure TAccessCenterFrame.ShowOrigin(const AOrigin: string);
begin
  FOrigin := AOrigin;
  BuildCards;
end;

function TAccessCenterFrame.ColumnCount: Integer;
var
  Available, MinWidth: Integer;
begin
  // Width (não ClientWidth): não exige janela criada, então vale também em pré-visualização e testes.
  // A barra vertical é sempre descontada: assim a largura não muda quando ela aparece e nunca sobra
  // rolagem horizontal.
  Available := ScrollCards.Width - GetSystemMetrics(SM_CXVSCROLL) - MulDiv(8, CurrentPPI, 96);
  MinWidth := MulDiv(CardMinWidth, CurrentPPI, 96);
  Result := (Available + MulDiv(CardGap, CurrentPPI, 96)) div (MinWidth + MulDiv(CardGap, CurrentPPI, 96));
  if Result < 1 then Result := 1;
  if Result > 3 then Result := 3;
end;

function TAccessCenterFrame.CardWidth: Integer;
var
  Available, Gap, Columns: Integer;
begin
  Gap := MulDiv(CardGap, CurrentPPI, 96);
  Available := ScrollCards.Width - GetSystemMetrics(SM_CXVSCROLL) - MulDiv(8, CurrentPPI, 96);
  Columns := ColumnCount;
  Result := (Available - Gap * (Columns - 1)) div Columns;
  if Result < MulDiv(260, CurrentPPI, 96) then Result := MulDiv(260, CurrentPPI, 96);
end;

function TAccessCenterFrame.CardHeight: Integer;
begin
  Result := MulDiv(212, CurrentPPI, 96);
end;

procedure TAccessCenterFrame.ClearCards;
begin
  while ScrollCards.ControlCount > 0 do ScrollCards.Controls[0].Free;
end;

procedure TAccessCenterFrame.BuildCards;
begin
  ClearCards;
  if BaseUrl = '' then Exit;
  // Um cartão por destino realmente distinto. /tablet e /tablet/pair levam ao mesmo fluxo e
  // /admin não tem retaguarda própria (cai no aplicativo operacional), por isso não entram.
  // /rastreio depende do token de cada pedido e não serve como endereço fixo.
  AddCard(0, 'Página inicial', 'Todos os módulos disponíveis neste servidor.', 'store', '/');
  AddCard(1, 'PDV e caixa', 'Venda de balcão, comandas, recebimento e fechamento.', 'revenue', '/pdv');
  AddCard(2, 'Pedidos e salão', 'Mesas abertas, chamados e acompanhamento do salão.', 'orders', '/pedidos');
  AddCard(3, 'Cozinha digital', 'Produção por estação, sem valores financeiros.', 'utensils', '/cozinha');
  AddCard(4, 'Painel público', 'Acompanhamento dos pedidos em TV ou monitor.', 'ticket', '/painel');
  AddCard(5, 'Tablet e celular do salão', 'Pareamento do aparelho e cardápio na mesa.', 'tablet', '/tablet');
  AddCard(6, 'Configuração do dispositivo', 'Rede e certificado para novos aparelhos.', 'settings', '/setup');
  LayoutCards;
end;

procedure TAccessCenterFrame.AddCard(const AIndex: Integer; const ATitle, ADescription, AIcon, APath: string);
var
  Card: TRhemCard;
  UrlLabel: TLabel;
  ButtonOpen, ButtonCopy: TRhemButton;
  Bitmap: TBitmap;
  Image: TImage;
  Url: string;
  W, H, P, ContentTop, QrSize: Integer;
begin
  W := CardWidth;
  H := CardHeight;
  P := MulDiv(16, CurrentPPI, 96);
  // Filhos com Align = alNone não passam por AdjustClientRect: o conteúdo precisa começar
  // depois do Padding e da faixa de título/descrição pintada pelo cartão.
  // tsCard com título e descrição: faixa de cabeçalho de 26 + 22 + 8 px na escala atual.
  ContentTop := P + MulDiv(56, CurrentPPI, 96);
  QrSize := MulDiv(88, CurrentPPI, 96);
  Url := ModuleUrl(APath);

  Card := TRhemCard.Create(ScrollCards);
  Card.Parent := ScrollCards;
  Card.AutoSize := False;
  Card.SetBounds(0, 0, W, H);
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
  UrlLabel.SetBounds(P, ContentTop, W - P * 2 - QrSize - MulDiv(12, CurrentPPI, 96), MulDiv(20, CurrentPPI, 96));
  UrlLabel.Anchors := [akLeft, akTop, akRight];

  ButtonOpen := TAccessLinkButton.Create(Card);
  ButtonOpen.Parent := Card;
  ButtonOpen.Kind := bkPrimary;
  ButtonOpen.Size := bsSmall;
  ButtonOpen.IconName := 'arrow-right';
  ButtonOpen.Caption := 'Abrir';
  ButtonOpen.Hint := 'Abrir no navegador padrão deste computador';
  ButtonOpen.SetBounds(P, ContentTop + MulDiv(26, CurrentPPI, 96),
    MulDiv(100, CurrentPPI, 96), MulDiv(30, CurrentPPI, 96));
  TAccessLinkButton(ButtonOpen).Url := Url;
  ButtonOpen.OnClick := LinkButtonClick;

  ButtonCopy := TAccessLinkButton.Create(Card);
  ButtonCopy.Parent := Card;
  ButtonCopy.Kind := bkGhost;
  ButtonCopy.Size := bsSmall;
  ButtonCopy.IconName := 'save';
  ButtonCopy.Caption := 'Copiar';
  ButtonCopy.Hint := 'Copiar o endereço completo';
  ButtonCopy.SetBounds(P + MulDiv(108, CurrentPPI, 96), ContentTop + MulDiv(26, CurrentPPI, 96),
    MulDiv(108, CurrentPPI, 96), MulDiv(30, CurrentPPI, 96));
  TAccessLinkButton(ButtonCopy).Url := Url;
  TAccessLinkButton(ButtonCopy).CopyMode := True;
  ButtonCopy.OnClick := LinkButtonClick;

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
    Image.SetBounds(W - P - QrSize, ContentTop, QrSize, QrSize);
    Image.Anchors := [akTop, akRight];
    Image.Hint := 'Escaneie para abrir ' + ATitle;
    Image.ShowHint := True;
  finally
    Bitmap.Free;
  end;
end;

procedure TAccessCenterFrame.LinkButtonClick(Sender: TObject);
begin
  if not (Sender is TAccessLinkButton) then Exit;
  if TAccessLinkButton(Sender).CopyMode then CopyUrl(TAccessLinkButton(Sender).Url)
  else OpenUrl(TAccessLinkButton(Sender).Url);
end;

procedure TAccessCenterFrame.OpenUrl(const AUrl: string);
begin
  if AUrl = '' then Exit;
  ShellExecute(0, 'open', PChar(AUrl), nil, nil, SW_SHOWNORMAL);
  LabelMessage.Caption := 'Abrindo no navegador: ' + AUrl;
end;

procedure TAccessCenterFrame.CopyUrl(const AUrl: string);
begin
  if AUrl = '' then Exit;
  Clipboard.AsText := AUrl;
  LabelMessage.Caption := 'Endereço copiado: ' + AUrl;
end;

procedure TAccessCenterFrame.ButtonRefreshClick(Sender: TObject);
begin
  Load;
end;

procedure TAccessCenterFrame.ButtonNetworkClick(Sender: TObject);
begin
  if FSession <> nil then TNetworkForm.Execute(FSession);
end;

procedure TAccessCenterFrame.LayoutCards;
var
  I, Columns, W, H, Gap, Index: Integer;
begin
  if ScrollCards.ControlCount = 0 then Exit;
  Columns := ColumnCount;
  W := CardWidth;
  H := CardHeight;
  Gap := MulDiv(CardGap, CurrentPPI, 96);
  Index := 0;
  for I := 0 to ScrollCards.ControlCount - 1 do
    if ScrollCards.Controls[I] is TRhemCard then
    begin
      TRhemCard(ScrollCards.Controls[I]).SetBounds((Index mod Columns) * (W + Gap),
        (Index div Columns) * (H + Gap), W, H);
      Inc(Index);
    end;
end;

procedure TAccessCenterFrame.FrameResize(Sender: TObject);
begin
  if ScrollCards <> nil then LayoutCards;
end;

end.
