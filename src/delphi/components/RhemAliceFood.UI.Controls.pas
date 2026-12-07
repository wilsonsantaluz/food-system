unit RhemAliceFood.UI.Controls;

// Componentes visuais reutilizáveis do RhemAlice-Food (pacote RhemAliceFoodR).
// Todos são colocados e configurados no Form Designer (propriedades publicadas e
// serializadas no .dfm) e pintados com os design tokens de RhemAliceFood.UI.Theme.
//
//  TRhemCard            contêiner com título/descrição (cartão, fundo da página ou superfície elevada)
//  TRhemButton          botão com ícone, variantes (primário, secundário, fantasma, perigo) e dica
//  TRhemStatusIndicator indicador de situação (ponto + texto, opcionalmente em pílula)
//  TRhemTabBar          navegação por abas moderna; pode controlar um TCardPanel
//  TRhemSearchBox       pesquisa com ícone, limpar e atraso configurável
//  TRhemPagination      contagem de registros, tamanho da página e navegação
//  TRhemFormField       rótulo + editor + ajuda/erro, com caixa arredondada para TEdit/TMemo
//
// Nenhuma regra de negócio: os componentes apenas exibem e disparam eventos.

interface

uses
  System.Classes, System.Types, System.SysUtils, Winapi.Windows, Winapi.Messages,
  Vcl.Controls, Vcl.Graphics, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Menus, Vcl.WinXPanels, Vcl.Forms,
  RhemAliceFood.UI.Theme;

const
  // Seleciona a aba wParam de um TRhemTabBar (útil para automação de testes de interface).
  CM_RHEMSELECTTAB = WM_USER + $5A2;

type
  // Base: repinta quando o VCL Style muda; fonte Segoe UI dimensionada por DPI na pintura.
  TRhemCustomControl = class(TCustomControl)
  private
    procedure CMStyleChanged(var Message: TMessage); message CM_STYLECHANGED;
    procedure CMEnabledChanged(var Message: TMessage); message CM_ENABLEDCHANGED;
    procedure CMTextChanged(var Message: TMessage); message CM_TEXTCHANGED;
    procedure WMEraseBkgnd(var Message: TWmEraseBkgnd); message WM_ERASEBKGND;
  protected
    function Tokens: TRhemTokens;
    function S(const AValue: Integer): Integer; // escala lógica -> física
    // Foco visível somente após navegação por teclado (indicadores de foco do Windows).
    function ShowFocusCue: Boolean;
    procedure SetFont(const ASizePt: Integer; const AColor: TColor; const AStyle: TFontStyles = []);
    procedure StyleChanged; virtual;
    procedure CreateParams(var Params: TCreateParams); override;
  public
    constructor Create(AOwner: TComponent); override;
  end;

  // cvCard: superfície com borda; cvElevated/cvSubtle: superfície destacada; cvPage: fundo da
  // página; cvTransparent: contêiner de layout que assume a cor do pai (barras de ferramentas).
  TRhemCardVariant = (cvCard, cvElevated, cvPage, cvSubtle, cvTransparent);
  // tsCard: título de cartão; tsPage: título da página; tsMetric: indicador (ícone, valor grande, legenda).
  TRhemTitleStyle = (tsCard, tsPage, tsMetric);

  TRhemCard = class(TRhemCustomControl)
  private
    FTitle, FDescription: string;
    FVariant: TRhemCardVariant;
    FTitleIcon: string;
    FTitleStyle: TRhemTitleStyle;
    FTitleInline: Boolean;
    FHover: Boolean;
    procedure SetTitleStyle(const Value: TRhemTitleStyle);
    procedure SetTitleInline(const Value: Boolean);
    procedure SetTitle(const Value: string);
    procedure SetDescription(const Value: string);
    procedure SetVariant(const Value: TRhemCardVariant);
    procedure SetTitleIcon(const Value: string);
    procedure CMRhemSurface(var Message: TMessage); message CM_RHEMSURFACE;
    function HeaderHeight: Integer;
    // Respiro e destaque impostos pelo componente (a VCL não tem folha de estilo): valem para
    // qualquer .dfm, mesmo com Padding zerado.
    function MetricsInset: Integer;
    function ShadowSize: Integer;
    function MetricColor: TColor;
    procedure UpdateHover;
    procedure CMMouseEnter(var Message: TMessage); message CM_MOUSEENTER;
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
    procedure PaintSurface;
    procedure PaintMetric;
  protected
    procedure Paint; override;
    procedure AdjustClientRect(var Rect: TRect); override;
    // AutoSize: a altura vem do conteúdo (título, padding e filhos), calculada em tempo de
    // execução na escala atual. O valor salvo no .dfm (inclusive pelo designer em outra escala)
    // deixa de importar. Use em cabeçalhos, barras de botões e linhas de campos.
    function CanAutoSize(var NewWidth, NewHeight: Integer): Boolean; override;
    // Liga o AutoSize sozinho nos cartões de layout (ver IsLayoutOnly): ninguém precisa
    // lembrar de marcar nada no .dfm e o designer da IDE não consegue estragar a altura.
    procedure Loaded; override;
  public
    constructor Create(AOwner: TComponent); override;
    function SurfaceColor: TColor;
    // True quando o cartão só tem botões, campos, rótulos e cartões do mesmo tipo (nada de
    // grades, listas ou posição livre): a altura pode vir do conteúdo.
    function IsLayoutOnly: Boolean;
  published
    property Title: string read FTitle write SetTitle;
    property TitleIcon: string read FTitleIcon write SetTitleIcon;
    property Description: string read FDescription write SetDescription;
    property Variant: TRhemCardVariant read FVariant write SetVariant default cvCard;
    property TitleStyle: TRhemTitleStyle read FTitleStyle write SetTitleStyle default tsCard;
    // True: título/descrição à esquerda sem empurrar os filhos (cabeçalho com botões à direita).
    property TitleInline: Boolean read FTitleInline write SetTitleInline default False;
    property Align;
    property AlignWithMargins;
    property Anchors;
    property AutoSize;
    property Constraints;
    property Enabled;
    property Hint;
    property Margins;
    property Padding;
    property ParentShowHint;
    property PopupMenu;
    property ShowHint;
    property TabOrder;
    property TabStop;
    property Visible;
    property OnClick;
    property OnDblClick;
    property OnResize;
  end;

  TRhemButtonKind = (bkSecondary, bkPrimary, bkGhost, bkDanger, bkDangerGhost);
  TRhemButtonSize = (bsNormal, bsSmall);

  TRhemButton = class(TRhemCustomControl)
  private
    FKind: TRhemButtonKind;
    FSize: TRhemButtonSize;
    FIconName: string;
    FIconOnly: Boolean;
    FHover, FPressed: Boolean;
    FModalResult: TModalResult;
    FStatusColor: TColor;
    procedure SetKind(const Value: TRhemButtonKind);
    procedure SetStatusColor(const Value: TColor);
    procedure SetIconName(const Value: string);
    procedure SetIconOnly(const Value: Boolean);
    procedure SetSize(const Value: TRhemButtonSize);
    procedure CMMouseEnter(var Message: TMessage); message CM_MOUSEENTER;
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
    procedure WMSetFocus(var Message: TWMSetFocus); message WM_SETFOCUS;
    procedure WMKillFocus(var Message: TWMKillFocus); message WM_KILLFOCUS;
    procedure CMDialogChar(var Message: TCMDialogChar); message CM_DIALOGCHAR;
    procedure BMClick(var Message: TMessage); message BM_CLICK;
    procedure Colors(out AFill, ABorder, AText: TColor);
  protected
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    function CanAutoSize(var NewWidth, NewHeight: Integer): Boolean; override;
  public
    constructor Create(AOwner: TComponent); override;
    // A altura do botão é sempre a padrão (normal ou pequena) na escala atual, mesmo alinhado
    // (o alinhamento do VCL estica a altura sem passar por CanResize): o .dfm e o layout não
    // conseguem espremer nem esticar o botão.
    procedure SetBounds(ALeft, ATop, AWidth, AHeight: Integer); override;
    procedure Click; override;
    function NaturalHeight: Integer;
  published
    property Kind: TRhemButtonKind read FKind write SetKind default bkSecondary;
    property Size: TRhemButtonSize read FSize write SetSize default bsNormal;
    property IconName: string read FIconName write SetIconName;
    // Mostra só o ícone; Caption continua sendo o nome acessível e a dica (se Hint vazio).
    property IconOnly: Boolean read FIconOnly write SetIconOnly default False;
    property ModalResult: TModalResult read FModalResult write FModalResult default mrNone;
    // Cor de situação (ex.: mesa livre, em atendimento, em fechamento): borda destacada que NÃO
    // segue o tema, para o botão não ficar "chapado" no estilo. clNone = sem destaque.
    property StatusColor: TColor read FStatusColor write SetStatusColor default clNone;
    property Action;
    property Align;
    property AlignWithMargins;
    property Anchors;
    property AutoSize;
    property Caption;
    property Constraints;
    property Enabled;
    property Hint;
    property Margins;
    property ParentShowHint;
    property PopupMenu;
    property ShowHint;
    property TabOrder;
    property TabStop default True;
    property Visible;
    property OnClick;
  end;

  TRhemStatusStyle = (ssDot, ssPill);

  TRhemStatusIndicator = class(TGraphicControl)
  private
    FTone: TRhemTone;
    FStyle: TRhemStatusStyle;
    procedure SetTone(const Value: TRhemTone);
    procedure SetStyle(const Value: TRhemStatusStyle);
    procedure CMStyleChanged(var Message: TMessage); message CM_STYLECHANGED;
    procedure CMTextChanged(var Message: TMessage); message CM_TEXTCHANGED;
  protected
    procedure Paint; override;
    function CanAutoSize(var NewWidth, NewHeight: Integer): Boolean; override;
  public
    constructor Create(AOwner: TComponent); override;
    // Desenha um indicador em qualquer canvas (usado também pelo TRhemDataGrid).
    class procedure DrawIndicator(const ACanvas: TCanvas; const ARect: TRect; const AText: string;
      const ATone: TRhemTone; const AStyle: TRhemStatusStyle; const APPI: Integer); static;
    class function MeasureWidth(const ACanvas: TCanvas; const AText: string; const AStyle: TRhemStatusStyle;
      const APPI: Integer): Integer; static;
  published
    property Tone: TRhemTone read FTone write SetTone default rtNeutral;
    property Style: TRhemStatusStyle read FStyle write SetStyle default ssPill;
    property Align;
    property AlignWithMargins;
    property Anchors;
    property AutoSize default True;
    property Caption;
    property Hint;
    property Margins;
    property ParentShowHint;
    property ShowHint;
    property Visible;
  end;

  TRhemTabStyle = (tsUnderline, tsSegmented);

  TRhemTabBar = class(TRhemCustomControl)
  private
    FTabs, FIcons: TStrings;
    FTabIndex: Integer;
    FHoverIndex: Integer;
    FStyle: TRhemTabStyle;
    FCardPanel: TCardPanel;
    FOnChange: TNotifyEvent;
    procedure SetTabs(const Value: TStrings);
    procedure SetIcons(const Value: TStrings);
    procedure SetTabIndex(const Value: Integer);
    procedure SetStyle(const Value: TRhemTabStyle);
    procedure SetCardPanel(const Value: TCardPanel);
    procedure TabsChanged(Sender: TObject);
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
    procedure CMRhemSelectTab(var Message: TMessage); message CM_RHEMSELECTTAB;
    procedure WMSetFocus(var Message: TWMSetFocus); message WM_SETFOCUS;
    procedure WMKillFocus(var Message: TWMKillFocus); message WM_KILLFOCUS;
    function TabCaption(const AIndex: Integer): string;
    function TabRects: TArray<TRect>;
    procedure SyncCardPanel;
  protected
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    procedure Loaded; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    function TabCount: Integer;
  published
    // Legendas das abas. Vazio + CardPanel = usa o Caption de cada TCard.
    property Tabs: TStrings read FTabs write SetTabs;
    // Nome do ícone de cada aba (mesma ordem), opcional.
    property TabIcons: TStrings read FIcons write SetIcons;
    property TabIndex: Integer read FTabIndex write SetTabIndex default 0;
    property Style: TRhemTabStyle read FStyle write SetStyle default tsUnderline;
    property CardPanel: TCardPanel read FCardPanel write SetCardPanel;
    property Align;
    property AlignWithMargins;
    property Anchors;
    property Enabled;
    property Hint;
    property Margins;
    property ShowHint;
    property TabOrder;
    property TabStop default True;
    property Visible;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  end;

  TRhemSearchBox = class(TRhemCustomControl)
  private
    FEdit: TEdit;
    FTimer: TTimer;
    FDelay: Integer;
    FFocused, FHoverClear: Boolean;
    FOnSearch: TNotifyEvent;
    function GetText: string;
    procedure SetText(const Value: string);
    function GetTextHint: string;
    procedure SetTextHint(const Value: string);
    procedure EditChange(Sender: TObject);
    procedure EditEnter(Sender: TObject);
    procedure EditExit(Sender: TObject);
    procedure EditKeyPress(Sender: TObject; var Key: Char);
    procedure TimerFire(Sender: TObject);
    function ClearRect: TRect;
    procedure LayoutEdit;
  protected
    procedure Paint; override;
    procedure Resize; override;
    procedure StyleChanged; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure ChangeScale(M, D: Integer; isDpiChange: Boolean); override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure Clear;
    procedure SetFocus; override;
    property Edit: TEdit read FEdit;
  published
    property Text: string read GetText write SetText;
    property TextHint: string read GetTextHint write SetTextHint;
    // Atraso (ms) entre a digitação e OnSearch; Enter pesquisa imediatamente.
    property SearchDelay: Integer read FDelay write FDelay default 350;
    property Align;
    property AlignWithMargins;
    property Anchors;
    property Constraints;
    property Enabled;
    property Hint;
    property Margins;
    property ShowHint;
    property TabOrder;
    property Visible;
    property OnSearch: TNotifyEvent read FOnSearch write FOnSearch;
  end;

  TRhemPagination = class(TRhemCustomControl)
  private
    FTotal: Int64;
    FPageIndex, FPageSize, FSelected: Integer;
    FHover: Integer;
    FMenu: TPopupMenu;
    FOnChange: TNotifyEvent;
    procedure SetTotal(const Value: Int64);
    procedure SetPageIndex(const Value: Integer);
    procedure SetPageSize(const Value: Integer);
    procedure SetSelected(const Value: Integer);
    procedure MenuClick(Sender: TObject);
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
    procedure Layout(out ACount, APageSize, ARange, APrev, ANext: TRect);
  protected
    procedure Paint; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
  public
    constructor Create(AOwner: TComponent); override;
    function PageCount: Integer;
    procedure Update(const ATotal: Int64; const APageIndex: Integer); reintroduce;
  published
    property TotalCount: Int64 read FTotal write SetTotal default 0;
    property PageIndex: Integer read FPageIndex write SetPageIndex default 0;
    property PageSize: Integer read FPageSize write SetPageSize default 25;
    property SelectedCount: Integer read FSelected write SetSelected default 0;
    property Align;
    property AlignWithMargins;
    property Anchors;
    property Enabled;
    property Margins;
    property Visible;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  end;

  TRhemFormField = class(TRhemCustomControl)
  private
    FRequired: Boolean;
    FDescription, FErrorText: string;
    FBoxHeight: Integer;
    FFocused: Boolean;
    FUpdatingChild: Boolean;
    procedure SetRequired(const Value: Boolean);
    procedure SetDescription(const Value: string);
    procedure SetErrorText(const Value: string);
    procedure SetBoxHeight(const Value: Integer);
    procedure CMFocusChanged(var Message: TCMFocusChanged); message CM_FOCUSCHANGED;
    procedure CMRhemSurface(var Message: TMessage); message CM_RHEMSURFACE;
    function Editor: TControl;
    function Boxed: Boolean;
    function CaptionHeight: Integer;
    function FooterHeight: Integer;
    function BoxRect: TRect;
    procedure PrepareEditor;
  protected
    procedure Paint; override;
    procedure AlignControls(AControl: TControl; var Rect: TRect); override;
    function CanAutoSize(var NewWidth, NewHeight: Integer): Boolean; override;
    procedure StyleChanged; override;
    procedure Loaded; override;
    procedure CMControlChange(var Message: TCMControlChange); message CM_CONTROLCHANGE;
  public
    constructor Create(AOwner: TComponent); override;
  published
    property Caption;
    property Required: Boolean read FRequired write SetRequired default False;
    property Description: string read FDescription write SetDescription;
    // Mensagem de validação (vermelha) exibida abaixo do campo; vazio = sem erro.
    property ErrorText: string read FErrorText write SetErrorText;
    // Altura lógica da caixa do editor (36 = campo de uma linha).
    property BoxHeight: Integer read FBoxHeight write SetBoxHeight default 36;
    property Align;
    property AlignWithMargins;
    property Anchors;
    property AutoSize default True;
    property Constraints;
    property Enabled;
    property Hint;
    property Margins;
    property ShowHint;
    property TabOrder;
    property Visible;
  end;

implementation

uses
  System.Math, System.UITypes, Vcl.Themes, Vcl.ComCtrls;

{ TRhemCustomControl }

constructor TRhemCustomControl.Create(AOwner: TComponent);
begin
  inherited;
  ControlStyle := ControlStyle + [csOpaque] - [csParentBackground];
  DoubleBuffered := True;
  ParentFont := False;
  ParentColor := False;
  StyleElements := [];
  Font.Name := TRhemMetrics.FontName;
  Font.Size := TRhemMetrics.FontSize;
end;

procedure TRhemCustomControl.CreateParams(var Params: TCreateParams);
begin
  inherited;
  // Controles filhos internos (por exemplo o TEdit da pesquisa) não podem ser cobertos pela pintura.
  Params.Style := Params.Style or WS_CLIPCHILDREN;
end;

function TRhemCustomControl.Tokens: TRhemTokens;
begin
  Result := TRhemTheme.Tokens;
end;

function TRhemCustomControl.S(const AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, CurrentPPI, 96);
end;

function TRhemCustomControl.ShowFocusCue: Boolean;
begin
  Result := Focused and HandleAllocated and ((SendMessage(Handle, WM_QUERYUISTATE, 0, 0) and UISF_HIDEFOCUS) = 0);
end;

procedure TRhemCustomControl.SetFont(const ASizePt: Integer; const AColor: TColor; const AStyle: TFontStyles);
begin
  TRhemTheme.ApplyFont(Canvas.Font, Self, ASizePt, AColor, AStyle);
end;

procedure TRhemCustomControl.StyleChanged;
begin
  Invalidate;
end;

procedure TRhemCustomControl.CMStyleChanged(var Message: TMessage);
begin
  inherited;
  TRhemTheme.Invalidate;
  StyleChanged;
end;

procedure TRhemCustomControl.CMEnabledChanged(var Message: TMessage);
begin
  inherited;
  Invalidate;
end;

procedure TRhemCustomControl.CMTextChanged(var Message: TMessage);
begin
  inherited;
  if AutoSize then AdjustSize;
  Invalidate;
end;

procedure TRhemCustomControl.WMEraseBkgnd(var Message: TWmEraseBkgnd);
begin
  // Toda a área é pintada em Paint (evita cintilação).
  Message.Result := 1;
end;

{ TRhemCard }

constructor TRhemCard.Create(AOwner: TComponent);
begin
  inherited;
  ControlStyle := ControlStyle + [csAcceptsControls, csCaptureMouse];
  Width := 320; Height := 200;
  Padding.SetBounds(16, 16, 16, 16);
end;

function TRhemCard.SurfaceColor: TColor;
begin
  case FVariant of
    cvPage: Result := Tokens.Background;
    cvTransparent: Result := RhemParentSurface(Self);
    cvElevated: Result := Tokens.SurfaceElevated;
    cvSubtle: Result := Tokens.SurfaceElevated;
  else Result := Tokens.Surface;
  end;
end;

procedure TRhemCard.CMRhemSurface(var Message: TMessage);
begin
  Message.Result := LRESULT(ColorToRGB(SurfaceColor)) + 1;
end;

function TRhemCard.HeaderHeight: Integer;
begin
  Result := 0;
  if FTitleInline then Exit;
  case FTitleStyle of
    tsPage: if FTitle <> '' then Inc(Result, S(34));
    tsMetric: Exit; // indicador não tem filhos
  else
    if FTitle <> '' then Inc(Result, S(26));
  end;
  if FDescription <> '' then Inc(Result, S(22));
  if Result > 0 then Inc(Result, S(8));
end;

// Linha de indicadores: afastamento do que está acima (abas, cabeçalho).
function TRhemCard.MetricsInset: Integer;
var
  I: Integer;
begin
  for I := 0 to ControlCount - 1 do
    if (Controls[I] is TRhemCard) and (TRhemCard(Controls[I]).TitleStyle = tsMetric) then
      Exit(Max(0, S(16) - Padding.Top));
  Result := 0;
end;

// Faixa inferior reservada para a sombra dos cartões com superfície.
function TRhemCard.ShadowSize: Integer;
begin
  if (FVariant in [cvCard, cvElevated]) or (FTitleStyle = tsMetric) then
    Result := S(4)
  else
    Result := 0;
end;

// Cor pela posição do indicador na linha: não depende de propriedade no .dfm.
function TRhemCard.MetricColor: TColor;
var
  I, Index: Integer;
  T: TRhemTokens;
begin
  Index := 0;
  if Parent <> nil then
    for I := 0 to Parent.ControlCount - 1 do
      if (Parent.Controls[I] <> Self) and (Parent.Controls[I] is TRhemCard) and
        (TRhemCard(Parent.Controls[I]).TitleStyle = tsMetric) and (Parent.Controls[I].Left < Left) then
        Inc(Index);
  T := Tokens;
  case Index mod 4 of
    0: Result := T.Accent;
    1: Result := T.Info;
    2: Result := T.Success;
  else
    Result := T.Warning;
  end;
end;

// O aviso de saída também chega quando o mouse passa para um filho: vale a posição do cursor.
procedure TRhemCard.UpdateHover;
var
  Value: Boolean;
begin
  if (ShadowSize = 0) or not HandleAllocated then
    Exit;
  Value := Enabled and PtInRect(ClientRect, ScreenToClient(Mouse.CursorPos));
  if Value = FHover then
    Exit;
  FHover := Value;
  Invalidate;
end;

procedure TRhemCard.CMMouseEnter(var Message: TMessage);
begin
  inherited;
  UpdateHover;
end;

procedure TRhemCard.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  UpdateHover;
end;

function TRhemCard.IsLayoutOnly: Boolean;
var
  I: Integer;
  C: TControl;
begin
  Result := FTitleStyle <> tsMetric;
  if not Result then
    Exit;
  for I := 0 to ControlCount - 1 do
  begin
    C := Controls[I];
    if C.Align = alNone then
      Exit(False);
    if C is TRhemCard then
    begin
      // Indicadores (tsMetric) não têm filhos: altura fixa do layout.
      if (TRhemCard(C).TitleStyle <> tsMetric) and not TRhemCard(C).IsLayoutOnly then
        Exit(False);
    end
    else if not ((C is TRhemButton) or (C is TRhemFormField) or (C is TRhemSearchBox) or
      (C is TCustomLabel) or (C is TCustomCheckBox) or (C is TRadioButton) or (C is TCustomEdit) or
      (C is TCustomComboBox)) then
      Exit(False);
  end;
end;

procedure TRhemCard.Loaded;
begin
  inherited;
  if not AutoSize and (Align in [alTop, alBottom]) and
    ((ControlCount > 0) or (FTitle <> '') or (FDescription <> '')) and IsLayoutOnly then
    AutoSize := True;
end;

function TRhemCard.CanAutoSize(var NewWidth, NewHeight: Integer): Boolean;
var
  I, Stack, Side, H, Text: Integer;
  C: TControl;
begin
  Result := True;
  NewWidth := Width;
  Stack := 0;
  Side := 0;
  for I := 0 to ControlCount - 1 do
  begin
    C := Controls[I];
    if not C.Visible and not (csDesigning in ComponentState) then
      Continue;
    if C is TRhemButton then
      H := TRhemButton(C).NaturalHeight
    else
      H := C.Height;
    if C.AlignWithMargins then
      Inc(H, C.Margins.Top + C.Margins.Bottom);
    if C.Align in [alTop, alBottom] then
      Inc(Stack, H)
    else if H > Side then
      Side := H;
  end;
  NewHeight := Padding.Top + MetricsInset + HeaderHeight + Stack + Side + Padding.Bottom + ShadowSize;
  // Título ao lado dos filhos: a altura também precisa caber o título e a descrição.
  if FTitleInline and ((FTitle <> '') or (FDescription <> '')) then
  begin
    if FTitleStyle = tsPage then Text := S(34) else Text := S(26);
    if FDescription <> '' then Inc(Text, S(22));
    if Padding.Top + Text + Padding.Bottom > NewHeight then
      NewHeight := Padding.Top + Text + Padding.Bottom;
  end;
end;

procedure TRhemCard.AdjustClientRect(var Rect: TRect);
begin
  inherited;
  Inc(Rect.Top, MetricsInset + HeaderHeight);
  Dec(Rect.Bottom, ShadowSize);
end;

procedure TRhemCard.SetTitleStyle(const Value: TRhemTitleStyle);
begin
  if FTitleStyle = Value then Exit;
  FTitleStyle := Value; Realign; Invalidate;
end;

procedure TRhemCard.SetTitleInline(const Value: Boolean);
begin
  if FTitleInline = Value then Exit;
  FTitleInline := Value; Realign; Invalidate;
end;

// Superfície com sombra e borda; no hover a borda ganha a cor de destaque.
procedure TRhemCard.PaintSurface;
var
  T: TRhemTokens;
  R: TRect;
  Back, Fill, Border, Tone: TColor;
  Shadow, Radius: Integer;
  Width_: Single;
begin
  T := Tokens;
  Back := RhemParentSurface(Self);
  Canvas.Brush.Color := Back;
  Canvas.FillRect(ClientRect);
  Radius := S(TRhemMetrics.RadiusLarge);
  Shadow := ShadowSize;
  R := ClientRect;
  Dec(R.Bottom, Shadow);
  if FHover then
    RhemFillRoundRect(Canvas, Rect(R.Left + S(2), R.Top + Shadow, R.Right - S(2), R.Bottom + Shadow), Radius,
      RhemBlend(Back, clBlack, 0.22), clNone)
  else
    RhemFillRoundRect(Canvas, Rect(R.Left + S(3), R.Top + Shadow, R.Right - S(3), R.Bottom + Shadow - S(1)), Radius,
      RhemBlend(Back, clBlack, 0.14), clNone);
  Fill := SurfaceColor;
  Border := T.BorderStrong;
  Width_ := 1;
  if FTitleStyle = tsMetric then
  begin
    Tone := MetricColor;
    Fill := RhemBlend(Fill, Tone, 0.08);
    Border := RhemBlend(T.BorderStrong, Tone, 0.45);
    if FHover then
      Fill := RhemBlend(SurfaceColor, Tone, 0.16);
  end
  else
    Tone := T.Accent;
  if FHover then
  begin
    Border := Tone;
    Width_ := 1.6;
  end;
  RhemFillRoundRect(Canvas, R, Radius, Fill, Border, Width_);
end;

// Indicador: faixa na cor, ícone à esquerda, valor grande e legenda empilhados à direita.
procedure TRhemCard.PaintMetric;
var
  T: TRhemTokens;
  Tone: TColor;
  X, Y, Right: Integer;
  Icon: TRect;
begin
  T := Tokens;
  Tone := MetricColor;
  Y := (Height - ShadowSize) div 2;
  RhemFillRoundRect(Canvas, Rect(S(1), Y - S(22), S(5), Y + S(22)), S(2), Tone, clNone);
  X := Max(Padding.Left, S(20));
  Right := Width - Max(Padding.Right, S(16));
  if FTitleIcon <> '' then
  begin
    Icon := Rect(X, Y - S(20), X + S(40), Y + S(20));
    RhemFillRoundRect(Canvas, Icon, S(10), RhemBlend(SurfaceColor, Tone, 0.24), clNone);
    TRhemIcons.Draw(Canvas, FTitleIcon, Icon, S(20), Tone);
    Inc(X, S(54));
  end;
  SetFont(17, T.Text, [fsBold]);
  RhemDrawText(Canvas, FTitle, Rect(X, Y - S(27), Right, Y + S(3)));
  SetFont(TRhemMetrics.FontSize, T.TextMuted);
  RhemDrawText(Canvas, FDescription, Rect(X, Y + S(1), Right, Y + S(23)));
end;

procedure TRhemCard.Paint;
var T: TRhemTokens; R, TextR: TRect; X: Integer;
begin
  T := Tokens;
  R := ClientRect;
  if FTitleStyle = tsMetric then
  begin
    PaintSurface;
    PaintMetric;
    Exit;
  end;
  case FVariant of
    cvPage:
      begin
        Canvas.Brush.Color := T.Background;
        Canvas.FillRect(R);
      end;
    cvTransparent:
      begin
        Canvas.Brush.Color := RhemParentSurface(Self);
        Canvas.FillRect(R);
      end;
    cvSubtle:
      begin
        Canvas.Brush.Color := RhemParentSurface(Self);
        Canvas.FillRect(R);
        RhemFillRoundRect(Canvas, R, S(TRhemMetrics.Radius), T.SurfaceElevated, clNone);
      end;
  else
    PaintSurface;
  end;
  if (FTitle = '') and (FDescription = '') then Exit;
  X := Padding.Left;
  // Texto nunca encosta na borda de um cartão com superfície.
  if FVariant in [cvCard, cvElevated, cvSubtle] then
    X := Max(X, S(16));
  if FTitleStyle = tsPage then TextR := Rect(X, Padding.Top, Width - Padding.Right, Padding.Top + S(34))
  else TextR := Rect(X, Padding.Top, Width - Padding.Right, Padding.Top + S(26));
  if FTitleInline then
    TextR.Right := Width - Padding.Right; // filhos alinhados à direita desenham por cima, se houver
  if FTitle <> '' then
  begin
    if FTitleIcon <> '' then
    begin
      TRhemIcons.Draw(Canvas, FTitleIcon, Rect(X, TextR.Top, X + S(22), TextR.Bottom), S(TRhemMetrics.IconSize), T.Accent);
      Inc(TextR.Left, S(28));
    end;
    if FTitleStyle = tsPage then SetFont(TRhemMetrics.FontSizePage, T.Text, [fsBold])
    else SetFont(TRhemMetrics.FontSizeTitle, T.Text, [fsBold]);
    RhemDrawText(Canvas, FTitle, TextR);
    TextR := Rect(X, TextR.Bottom, Width - Padding.Right, TextR.Bottom + S(22));
  end;
  if FDescription <> '' then
  begin
    SetFont(TRhemMetrics.FontSize, T.TextMuted);
    RhemDrawText(Canvas, FDescription, TextR);
  end;
end;

procedure TRhemCard.SetDescription(const Value: string);
begin
  if FDescription = Value then Exit;
  FDescription := Value; Realign; Invalidate;
end;

procedure TRhemCard.SetTitle(const Value: string);
begin
  if FTitle = Value then Exit;
  FTitle := Value; Realign; Invalidate;
end;

procedure TRhemCard.SetTitleIcon(const Value: string);
begin
  FTitleIcon := Value; Invalidate;
end;

procedure TRhemCard.SetVariant(const Value: TRhemCardVariant);
var I: Integer;
begin
  if FVariant = Value then Exit;
  FVariant := Value;
  Invalidate;
  for I := 0 to ControlCount - 1 do Controls[I].Invalidate;
end;

{ TRhemButton }

constructor TRhemButton.Create(AOwner: TComponent);
begin
  inherited;
  ControlStyle := ControlStyle + [csCaptureMouse, csClickEvents, csSetCaption] - [csDoubleClicks];
  TabStop := True;
  Width := 112; Height := TRhemMetrics.ControlHeight;
  Cursor := crHandPoint;
  FStatusColor := clNone;
end;

procedure TRhemButton.Colors(out AFill, ABorder, AText: TColor);
var T: TRhemTokens; Base: TColor;
begin
  T := Tokens;
  case FKind of
    bkPrimary:
      begin
        AFill := T.Accent; ABorder := clNone; AText := T.AccentText;
        if FPressed then AFill := T.AccentPressed else if FHover then AFill := T.AccentHover;
      end;
    bkDanger:
      begin
        AFill := T.Danger; ABorder := clNone; AText := RhemContrastText(T.Danger);
        if FPressed then AFill := RhemBlend(T.Danger, T.Text, 0.2)
        else if FHover then AFill := RhemBlend(T.Danger, T.Text, 0.1);
      end;
    bkGhost, bkDangerGhost:
      begin
        Base := RhemParentSurface(Self);
        AFill := Base; ABorder := clNone;
        if FKind = bkGhost then AText := T.Text else AText := T.Danger;
        if FPressed then AFill := T.SurfacePressed else if FHover then AFill := T.SurfaceHover;
      end;
  else
    AFill := T.Surface; ABorder := T.Border; AText := T.Text;
    if FPressed then AFill := T.SurfacePressed else if FHover then AFill := T.SurfaceHover;
  end;
  if not Enabled then
  begin
    Base := RhemParentSurface(Self);
    if AFill <> clNone then AFill := RhemBlend(AFill, Base, 0.45);
    AText := RhemBlend(AText, AFill, 0.5);
    if ABorder <> clNone then ABorder := RhemBlend(ABorder, Base, 0.4);
  end;
end;

procedure TRhemButton.Paint;
var Fill, Border, TextColor: TColor; R, IconR, TextR: TRect; IconPx, Gap, TextW, ContentW, X: Integer;
  ShowText: Boolean;
begin
  R := ClientRect;
  Canvas.Brush.Color := RhemParentSurface(Self);
  Canvas.FillRect(R);
  Colors(Fill, Border, TextColor);
  RhemFillRoundRect(Canvas, R, S(TRhemMetrics.Radius), Fill, Border);
  if FStatusColor <> clNone then
  begin
    // Borda da situação mais uma faixa à esquerda, na cor fixa (fora do tema).
    RhemFillRoundRect(Canvas, Rect(R.Left + 1, R.Top + 1, R.Right - 1, R.Bottom - 1), S(TRhemMetrics.Radius),
      clNone, FStatusColor, 2 * CurrentPPI / 96);
    RhemFillRoundRect(Canvas, Rect(R.Left + 1, R.Top + S(6), R.Left + S(5), R.Bottom - S(6)), S(2),
      FStatusColor, clNone);
  end;
  if ShowFocusCue and TabStop then
    RhemFillRoundRect(Canvas, Rect(R.Left + 1, R.Top + 1, R.Right - 1, R.Bottom - 1), S(TRhemMetrics.Radius),
      clNone, Tokens.FocusRing, 2 * CurrentPPI / 96);
  if FSize = bsSmall then IconPx := S(TRhemMetrics.IconSizeSmall) else IconPx := S(TRhemMetrics.IconSize);
  Gap := S(8);
  ShowText := not FIconOnly and (Caption <> '');
  SetFont(TRhemMetrics.FontSize, TextColor, [fsBold]);
  TextW := 0;
  if ShowText then TextW := Canvas.TextWidth(Caption);
  ContentW := TextW;
  if FIconName <> '' then
  begin
    Inc(ContentW, IconPx);
    if ShowText then Inc(ContentW, Gap);
  end;
  X := R.Left + Max(S(10), (R.Width - ContentW) div 2);
  if FIconName <> '' then
  begin
    IconR := Rect(X, R.Top, X + IconPx, R.Bottom);
    TRhemIcons.Draw(Canvas, FIconName, IconR, IconPx, TextColor);
    X := IconR.Right + Gap;
  end;
  if ShowText then
  begin
    TextR := Rect(X, R.Top, R.Right - S(10), R.Bottom);
    RhemDrawText(Canvas, Caption, TextR);
  end;
end;

function TRhemButton.CanAutoSize(var NewWidth, NewHeight: Integer): Boolean;
var W: Integer;
begin
  Result := True;
  SetFont(TRhemMetrics.FontSize, clBlack, [fsBold]);
  if FSize = bsSmall then NewHeight := S(TRhemMetrics.ControlHeightSmall) else NewHeight := S(TRhemMetrics.ControlHeight);
  if FIconOnly or (Caption = '') then
  begin
    NewWidth := NewHeight;
    Exit;
  end;
  W := S(16) * 2 + Canvas.TextWidth(Caption);
  if FIconName <> '' then Inc(W, S(TRhemMetrics.IconSize) + S(8));
  NewWidth := W;
end;

function TRhemButton.NaturalHeight: Integer;
begin
  if FSize = bsSmall then Result := S(TRhemMetrics.ControlHeightSmall) else Result := S(TRhemMetrics.ControlHeight);
end;

procedure TRhemButton.SetBounds(ALeft, ATop, AWidth, AHeight: Integer);
begin
  if not (csLoading in ComponentState) then
    AHeight := NaturalHeight;
  inherited SetBounds(ALeft, ATop, AWidth, AHeight);
end;

procedure TRhemButton.Click;
var Form: TCustomForm;
begin
  if FModalResult <> mrNone then
  begin
    Form := GetParentForm(Self);
    if Form <> nil then Form.ModalResult := FModalResult;
  end;
  inherited;
end;

procedure TRhemButton.BMClick(var Message: TMessage);
begin
  // Mesmo contrato do botão nativo (acessibilidade e automação de testes).
  if Enabled then Click;
  Message.Result := 0;
end;

procedure TRhemButton.CMDialogChar(var Message: TCMDialogChar);
begin
  if IsAccel(Message.CharCode, Caption) and CanFocus then
  begin
    Click;
    Message.Result := 1;
  end
  else inherited;
end;

procedure TRhemButton.CMMouseEnter(var Message: TMessage);
begin
  inherited;
  FHover := True; Invalidate;
end;

procedure TRhemButton.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  FHover := False; FPressed := False; Invalidate;
end;

procedure TRhemButton.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited;
  if (Key = VK_SPACE) or (Key = VK_RETURN) then
  begin
    Key := 0;
    Click;
  end;
end;

procedure TRhemButton.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  if (Button = mbLeft) and Enabled then
  begin
    FPressed := True;
    if TabStop and CanFocus then SetFocus;
    Invalidate;
  end;
  inherited;
end;

procedure TRhemButton.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  FPressed := False;
  Invalidate;
  inherited; // csClickEvents: o VCL chama Click quando o botão é solto sobre o controle
end;

procedure TRhemButton.SetIconName(const Value: string);
begin
  if FIconName = Value then Exit;
  FIconName := Value;
  if AutoSize then AdjustSize;
  Invalidate;
end;

procedure TRhemButton.SetIconOnly(const Value: Boolean);
begin
  if FIconOnly = Value then Exit;
  FIconOnly := Value;
  if Value then ShowHint := True;
  if AutoSize then AdjustSize;
  Invalidate;
end;

procedure TRhemButton.SetStatusColor(const Value: TColor);
begin
  if FStatusColor = Value then Exit;
  FStatusColor := Value;
  Invalidate;
end;

procedure TRhemButton.SetKind(const Value: TRhemButtonKind);
begin
  FKind := Value; Invalidate;
end;

procedure TRhemButton.SetSize(const Value: TRhemButtonSize);
begin
  FSize := Value;
  if AutoSize then AdjustSize;
  Invalidate;
end;

procedure TRhemButton.WMKillFocus(var Message: TWMKillFocus);
begin
  inherited; Invalidate;
end;

procedure TRhemButton.WMSetFocus(var Message: TWMSetFocus);
begin
  inherited; Invalidate;
end;

{ TRhemStatusIndicator }

constructor TRhemStatusIndicator.Create(AOwner: TComponent);
begin
  inherited;
  FStyle := ssPill;
  Width := 80; Height := 24;
  AutoSize := True;
end;

class function TRhemStatusIndicator.MeasureWidth(const ACanvas: TCanvas; const AText: string;
  const AStyle: TRhemStatusStyle; const APPI: Integer): Integer;
begin
  TRhemTheme.ApplyFont(ACanvas.Font, nil, TRhemMetrics.FontSizeSmall, clBlack, [fsBold]);
  ACanvas.Font.Height := -MulDiv(TRhemMetrics.FontSizeSmall, APPI, 72);
  Result := ACanvas.TextWidth(AText) + MulDiv(8 + 6, APPI, 96);
  if AStyle = ssPill then Inc(Result, MulDiv(20, APPI, 96));
end;

class procedure TRhemStatusIndicator.DrawIndicator(const ACanvas: TCanvas; const ARect: TRect;
  const AText: string; const ATone: TRhemTone; const AStyle: TRhemStatusStyle; const APPI: Integer);
var T: TRhemTokens; W, H, X: Integer; R: TRect; Color: TColor;
begin
  T := TRhemTheme.Tokens;
  Color := T.ToneColor(ATone);
  W := MeasureWidth(ACanvas, AText, AStyle, APPI);
  ACanvas.Font.Color := Color;
  H := MulDiv(24, APPI, 96);
  R := Rect(ARect.Left, ARect.Top + (ARect.Height - H) div 2, ARect.Left + Min(W, ARect.Width), 0);
  R.Bottom := R.Top + H;
  X := R.Left;
  if AStyle = ssPill then
  begin
    RhemFillRoundRect(ACanvas, R, H div 2, T.ToneSoft(ATone), clNone);
    Inc(X, MulDiv(10, APPI, 96));
  end;
  RhemFillCircle(ACanvas, Point(X + MulDiv(3, APPI, 96), R.Top + H div 2), 3 * APPI / 96, Color);
  RhemDrawText(ACanvas, AText, Rect(X + MulDiv(12, APPI, 96), R.Top, R.Right, R.Bottom));
end;

procedure TRhemStatusIndicator.Paint;
begin
  TRhemStatusIndicator.DrawIndicator(Canvas, ClientRect, Caption, FTone, FStyle, CurrentPPI);
end;

function TRhemStatusIndicator.CanAutoSize(var NewWidth, NewHeight: Integer): Boolean;
begin
  Result := True;
  if Parent = nil then Exit;
  NewWidth := MeasureWidth(Canvas, Caption, FStyle, CurrentPPI);
  NewHeight := MulDiv(24, CurrentPPI, 96);
end;

procedure TRhemStatusIndicator.CMStyleChanged(var Message: TMessage);
begin
  inherited; Invalidate;
end;

procedure TRhemStatusIndicator.CMTextChanged(var Message: TMessage);
begin
  inherited; AdjustSize; Invalidate;
end;

procedure TRhemStatusIndicator.SetStyle(const Value: TRhemStatusStyle);
begin
  FStyle := Value; AdjustSize; Invalidate;
end;

procedure TRhemStatusIndicator.SetTone(const Value: TRhemTone);
begin
  FTone := Value; Invalidate;
end;

{ TRhemTabBar }

constructor TRhemTabBar.Create(AOwner: TComponent);
begin
  inherited;
  FTabs := TStringList.Create;
  TStringList(FTabs).OnChange := TabsChanged;
  FIcons := TStringList.Create;
  TStringList(FIcons).OnChange := TabsChanged;
  FHoverIndex := -1;
  TabStop := True;
  Width := 400; Height := 44;
end;

destructor TRhemTabBar.Destroy;
begin
  FTabs.Free;
  FIcons.Free;
  inherited;
end;

function TRhemTabBar.TabCount: Integer;
begin
  if FTabs.Count > 0 then Result := FTabs.Count
  else if FCardPanel <> nil then Result := FCardPanel.CardCount
  else Result := 0;
end;

function TRhemTabBar.TabCaption(const AIndex: Integer): string;
begin
  if FTabs.Count > 0 then Result := FTabs[AIndex]
  else Result := FCardPanel.Cards[AIndex].Caption;
end;

function TRhemTabBar.TabRects: TArray<TRect>;
var I, X, W, Pad: Integer;
begin
  SetLength(Result, TabCount);
  SetFont(TRhemMetrics.FontSize, clBlack, [fsBold]);
  Pad := S(14);
  if FStyle = tsSegmented then X := S(4) else X := 0;
  for I := 0 to High(Result) do
  begin
    W := Canvas.TextWidth(TabCaption(I)) + Pad * 2;
    if (I < FIcons.Count) and (FIcons[I] <> '') then Inc(W, S(TRhemMetrics.IconSizeSmall) + S(8));
    if FStyle = tsSegmented then Result[I] := Rect(X, S(4), X + W, Height - S(4))
    else Result[I] := Rect(X, 0, X + W, Height);
    Inc(X, W);
    if FStyle = tsUnderline then Inc(X, S(4));
  end;
end;

procedure TRhemTabBar.Paint;
var T: TRhemTokens; Rects: TArray<TRect>; I, X: Integer; R: TRect; Color, Back: TColor; Active: Boolean;
begin
  T := Tokens;
  Back := RhemParentSurface(Self);
  Canvas.Brush.Color := Back;
  Canvas.FillRect(ClientRect);
  Rects := TabRects;
  if FStyle = tsSegmented then
  begin
    R := ClientRect;
    if Length(Rects) > 0 then R.Right := Min(R.Right, Rects[High(Rects)].Right + S(4));
    RhemFillRoundRect(Canvas, R, S(TRhemMetrics.Radius), T.SurfaceElevated, T.Border);
  end
  else
    RhemLine(Canvas, 0, Height - 1, Width, Height - 1, T.Divider);
  for I := 0 to High(Rects) do
  begin
    Active := I = FTabIndex;
    R := Rects[I];
    if Active then Color := T.Text else if I = FHoverIndex then Color := T.Text else Color := T.TextMuted;
    if not Enabled then Color := T.TextDisabled;
    if FStyle = tsSegmented then
    begin
      if Active then
        RhemFillRoundRect(Canvas, R, S(TRhemMetrics.Radius - 2), T.Surface, T.Border)
      else if I = FHoverIndex then
        RhemFillRoundRect(Canvas, R, S(TRhemMetrics.Radius - 2), T.SurfaceHover, clNone);
    end
    else if Active then
    begin
      Canvas.Brush.Color := T.Accent;
      Canvas.FillRect(Rect(R.Left + S(6), Height - S(3), R.Right - S(6), Height));
      Color := T.Accent;
    end;
    X := R.Left + S(14);
    if (I < FIcons.Count) and (FIcons[I] <> '') then
    begin
      TRhemIcons.Draw(Canvas, FIcons[I], Rect(X, R.Top, X + S(TRhemMetrics.IconSizeSmall), R.Bottom),
        S(TRhemMetrics.IconSizeSmall), Color);
      Inc(X, S(TRhemMetrics.IconSizeSmall) + S(8));
    end;
    SetFont(TRhemMetrics.FontSize, Color, [fsBold]);
    RhemDrawText(Canvas, TabCaption(I), Rect(X, R.Top, R.Right, R.Bottom));
    if Active and ShowFocusCue then
      RhemFillRoundRect(Canvas, Rect(R.Left + 1, R.Top + 1, R.Right - 1, R.Bottom - S(4)), S(6), clNone, T.FocusRing, 1);
  end;
end;

procedure TRhemTabBar.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var Rects: TArray<TRect>; I: Integer;
begin
  inherited;
  if Button <> mbLeft then Exit;
  if TabStop and CanFocus then SetFocus;
  Rects := TabRects;
  for I := 0 to High(Rects) do
    if Rects[I].Contains(Point(X, Y)) then
    begin
      TabIndex := I;
      Exit;
    end;
end;

procedure TRhemTabBar.MouseMove(Shift: TShiftState; X, Y: Integer);
var Rects: TArray<TRect>; I, Hover: Integer;
begin
  inherited;
  Hover := -1;
  Rects := TabRects;
  for I := 0 to High(Rects) do
    if Rects[I].Contains(Point(X, Y)) then Hover := I;
  if Hover <> FHoverIndex then
  begin
    FHoverIndex := Hover;
    if Hover >= 0 then Cursor := crHandPoint else Cursor := crDefault;
    Invalidate;
  end;
end;

procedure TRhemTabBar.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  FHoverIndex := -1; Invalidate;
end;

procedure TRhemTabBar.CMRhemSelectTab(var Message: TMessage);
begin
  TabIndex := Message.WParam;
  Message.Result := 1;
end;

procedure TRhemTabBar.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited;
  case Key of
    VK_LEFT: if FTabIndex > 0 then TabIndex := FTabIndex - 1;
    VK_RIGHT: if FTabIndex < TabCount - 1 then TabIndex := FTabIndex + 1;
  else Exit;
  end;
  Key := 0;
end;

procedure TRhemTabBar.WMSetFocus(var Message: TWMSetFocus);
begin
  inherited; Invalidate;
end;

procedure TRhemTabBar.WMKillFocus(var Message: TWMKillFocus);
begin
  inherited; Invalidate;
end;

procedure TRhemTabBar.Loaded;
begin
  inherited;
  SyncCardPanel;
end;

procedure TRhemTabBar.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if (Operation = opRemove) and (AComponent = FCardPanel) then FCardPanel := nil;
end;

procedure TRhemTabBar.SetCardPanel(const Value: TCardPanel);
begin
  if FCardPanel = Value then Exit;
  if FCardPanel <> nil then FCardPanel.RemoveFreeNotification(Self);
  FCardPanel := Value;
  if FCardPanel <> nil then FCardPanel.FreeNotification(Self);
  SyncCardPanel;
  Invalidate;
end;

procedure TRhemTabBar.SyncCardPanel;
begin
  if (FCardPanel = nil) or (csLoading in ComponentState) then Exit;
  if (FTabIndex >= 0) and (FTabIndex < FCardPanel.CardCount) then
    FCardPanel.ActiveCardIndex := FTabIndex;
end;

procedure TRhemTabBar.SetIcons(const Value: TStrings);
begin
  FIcons.Assign(Value);
end;

procedure TRhemTabBar.SetStyle(const Value: TRhemTabStyle);
begin
  FStyle := Value; Invalidate;
end;

procedure TRhemTabBar.SetTabIndex(const Value: Integer);
begin
  if FTabIndex = Value then Exit;
  FTabIndex := Value;
  Invalidate;
  if csLoading in ComponentState then Exit;
  SyncCardPanel;
  if Assigned(FOnChange) and not (csDesigning in ComponentState) then FOnChange(Self);
end;

procedure TRhemTabBar.SetTabs(const Value: TStrings);
begin
  FTabs.Assign(Value);
end;

procedure TRhemTabBar.TabsChanged(Sender: TObject);
begin
  Invalidate;
end;

{ TRhemSearchBox }

constructor TRhemSearchBox.Create(AOwner: TComponent);
begin
  inherited;
  ControlStyle := ControlStyle - [csAcceptsControls];
  Width := 280; Height := TRhemMetrics.ControlHeight;
  FDelay := 350;
  FEdit := TEdit.Create(Self);
  FEdit.Parent := Self;
  FEdit.BorderStyle := bsNone;
  FEdit.StyleElements := [];
  FEdit.ParentFont := False;
  FEdit.TextHint := 'Pesquisar...';
  FEdit.OnChange := EditChange;
  FEdit.OnEnter := EditEnter;
  FEdit.OnExit := EditExit;
  FEdit.OnKeyPress := EditKeyPress;
  FEdit.TabStop := True;
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.OnTimer := TimerFire;
  StyleChanged;
end;

procedure TRhemSearchBox.StyleChanged;
var T: TRhemTokens;
begin
  T := Tokens;
  FEdit.Color := T.InputBackground;
  TRhemTheme.ApplyFont(FEdit.Font, Self, TRhemMetrics.FontSize, T.Text);
  LayoutEdit;
  Invalidate;
end;

procedure TRhemSearchBox.ChangeScale(M, D: Integer; isDpiChange: Boolean);
begin
  inherited;
  StyleChanged;
end;

procedure TRhemSearchBox.LayoutEdit;
var H, L, R: Integer;
begin
  if FEdit = nil then Exit;
  H := Abs(FEdit.Font.Height) + S(6);
  L := S(12) + S(TRhemMetrics.IconSizeSmall) + S(8);
  R := Width - S(36);
  FEdit.SetBounds(L, (Height - H) div 2, Max(R - L, S(20)), H);
end;

procedure TRhemSearchBox.Resize;
begin
  inherited;
  LayoutEdit;
end;

function TRhemSearchBox.ClearRect: TRect;
begin
  Result := Rect(Width - S(34), 0, Width - S(4), Height);
end;

procedure TRhemSearchBox.Paint;
var T: TRhemTokens; R: TRect; Border: TColor;
begin
  T := Tokens;
  R := ClientRect;
  Canvas.Brush.Color := RhemParentSurface(Self);
  Canvas.FillRect(R);
  if FFocused then Border := T.FocusRing else Border := T.Border;
  RhemFillRoundRect(Canvas, R, S(TRhemMetrics.Radius), T.InputBackground, Border, IfThen(FFocused, 2, 1) * CurrentPPI / 96);
  TRhemIcons.Draw(Canvas, 'search', Rect(S(12), 0, S(12) + S(TRhemMetrics.IconSizeSmall), Height),
    S(TRhemMetrics.IconSizeSmall), T.TextMuted);
  if FEdit.Text <> '' then
  begin
    if FHoverClear then
      RhemFillRoundRect(Canvas, Rect(Width - S(32), (Height - S(24)) div 2, Width - S(8), (Height + S(24)) div 2),
        S(6), T.SurfaceHover, clNone);
    TRhemIcons.Draw(Canvas, 'x', ClearRect, S(14), T.TextMuted);
  end;
end;

procedure TRhemSearchBox.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if (FEdit.Text <> '') and ClearRect.Contains(Point(X, Y)) then
  begin
    Clear;
    if Assigned(FOnSearch) then FOnSearch(Self);
  end;
  if FEdit.CanFocus then FEdit.SetFocus;
end;

procedure TRhemSearchBox.MouseMove(Shift: TShiftState; X, Y: Integer);
var Hover: Boolean;
begin
  inherited;
  Hover := (FEdit.Text <> '') and ClearRect.Contains(Point(X, Y));
  if Hover then Cursor := crHandPoint else Cursor := crIBeam;
  if Hover <> FHoverClear then
  begin
    FHoverClear := Hover; Invalidate;
  end;
end;

procedure TRhemSearchBox.Clear;
begin
  FTimer.Enabled := False;
  FEdit.OnChange := nil;
  try FEdit.Text := ''; finally FEdit.OnChange := EditChange; end;
  Invalidate;
end;

procedure TRhemSearchBox.SetFocus;
begin
  if FEdit.CanFocus then FEdit.SetFocus else inherited;
end;

procedure TRhemSearchBox.EditChange(Sender: TObject);
begin
  Invalidate;
  FTimer.Enabled := False;
  FTimer.Interval := Max(FDelay, 1);
  FTimer.Enabled := not (csDesigning in ComponentState);
end;

procedure TRhemSearchBox.EditEnter(Sender: TObject);
begin
  FFocused := True; Invalidate;
end;

procedure TRhemSearchBox.EditExit(Sender: TObject);
begin
  FFocused := False; Invalidate;
end;

procedure TRhemSearchBox.EditKeyPress(Sender: TObject; var Key: Char);
begin
  if Key = #13 then
  begin
    Key := #0;
    FTimer.Enabled := False;
    if Assigned(FOnSearch) then FOnSearch(Self);
  end
  else if Key = #27 then
  begin
    Key := #0;
    if FEdit.Text <> '' then
    begin
      Clear;
      if Assigned(FOnSearch) then FOnSearch(Self);
    end;
  end;
end;

procedure TRhemSearchBox.TimerFire(Sender: TObject);
begin
  FTimer.Enabled := False;
  if Assigned(FOnSearch) then FOnSearch(Self);
end;

function TRhemSearchBox.GetText: string;
begin
  Result := FEdit.Text;
end;

procedure TRhemSearchBox.SetText(const Value: string);
begin
  FEdit.OnChange := nil;
  try FEdit.Text := Value; finally FEdit.OnChange := EditChange; end;
  Invalidate;
end;

function TRhemSearchBox.GetTextHint: string;
begin
  Result := FEdit.TextHint;
end;

procedure TRhemSearchBox.SetTextHint(const Value: string);
begin
  FEdit.TextHint := Value;
end;

{ TRhemPagination }

constructor TRhemPagination.Create(AOwner: TComponent);
var Size: Integer; Item: TMenuItem;
begin
  inherited;
  Width := 600; Height := 44;
  FPageSize := 25;
  FHover := -1;
  FMenu := TPopupMenu.Create(Self);
  for Size in [10, 25, 50, 100] do
  begin
    Item := TMenuItem.Create(FMenu);
    Item.Caption := IntToStr(Size);
    Item.Tag := Size;
    Item.RadioItem := True;
    Item.OnClick := MenuClick;
    FMenu.Items.Add(Item);
  end;
end;

function TRhemPagination.PageCount: Integer;
begin
  if FTotal <= 0 then Result := 1 else Result := Integer((FTotal + FPageSize - 1) div FPageSize);
end;

procedure TRhemPagination.Layout(out ACount, APageSize, ARange, APrev, ANext: TRect);
var H, X: Integer; Text: string;
begin
  H := Height;
  ANext := Rect(Width - S(36), (H - S(30)) div 2, Width - S(6), (H + S(30)) div 2);
  APrev := Rect(ANext.Left - S(34), ANext.Top, ANext.Left - S(4), ANext.Bottom);
  SetFont(TRhemMetrics.FontSize, clBlack);
  if FTotal = 0 then Text := '0 de 0'
  else Text := Format('%d–%d de %d', [FPageIndex * FPageSize + 1, Min(Int64(FPageIndex + 1) * FPageSize, FTotal), FTotal]);
  X := APrev.Left - S(12) - Canvas.TextWidth(Text);
  ARange := Rect(X, 0, APrev.Left - S(12), H);
  Text := Format('Linhas por página: %d', [FPageSize]);
  APageSize := Rect(X - S(28) - Canvas.TextWidth(Text) - S(20), (H - S(30)) div 2, X - S(20), (H + S(30)) div 2);
  ACount := Rect(S(16), 0, Max(S(16), APageSize.Left - S(8)), H);
end;

procedure TRhemPagination.Paint;
var T: TRhemTokens; CountR, SizeR, RangeR, PrevR, NextR: TRect; Text: string; CanPrev, CanNext: Boolean;
  procedure NavButton(const R: TRect; const AIcon: string; const AEnabled: Boolean; const AIndex: Integer);
  var Color: TColor;
  begin
    if AEnabled and (FHover = AIndex) then RhemFillRoundRect(Canvas, R, S(6), T.SurfaceHover, clNone);
    if AEnabled then Color := T.Text else Color := T.TextDisabled;
    TRhemIcons.Draw(Canvas, AIcon, R, S(TRhemMetrics.IconSizeSmall), Color);
  end;
begin
  T := Tokens;
  Canvas.Brush.Color := RhemParentSurface(Self);
  Canvas.FillRect(ClientRect);
  RhemLine(Canvas, 0, 0, Width, 0, T.Divider);
  Layout(CountR, SizeR, RangeR, PrevR, NextR);
  SetFont(TRhemMetrics.FontSize, T.TextMuted);
  Text := Format('%d registro(s)', [FTotal]);
  if FSelected > 0 then Text := Text + Format('  ·  %d selecionado(s)', [FSelected]);
  RhemDrawText(Canvas, Text, CountR);
  if FHover = 0 then RhemFillRoundRect(Canvas, SizeR, S(6), T.SurfaceHover, clNone);
  SetFont(TRhemMetrics.FontSize, T.TextMuted);
  RhemDrawText(Canvas, Format('Linhas por página: %d', [FPageSize]), Rect(SizeR.Left + S(8), SizeR.Top, SizeR.Right, SizeR.Bottom));
  TRhemIcons.Draw(Canvas, 'chevron-down', Rect(SizeR.Right - S(20), SizeR.Top, SizeR.Right - S(4), SizeR.Bottom), S(14), T.TextMuted);
  SetFont(TRhemMetrics.FontSize, T.Text);
  if FTotal = 0 then Text := '0 de 0'
  else Text := Format('%d–%d de %d', [FPageIndex * FPageSize + 1, Min(Int64(FPageIndex + 1) * FPageSize, FTotal), FTotal]);
  RhemDrawText(Canvas, Text, RangeR, taRightJustify);
  CanPrev := Enabled and (FPageIndex > 0);
  CanNext := Enabled and (FPageIndex < PageCount - 1);
  NavButton(PrevR, 'chevron-left', CanPrev, 1);
  NavButton(NextR, 'chevron-right', CanNext, 2);
end;

procedure TRhemPagination.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var CountR, SizeR, RangeR, PrevR, NextR: TRect; P: TPoint; I: Integer;
begin
  inherited;
  if (Button <> mbLeft) or not Enabled then Exit;
  Layout(CountR, SizeR, RangeR, PrevR, NextR);
  P := Point(X, Y);
  if PrevR.Contains(P) and (FPageIndex > 0) then PageIndex := FPageIndex - 1
  else if NextR.Contains(P) and (FPageIndex < PageCount - 1) then PageIndex := FPageIndex + 1
  else if SizeR.Contains(P) then
  begin
    for I := 0 to FMenu.Items.Count - 1 do FMenu.Items[I].Checked := FMenu.Items[I].Tag = FPageSize;
    P := ClientToScreen(Point(SizeR.Left, SizeR.Bottom));
    FMenu.Popup(P.X, P.Y);
  end;
end;

procedure TRhemPagination.MouseMove(Shift: TShiftState; X, Y: Integer);
var CountR, SizeR, RangeR, PrevR, NextR: TRect; P: TPoint; Hover: Integer;
begin
  inherited;
  Layout(CountR, SizeR, RangeR, PrevR, NextR);
  P := Point(X, Y);
  if SizeR.Contains(P) then Hover := 0
  else if PrevR.Contains(P) then Hover := 1
  else if NextR.Contains(P) then Hover := 2
  else Hover := -1;
  if Hover >= 0 then Cursor := crHandPoint else Cursor := crDefault;
  if Hover <> FHover then
  begin
    FHover := Hover; Invalidate;
  end;
end;

procedure TRhemPagination.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  FHover := -1; Invalidate;
end;

procedure TRhemPagination.MenuClick(Sender: TObject);
begin
  PageSize := TMenuItem(Sender).Tag;
end;

procedure TRhemPagination.SetPageIndex(const Value: Integer);
var V: Integer;
begin
  V := Max(0, Min(Value, PageCount - 1));
  if FPageIndex = V then Exit;
  FPageIndex := V;
  Invalidate;
  if Assigned(FOnChange) and not (csLoading in ComponentState) then FOnChange(Self);
end;

procedure TRhemPagination.SetPageSize(const Value: Integer);
begin
  if (Value < 1) or (FPageSize = Value) then Exit;
  FPageSize := Value;
  FPageIndex := 0;
  Invalidate;
  if Assigned(FOnChange) and not (csLoading in ComponentState) then FOnChange(Self);
end;

procedure TRhemPagination.SetSelected(const Value: Integer);
begin
  if FSelected = Value then Exit;
  FSelected := Value; Invalidate;
end;

procedure TRhemPagination.SetTotal(const Value: Int64);
begin
  if FTotal = Value then Exit;
  FTotal := Max(0, Value);
  if FPageIndex > PageCount - 1 then FPageIndex := PageCount - 1;
  Invalidate;
end;

procedure TRhemPagination.Update(const ATotal: Int64; const APageIndex: Integer);
begin
  FTotal := Max(0, ATotal);
  FPageIndex := Max(0, Min(APageIndex, PageCount - 1));
  Invalidate;
end;

{ TRhemFormField }

constructor TRhemFormField.Create(AOwner: TComponent);
begin
  inherited;
  ControlStyle := ControlStyle + [csAcceptsControls] - [csSetCaption];
  FBoxHeight := TRhemMetrics.ControlHeight;
  Width := 280; Height := 64;
  AutoSize := True;
end;

function TRhemFormField.Editor: TControl;
begin
  if ControlCount > 0 then Result := Controls[0] else Result := nil;
end;

function TRhemFormField.Boxed: Boolean;
begin
  Result := (Editor is TCustomEdit) and not (Editor is TCustomComboBox);
end;

function TRhemFormField.CaptionHeight: Integer;
begin
  if Caption = '' then Result := 0 else Result := S(22);
end;

function TRhemFormField.FooterHeight: Integer;
begin
  if (FDescription = '') and (FErrorText = '') then Result := 0 else Result := S(20);
end;

function TRhemFormField.BoxRect: TRect;
var H: Integer;
begin
  H := S(FBoxHeight);
  if (Editor <> nil) and not Boxed and not (Editor is TCustomComboBox) then
    H := Max(H, Editor.Height);
  Result := Rect(0, CaptionHeight, Width, CaptionHeight + H);
end;

function TRhemFormField.CanAutoSize(var NewWidth, NewHeight: Integer): Boolean;
begin
  Result := True;
  NewHeight := BoxRect.Bottom + FooterHeight;
end;

procedure TRhemFormField.CMRhemSurface(var Message: TMessage);
begin
  // Para o editor e checkboxes filhos: dentro da caixa a superfície é a do campo.
  if Boxed then Message.Result := LRESULT(ColorToRGB(Tokens.InputBackground)) + 1
  else Message.Result := LRESULT(ColorToRGB(RhemParentSurface(Self))) + 1;
end;

procedure TRhemFormField.PrepareEditor;
var T: TRhemTokens; E: TControl;
begin
  E := Editor;
  if (E = nil) or (csDesigning in ComponentState) or FUpdatingChild then Exit;
  if not Boxed then Exit;
  FUpdatingChild := True;
  try
    T := Tokens;
    if E is TEdit then
    begin
      // StyleElements antes de BorderStyle: a troca de borda recria a janela já sem o style hook.
      TEdit(E).StyleElements := [];
      TEdit(E).Color := T.InputBackground;
      TEdit(E).ParentFont := False;
      TRhemTheme.ApplyFont(TEdit(E).Font, Self, TRhemMetrics.FontSize, T.Text);
      if TEdit(E).BorderStyle <> bsNone then TEdit(E).BorderStyle := bsNone
      else if TEdit(E).HandleAllocated then TEdit(E).Perform(CM_RECREATEWND, 0, 0);
    end
    else if E is TMemo then
    begin
      TMemo(E).StyleElements := [seBorder];
      TMemo(E).BorderStyle := bsNone;
      TMemo(E).Color := T.InputBackground;
      TMemo(E).ParentFont := False;
      TRhemTheme.ApplyFont(TMemo(E).Font, Self, TRhemMetrics.FontSize, T.Text);
    end;
  finally
    FUpdatingChild := False;
  end;
end;

procedure TRhemFormField.AlignControls(AControl: TControl; var Rect: TRect);
var E: TControl; B: TRect; H: Integer;
begin
  E := Editor;
  if (E = nil) or (E.Align <> alNone) then
  begin
    inherited;
    Exit;
  end;
  B := BoxRect;
  if Boxed then
  begin
    if E is TCustomMemo then
      E.SetBounds(B.Left + S(12), B.Top + S(8), B.Width - S(24), B.Height - S(16))
    else
    begin
      H := Abs(TEdit(E).Font.Height) + S(6);
      E.SetBounds(B.Left + S(12), B.Top + (B.Height - H) div 2, B.Width - S(24), H);
    end;
  end
  else
    E.SetBounds(B.Left, B.Top + Max(0, (B.Height - E.Height) div 2), B.Width, E.Height);
end;

procedure TRhemFormField.Paint;
var T: TRhemTokens; R, B: TRect; Border: TColor; X: Integer;
begin
  T := Tokens;
  R := ClientRect;
  Canvas.Brush.Color := RhemParentSurface(Self);
  Canvas.FillRect(R);
  if Caption <> '' then
  begin
    SetFont(TRhemMetrics.FontSize, T.TextMuted, [fsBold]);
    if not Enabled then Canvas.Font.Color := T.TextDisabled;
    X := Canvas.TextWidth(Caption);
    RhemDrawText(Canvas, Caption, Rect(0, 0, Width, CaptionHeight - S(4)));
    if FRequired then
    begin
      Canvas.Font.Color := T.Danger;
      RhemDrawText(Canvas, ' *', Rect(X, 0, Width, CaptionHeight - S(4)));
    end;
  end;
  B := BoxRect;
  if Boxed then
  begin
    if FErrorText <> '' then Border := T.Danger
    else if FFocused then Border := T.FocusRing
    else Border := T.Border;
    if Enabled then
      RhemFillRoundRect(Canvas, B, S(TRhemMetrics.Radius), T.InputBackground, Border, IfThen(FFocused, 2, 1) * CurrentPPI / 96)
    else
      RhemFillRoundRect(Canvas, B, S(TRhemMetrics.Radius), RhemBlend(T.InputBackground, T.Background, 0.5), T.Divider);
  end;
  if FooterHeight > 0 then
  begin
    if FErrorText <> '' then
    begin
      SetFont(TRhemMetrics.FontSizeSmall, T.Danger);
      RhemDrawText(Canvas, FErrorText, Rect(0, B.Bottom + S(2), Width, B.Bottom + FooterHeight));
    end
    else
    begin
      SetFont(TRhemMetrics.FontSizeSmall, T.TextMuted);
      RhemDrawText(Canvas, FDescription, Rect(0, B.Bottom + S(2), Width, B.Bottom + FooterHeight));
    end;
  end;
end;

procedure TRhemFormField.CMFocusChanged(var Message: TCMFocusChanged);
var Focus: Boolean;
begin
  inherited;
  Focus := (Message.Sender <> nil) and (Message.Sender <> Self) and ContainsControl(Message.Sender);
  if Focus <> FFocused then
  begin
    FFocused := Focus; Invalidate;
  end;
end;

procedure TRhemFormField.CMControlChange(var Message: TCMControlChange);
begin
  inherited;
  // Enviada depois da inserção do filho (CM_CONTROLLISTCHANGE chega antes).
  if Message.Inserting and not (csLoading in ComponentState) then
  begin
    PrepareEditor;
    Realign;
  end;
end;

procedure TRhemFormField.Loaded;
begin
  inherited;
  PrepareEditor;
  Realign;
end;

procedure TRhemFormField.StyleChanged;
begin
  PrepareEditor;
  Realign;
  Invalidate;
end;

procedure TRhemFormField.SetBoxHeight(const Value: Integer);
begin
  if FBoxHeight = Value then Exit;
  FBoxHeight := Max(20, Value);
  AdjustSize; Realign; Invalidate;
end;

procedure TRhemFormField.SetDescription(const Value: string);
begin
  if FDescription = Value then Exit;
  FDescription := Value; AdjustSize; Invalidate;
end;

procedure TRhemFormField.SetErrorText(const Value: string);
begin
  if FErrorText = Value then Exit;
  FErrorText := Value; AdjustSize; Invalidate;
end;

procedure TRhemFormField.SetRequired(const Value: Boolean);
begin
  FRequired := Value; Invalidate;
end;

end.
