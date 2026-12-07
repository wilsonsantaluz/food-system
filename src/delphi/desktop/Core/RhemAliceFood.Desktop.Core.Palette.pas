unit RhemAliceFood.Desktop.Core.Palette;

// Paleta semântica do shell (menu lateral, cabeçalho, dashboard). Os valores vêm dos
// design tokens de RhemAliceFood.UI.Theme (fonte única): escuro #111827/#1F2937/#2DD4BF,
// claro #F3F6FA/#FFFFFF/#0F766E e, em estilos de terceiros, cores derivadas do estilo.
// Os controles nativos continuam pintados pelo VCL Style ativo; só as superfícies
// marcadas (painéis com StyleElements sem seClient) recebem estas cores.
// Cores TColor em Delphi são BGR: #RRGGBB -> $00BBGGRR.

interface

uses
  Vcl.Graphics, Vcl.Controls, Vcl.ExtCtrls;

type
  TUiPalette = record
    Dark: Boolean;
    Background, Surface, Border, Text, Muted, Accent, AccentText: TColor;
    Sidebar, SidebarText, SidebarMuted, SidebarHover, SidebarActive: TColor;
    Success, Warning, Danger: TColor;
    class function Current: TUiPalette; static;
    class function IsDarkStyle: Boolean; static;
  end;

const
  DarkStyleName = 'Glow';
  LightStyleNames: array[0..1] of string = ('Windows Modern', 'Windows');

// Pinta um "cartão": painel externo como borda (1 px) e interno como superfície.
procedure PaintCard(const AOuter, AInner: TPanel; const APalette: TUiPalette);
procedure PaintSurface(const APanel: TPanel; const AColor: TColor);

implementation

uses
  RhemAliceFood.UI.Theme;

class function TUiPalette.IsDarkStyle: Boolean;
begin
  Result := TRhemTheme.Tokens.Dark;
end;

class function TUiPalette.Current: TUiPalette;
var T: TRhemTokens;
begin
  // Fonte única: design tokens do pacote de componentes (RhemAliceFood.UI.Theme).
  T := TRhemTheme.Tokens;
  Result.Dark := T.Dark;
  Result.Background := T.Background;
  Result.Surface := T.Surface;
  Result.Border := T.Border;
  Result.Text := T.Text;
  Result.Muted := T.TextMuted;
  Result.Accent := T.Accent;
  Result.AccentText := T.AccentText;
  Result.Success := T.Success;
  Result.Warning := T.Warning;
  Result.Danger := T.Danger;
  Result.Sidebar := T.Sidebar;
  Result.SidebarText := T.SidebarText;
  Result.SidebarMuted := T.SidebarMuted;
  Result.SidebarHover := T.SidebarHover;
  Result.SidebarActive := T.SidebarActive;
end;

procedure PaintSurface(const APanel: TPanel; const AColor: TColor);
begin
  APanel.ParentBackground := False;
  APanel.Color := AColor;
end;

procedure PaintCard(const AOuter, AInner: TPanel; const APalette: TUiPalette);
begin
  PaintSurface(AOuter, APalette.Border);
  PaintSurface(AInner, APalette.Surface);
end;

end.
