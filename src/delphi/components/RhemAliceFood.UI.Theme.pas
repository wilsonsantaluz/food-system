unit RhemAliceFood.UI.Theme;

// Design tokens do RhemAlice-Food para os componentes visuais (pacote RhemAliceFoodR).
//
//  - TRhemTokens: cores semânticas, raios, alturas e espaçamentos (pixels lógicos a 96 DPI).
//  - TRhemTheme.Tokens: tokens do VCL Style ativo. Nos estilos padrão do produto
//    (Glow, Windows Modern, Windows Modern Dark e o nativo "Windows") usa a paleta de
//    referência aprovada; em qualquer outro estilo instalado deriva os tokens das cores
//    do próprio estilo (nunca assume que todos os estilos têm a mesma paleta).
//  - Desenho anti-serrilhado (GDI+) de superfícies arredondadas e de ícones monocromáticos
//    tingidos com a cor do token: o mesmo ícone funciona em qualquer tema.
//
// Os componentes leem os tokens a cada pintura e repintam ao receber CM_STYLECHANGED;
// nenhuma tela precisa repintar manualmente após a troca de tema.
// Cores TColor em Delphi são BGR: #RRGGBB -> $00BBGGRR.

interface

uses
  System.Classes, System.Types, System.SysUtils, System.Generics.Collections,
  Winapi.Windows, Winapi.Messages, Winapi.ActiveX, Vcl.Graphics, Vcl.Controls, Winapi.GDIPOBJ, Winapi.GDIPAPI;

const
  // Contêineres temáticos respondem com (cor da superfície + 1); 0 = não tratado.
  CM_RHEMSURFACE = WM_USER + $5A1;

type
  TRhemTone = (rtNeutral, rtSuccess, rtWarning, rtDanger, rtInfo, rtAccent);

  TRhemTokens = record
    Dark: Boolean;
    StyleName: string;
    FromProductPalette: Boolean;
    // Superfícies
    Background, Surface, SurfaceElevated, SurfaceHover, SurfacePressed, InputBackground: TColor;
    Border, BorderStrong, Divider: TColor;
    // Texto
    Text, TextMuted, TextDisabled: TColor;
    // Destaque e seleção
    Accent, AccentHover, AccentPressed, AccentText, Selection, SelectionText, FocusRing: TColor;
    // Estados semânticos (texto/ícone) e fundos suaves para pílulas
    Success, Warning, Danger, Info: TColor;
    SuccessSoft, WarningSoft, DangerSoft, InfoSoft, NeutralSoft, AccentSoft: TColor;
    // Menu lateral do shell (igual nos dois temas)
    Sidebar, SidebarText, SidebarMuted, SidebarHover, SidebarActive: TColor;
    function ToneColor(const ATone: TRhemTone): TColor;
    function ToneSoft(const ATone: TRhemTone): TColor;
  end;

  // Métricas lógicas (96 DPI). Use TRhemTheme.Scale(AControl, Valor) para pixels físicos.
  TRhemMetrics = record
  const
    FontName = 'Segoe UI';
    FontSize = 9;            // pt: corpo
    FontSizeSmall = 8;       // pt: rótulos e metadados
    FontSizeTitle = 12;      // pt: títulos de cartões
    FontSizePage = 18;       // pt: título da página
    Radius = 8;
    RadiusLarge = 12;
    ControlHeight = 36;
    ControlHeightSmall = 30;
    RowHeight = 44;
    RowHeightDense = 38;
    HeaderHeight = 42;
    IconSize = 18;
    IconSizeSmall = 16;
    Space1 = 4;
    Space2 = 8;
    Space3 = 12;
    Space4 = 16;
    Space5 = 24;
  end;

  TRhemTheme = class
  private
    class var FTokens: TRhemTokens;
    class var FStyleName: string;
    class var FValid: Boolean;
    class function BuildTokens: TRhemTokens; static;
  public
    // Tokens do estilo ativo (recalculados automaticamente quando o estilo muda).
    class function Tokens: TRhemTokens; static;
    class procedure Invalidate; static;
    class function IsProductStyle(const AStyleName: string): Boolean; static;
    class function ProductTokens(const ADark: Boolean): TRhemTokens; static;
    class function Scale(const AControl: TControl; const AValue: Integer): Integer; static;
    class procedure ApplyFont(const AFont: TFont; const AControl: TControl; const ASizePt: Integer;
      const AColor: TColor; const AStyle: TFontStyles = []); static;
  end;

  // Biblioteca central de ícones (máscaras PNG brancas embutidas no pacote como RCDATA
  // "RHEMICON_<NOME>_<TAMANHO>", geradas por scripts\generate-icons.cmd).
  TRhemIcons = class
  private
    type
      TEntry = class
        Stream: TMemoryStream;
        Adapter: IStream;
        Bitmap: TGPBitmap;
        destructor Destroy; override;
      end;
    class var FCache: TObjectDictionary<string, TEntry>;
    class var FNames: TStringList;
    class function Load(const AName: string; const ASize: Integer): TEntry; static;
    class procedure LoadNames; static;
  public
    class destructor Destroy;
    class function Exists(const AName: string): Boolean; static;
    class function Names: TStrings; static;
    // Desenha o ícone AName centralizado em ARect com o lado ASize (pixels físicos) na cor AColor.
    class procedure Draw(const ACanvas: TCanvas; const AName: string; const ARect: TRect;
      const ASize: Integer; const AColor: TColor; const AOpacity: Single = 1); static;
  end;

function RhemBlend(const AFrom, ATo: TColor; const AAmount: Single): TColor;
function RhemLuminance(const AColor: TColor): Single;
function RhemContrastText(const ABackground: TColor): TColor;

// Superfície com cantos arredondados (anti-serrilhada). ABorder = clNone para sem borda.
procedure RhemFillRoundRect(const ACanvas: TCanvas; const ARect: TRect; const ARadius: Integer;
  const AFill, ABorder: TColor; const ABorderWidth: Single = 1);
// Linha de 1 px (separadores).
procedure RhemLine(const ACanvas: TCanvas; const X1, Y1, X2, Y2: Integer; const AColor: TColor);
// Ponto (indicador de situação).
procedure RhemFillCircle(const ACanvas: TCanvas; const ACenter: TPoint; const ARadius: Single; const AColor: TColor);
// Texto em uma linha com reticências, alinhado verticalmente ao centro.
procedure RhemDrawText(const ACanvas: TCanvas; const AText: string; ARect: TRect;
  const AAlignment: TAlignment = taLeftJustify; const AWordWrap: Boolean = False);
// Cor da superfície por trás do controle (para pintar fora dos cantos arredondados).
function RhemParentSurface(const AControl: TControl): TColor;

implementation

{$R RhemAliceFood.UI.Icons.res}

uses
  System.Math, System.UITypes, Vcl.Themes, Vcl.ExtCtrls, Vcl.Forms;

function Hex(const ARgb: Cardinal): TColor;
begin
  // #RRGGBB -> TColor (BGR)
  Result := TColor(((ARgb and $FF) shl 16) or (ARgb and $FF00) or ((ARgb shr 16) and $FF));
end;

function RhemBlend(const AFrom, ATo: TColor; const AAmount: Single): TColor;
var A, B: Cardinal; T: Single;
begin
  A := ColorToRGB(AFrom); B := ColorToRGB(ATo);
  T := EnsureRange(AAmount, 0, 1);
  Result := TColor(RGB(
    Round(GetRValue(A) + (GetRValue(B) - GetRValue(A)) * T),
    Round(GetGValue(A) + (GetGValue(B) - GetGValue(A)) * T),
    Round(GetBValue(A) + (GetBValue(B) - GetBValue(A)) * T)));
end;

function RhemLuminance(const AColor: TColor): Single;
var C: Cardinal;
begin
  C := ColorToRGB(AColor);
  Result := (GetRValue(C) * 0.299 + GetGValue(C) * 0.587 + GetBValue(C) * 0.114) / 255;
end;

function RhemContrastText(const ABackground: TColor): TColor;
begin
  if RhemLuminance(ABackground) > 0.55 then Result := Hex($111827) else Result := clWhite;
end;

function GPColor(const AColor: TColor; const AAlpha: Byte = 255): TGPColor;
var C: Cardinal;
begin
  C := ColorToRGB(AColor);
  Result := MakeColor(AAlpha, GetRValue(C), GetGValue(C), GetBValue(C));
end;

{ TRhemTokens }

function TRhemTokens.ToneColor(const ATone: TRhemTone): TColor;
begin
  case ATone of
    rtSuccess: Result := Success;
    rtWarning: Result := Warning;
    rtDanger: Result := Danger;
    rtInfo: Result := Info;
    rtAccent: Result := Accent;
  else Result := TextMuted;
  end;
end;

function TRhemTokens.ToneSoft(const ATone: TRhemTone): TColor;
begin
  case ATone of
    rtSuccess: Result := SuccessSoft;
    rtWarning: Result := WarningSoft;
    rtDanger: Result := DangerSoft;
    rtInfo: Result := InfoSoft;
    rtAccent: Result := AccentSoft;
  else Result := NeutralSoft;
  end;
end;

{ TRhemTheme }

class function TRhemTheme.IsProductStyle(const AStyleName: string): Boolean;
begin
  Result := SameText(AStyleName, 'Glow') or SameText(AStyleName, 'Windows Modern') or
    SameText(AStyleName, 'Windows Modern Dark') or SameText(AStyleName, 'Windows');
end;

class function TRhemTheme.ProductTokens(const ADark: Boolean): TRhemTokens;
begin
  Result := Default(TRhemTokens);
  Result.Dark := ADark;
  Result.FromProductPalette := True;
  if ADark then
  begin
    Result.Background := Hex($111827);
    Result.Surface := Hex($1F2937);
    Result.SurfaceElevated := Hex($263243);
    Result.SurfaceHover := Hex($28364A);
    Result.SurfacePressed := Hex($2E3D52);
    Result.InputBackground := Hex($172130);
    Result.Border := Hex($303D4D);
    Result.BorderStrong := Hex($435266);
    Result.Divider := Hex($2A3646);
    Result.Text := Hex($F3F4F6);
    Result.TextMuted := Hex($A7B2C4);
    Result.TextDisabled := Hex($6B7789);
    Result.Accent := Hex($2DD4BF);
    Result.AccentHover := Hex($5EEAD4);
    Result.AccentPressed := Hex($14B8A6);
    Result.AccentText := Hex($0B1A1E);
    Result.Selection := Hex($153B3C);
    Result.SelectionText := Hex($F3F4F6);
    Result.FocusRing := Hex($2DD4BF);
    Result.Success := Hex($4ADE80);
    Result.Warning := Hex($FBBF24);
    Result.Danger := Hex($FB7185);
    Result.Info := Hex($60A5FA);
  end
  else
  begin
    Result.Background := Hex($F3F6FA);
    Result.Surface := Hex($FFFFFF);
    Result.SurfaceElevated := Hex($F8FAFC);
    Result.SurfaceHover := Hex($F1F5F9);
    Result.SurfacePressed := Hex($E8EEF5);
    Result.InputBackground := Hex($FFFFFF);
    Result.Border := Hex($D7DFE9);
    Result.BorderStrong := Hex($B8C4D3);
    Result.Divider := Hex($E6EBF1);
    Result.Text := Hex($172337);
    Result.TextMuted := Hex($64748B);
    Result.TextDisabled := Hex($A0AEC0);
    Result.Accent := Hex($0F766E);
    Result.AccentHover := Hex($115E59);
    Result.AccentPressed := Hex($134E4A);
    Result.AccentText := Hex($FFFFFF);
    Result.Selection := Hex($E5F4F1);
    Result.SelectionText := Hex($172337);
    Result.FocusRing := Hex($0F766E);
    Result.Success := Hex($15803D);
    Result.Warning := Hex($B45309);
    Result.Danger := Hex($C43D45);
    Result.Info := Hex($2563EB);
  end;
  Result.SuccessSoft := RhemBlend(Result.Surface, Result.Success, 0.16);
  Result.WarningSoft := RhemBlend(Result.Surface, Result.Warning, 0.16);
  Result.DangerSoft := RhemBlend(Result.Surface, Result.Danger, 0.16);
  Result.InfoSoft := RhemBlend(Result.Surface, Result.Info, 0.16);
  Result.AccentSoft := RhemBlend(Result.Surface, Result.Accent, 0.16);
  Result.NeutralSoft := RhemBlend(Result.Surface, Result.TextMuted, 0.16);
  Result.Sidebar := Hex($16232D);
  Result.SidebarText := Hex($CBD5E1);
  Result.SidebarMuted := Hex($64748B);
  Result.SidebarHover := Hex($1E3340);
  Result.SidebarActive := Hex($0F766E);
end;

class function TRhemTheme.BuildTokens: TRhemTokens;
var
  Style: TCustomStyleServices;
  Window, Face, WindowText, Highlight: TColor;
  Dark: Boolean;
begin
  Style := StyleServices;
  Window := ColorToRGB(Style.GetSystemColor(clWindow));
  Dark := RhemLuminance(Window) < 0.5;
  if IsProductStyle(TStyleManager.ActiveStyle.Name) then
  begin
    Result := ProductTokens(Dark);
    Result.StyleName := TStyleManager.ActiveStyle.Name;
    Exit;
  end;
  // Estilo de terceiros: deriva os tokens das cores do próprio estilo.
  Face := ColorToRGB(Style.GetSystemColor(clBtnFace));
  WindowText := ColorToRGB(Style.GetSystemColor(clWindowText));
  Highlight := ColorToRGB(Style.GetSystemColor(clHighlight));
  Result := ProductTokens(Dark); // semânticos e menu lateral como base
  Result.FromProductPalette := False;
  Result.StyleName := TStyleManager.ActiveStyle.Name;
  Result.Background := Face;
  Result.Surface := Window;
  Result.SurfaceElevated := RhemBlend(Window, WindowText, 0.04);
  Result.SurfaceHover := RhemBlend(Window, WindowText, 0.07);
  Result.SurfacePressed := RhemBlend(Window, WindowText, 0.11);
  Result.InputBackground := Window;
  Result.Border := RhemBlend(Window, WindowText, 0.18);
  Result.BorderStrong := RhemBlend(Window, WindowText, 0.32);
  Result.Divider := RhemBlend(Window, WindowText, 0.10);
  Result.Text := WindowText;
  Result.TextMuted := RhemBlend(WindowText, Window, 0.38);
  Result.TextDisabled := RhemBlend(WindowText, Window, 0.6);
  Result.Accent := Highlight;
  Result.AccentHover := RhemBlend(Highlight, WindowText, 0.15);
  Result.AccentPressed := RhemBlend(Highlight, WindowText, 0.25);
  Result.AccentText := RhemContrastText(Highlight);
  Result.Selection := RhemBlend(Window, Highlight, 0.22);
  Result.SelectionText := WindowText;
  Result.FocusRing := Highlight;
  Result.SuccessSoft := RhemBlend(Window, Result.Success, 0.16);
  Result.WarningSoft := RhemBlend(Window, Result.Warning, 0.16);
  Result.DangerSoft := RhemBlend(Window, Result.Danger, 0.16);
  Result.InfoSoft := RhemBlend(Window, Result.Info, 0.16);
  Result.AccentSoft := RhemBlend(Window, Highlight, 0.16);
  Result.NeutralSoft := RhemBlend(Window, Result.TextMuted, 0.16);
end;

class function TRhemTheme.Tokens: TRhemTokens;
var Name: string;
begin
  Name := TStyleManager.ActiveStyle.Name;
  if not FValid or (Name <> FStyleName) then
  begin
    FTokens := BuildTokens;
    FStyleName := Name;
    FValid := True;
  end;
  Result := FTokens;
end;

class procedure TRhemTheme.Invalidate;
begin
  FValid := False;
end;

class function TRhemTheme.Scale(const AControl: TControl; const AValue: Integer): Integer;
begin
  if AControl = nil then Exit(AValue);
  Result := MulDiv(AValue, AControl.CurrentPPI, 96);
end;

class procedure TRhemTheme.ApplyFont(const AFont: TFont; const AControl: TControl; const ASizePt: Integer;
  const AColor: TColor; const AStyle: TFontStyles);
var PPI: Integer;
begin
  PPI := 96;
  if AControl <> nil then PPI := AControl.CurrentPPI;
  AFont.Name := TRhemMetrics.FontName;
  AFont.Height := -MulDiv(ASizePt, PPI, 72);
  AFont.Color := AColor;
  AFont.Style := AStyle;
end;

{ drawing }

function RoundPath(const R: TGPRectF; const ARadius: Single): TGPGraphicsPath;
var D: Single;
begin
  Result := TGPGraphicsPath.Create;
  D := Min(ARadius * 2, Min(R.Width, R.Height));
  if D <= 0.5 then
  begin
    Result.AddRectangle(R);
    Exit;
  end;
  Result.AddArc(R.X, R.Y, D, D, 180, 90);
  Result.AddArc(R.X + R.Width - D, R.Y, D, D, 270, 90);
  Result.AddArc(R.X + R.Width - D, R.Y + R.Height - D, D, D, 0, 90);
  Result.AddArc(R.X, R.Y + R.Height - D, D, D, 90, 90);
  Result.CloseFigure;
end;

procedure RhemFillRoundRect(const ACanvas: TCanvas; const ARect: TRect; const ARadius: Integer;
  const AFill, ABorder: TColor; const ABorderWidth: Single);
var
  G: TGPGraphics; Path: TGPGraphicsPath; Brush: TGPSolidBrush; Pen: TGPPen; R: TGPRectF; Inset: Single;
begin
  if ARect.IsEmpty then Exit;
  G := TGPGraphics.Create(ACanvas.Handle);
  try
    G.SetSmoothingMode(SmoothingModeAntiAlias);
    G.SetPixelOffsetMode(PixelOffsetModeHalf);
    Inset := 0;
    if ABorder <> clNone then Inset := ABorderWidth / 2;
    R := MakeRect(ARect.Left + Inset, ARect.Top + Inset, ARect.Width - Inset * 2, ARect.Height - Inset * 2);
    Path := RoundPath(R, ARadius);
    try
      if AFill <> clNone then
      begin
        Brush := TGPSolidBrush.Create(GPColor(AFill));
        try G.FillPath(Brush, Path); finally Brush.Free; end;
      end;
      if ABorder <> clNone then
      begin
        Pen := TGPPen.Create(GPColor(ABorder), ABorderWidth);
        try G.DrawPath(Pen, Path); finally Pen.Free; end;
      end;
    finally
      Path.Free;
    end;
  finally
    G.Free;
  end;
end;

procedure RhemLine(const ACanvas: TCanvas; const X1, Y1, X2, Y2: Integer; const AColor: TColor);
begin
  ACanvas.Pen.Color := AColor;
  ACanvas.Pen.Width := 1;
  ACanvas.Pen.Style := psSolid;
  ACanvas.MoveTo(X1, Y1);
  ACanvas.LineTo(X2, Y2);
end;

procedure RhemFillCircle(const ACanvas: TCanvas; const ACenter: TPoint; const ARadius: Single; const AColor: TColor);
var G: TGPGraphics; Brush: TGPSolidBrush;
begin
  G := TGPGraphics.Create(ACanvas.Handle);
  try
    G.SetSmoothingMode(SmoothingModeAntiAlias);
    G.SetPixelOffsetMode(PixelOffsetModeHalf);
    Brush := TGPSolidBrush.Create(GPColor(AColor));
    try G.FillEllipse(Brush, ACenter.X - ARadius, ACenter.Y - ARadius, ARadius * 2, ARadius * 2);
    finally Brush.Free; end;
  finally
    G.Free;
  end;
end;

procedure RhemDrawText(const ACanvas: TCanvas; const AText: string; ARect: TRect;
  const AAlignment: TAlignment; const AWordWrap: Boolean);
var Flags: Cardinal; S: string;
begin
  if (AText = '') or ARect.IsEmpty then Exit;
  Flags := DT_NOPREFIX or DT_END_ELLIPSIS;
  if AWordWrap then Flags := Flags or DT_WORDBREAK else Flags := Flags or DT_SINGLELINE or DT_VCENTER;
  case AAlignment of
    taRightJustify: Flags := Flags or DT_RIGHT;
    taCenter: Flags := Flags or DT_CENTER;
  else Flags := Flags or DT_LEFT;
  end;
  S := AText;
  ACanvas.Brush.Style := bsClear;
  DrawText(ACanvas.Handle, PChar(S), Length(S), ARect, Flags);
end;

function RhemParentSurface(const AControl: TControl): TColor;
var P: TWinControl; Color: TColor;
begin
  P := AControl.Parent;
  while P <> nil do
  begin
    // Contêineres temáticos expõem a cor de fundo pela mensagem CM_RHEMSURFACE.
    Color := TColor(P.Perform(CM_RHEMSURFACE, 0, 0));
    if Color <> 0 then Exit(TColor(Color - 1));
    if (P is TCustomPanel) and not TPanel(P).ParentBackground then Exit(TPanel(P).Color);
    if P is TCustomForm then Break;
    P := P.Parent;
  end;
  Result := TRhemTheme.Tokens.Background;
end;

{ TRhemIcons }

destructor TRhemIcons.TEntry.Destroy;
begin
  Bitmap.Free;
  Adapter := nil;
  Stream.Free;
  inherited;
end;

class destructor TRhemIcons.Destroy;
begin
  FreeAndNil(FCache);
  FreeAndNil(FNames);
end;

function EnumNames(AModule: HMODULE; AType, AName: PChar; AParam: NativeInt): BOOL; stdcall;
var Name: string;
begin
  if NativeUInt(AName) > $FFFF then
  begin
    Name := AName;
    if Name.StartsWith('RHEMICON_') and Name.EndsWith('_24') then
      TStringList(AParam).Add(LowerCase(Copy(Name, 10, Length(Name) - 12)).Replace('_', '-'));
  end;
  Result := True;
end;

class procedure TRhemIcons.LoadNames;
begin
  if FNames <> nil then Exit;
  FNames := TStringList.Create;
  FNames.Sorted := True;
  FNames.Duplicates := dupIgnore;
  EnumResourceNames(HInstance, RT_RCDATA, @EnumNames, NativeInt(FNames));
end;

class function TRhemIcons.Names: TStrings;
begin
  LoadNames;
  Result := FNames;
end;

class function TRhemIcons.Exists(const AName: string): Boolean;
begin
  LoadNames;
  Result := FNames.IndexOf(LowerCase(AName)) >= 0;
end;

class function TRhemIcons.Load(const AName: string; const ASize: Integer): TEntry;
var Key, ResName: string; Res: TResourceStream;
begin
  Key := LowerCase(AName) + '@' + IntToStr(ASize);
  if FCache = nil then FCache := TObjectDictionary<string, TEntry>.Create([doOwnsValues]);
  if FCache.TryGetValue(Key, Result) then Exit;
  Result := nil;
  ResName := 'RHEMICON_' + UpperCase(AName).Replace('-', '_') + '_' + IntToStr(ASize);
  if FindResource(HInstance, PChar(ResName), RT_RCDATA) = 0 then
  begin
    FCache.Add(Key, nil);
    Exit;
  end;
  Result := TEntry.Create;
  try
    Result.Stream := TMemoryStream.Create;
    Res := TResourceStream.Create(HInstance, ResName, RT_RCDATA);
    try Result.Stream.CopyFrom(Res, 0); finally Res.Free; end;
    Result.Stream.Position := 0;
    Result.Adapter := TStreamAdapter.Create(Result.Stream, soReference);
    Result.Bitmap := TGPBitmap.Create(Result.Adapter);
  except
    Result.Free;
    raise;
  end;
  FCache.Add(Key, Result);
end;

class procedure TRhemIcons.Draw(const ACanvas: TCanvas; const AName: string; const ARect: TRect;
  const ASize: Integer; const AColor: TColor; const AOpacity: Single);
var
  Entry: TEntry; G: TGPGraphics; Attributes: TGPImageAttributes; Matrix: TColorMatrix;
  C: Cardinal; X, Y: Integer;
begin
  if (AName = '') or (ASize <= 0) then Exit;
  if ASize > 24 then Entry := Load(AName, 48) else Entry := Load(AName, 24);
  if Entry = nil then Entry := Load(AName, 48);
  if Entry = nil then Exit;
  C := ColorToRGB(AColor);
  FillChar(Matrix, SizeOf(Matrix), 0);
  Matrix[3, 3] := AOpacity;
  Matrix[4, 0] := GetRValue(C) / 255;
  Matrix[4, 1] := GetGValue(C) / 255;
  Matrix[4, 2] := GetBValue(C) / 255;
  Matrix[4, 4] := 1;
  X := ARect.Left + (ARect.Width - ASize) div 2;
  Y := ARect.Top + (ARect.Height - ASize) div 2;
  G := TGPGraphics.Create(ACanvas.Handle);
  Attributes := TGPImageAttributes.Create;
  try
    G.SetInterpolationMode(InterpolationModeHighQualityBicubic);
    G.SetPixelOffsetMode(PixelOffsetModeHalf);
    Attributes.SetColorMatrix(Matrix, ColorMatrixFlagsDefault, ColorAdjustTypeBitmap);
    G.DrawImage(Entry.Bitmap, MakeRect(X, Y, ASize, ASize), 0, 0, Entry.Bitmap.GetWidth,
      Entry.Bitmap.GetHeight, UnitPixel, Attributes);
  finally
    Attributes.Free;
    G.Free;
  end;
end;

end.
