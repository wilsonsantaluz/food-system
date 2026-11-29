unit RhemAliceFood.Desktop.Palette;

// Paleta semântica do administrativo (identidade visual aprovada):
//   escuro: fundo #111827, superfície #1F2937, destaque #2DD4BF
//   claro : fundo #F3F6FA, superfície #FFFFFF, destaque #0F766E
//   menu lateral #16232D nos dois temas.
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
  Winapi.Windows, Vcl.Themes;

class function TUiPalette.IsDarkStyle: Boolean;
var C: COLORREF;
begin
  C := ColorToRGB(StyleServices.GetSystemColor(clWindow));
  Result := (GetRValue(C) * 299 + GetGValue(C) * 587 + GetBValue(C) * 114) < 128000;
end;

class function TUiPalette.Current: TUiPalette;
begin
  Result.Dark := IsDarkStyle;
  if Result.Dark then
  begin
    Result.Background := $00271811; // #111827
    Result.Surface := $0037291F;    // #1F2937
    Result.Border := $00514137;     // #374151
    Result.Text := $00F6F4F3;       // #F3F4F6
    Result.Muted := $00AFA39C;      // #9CA3AF
    Result.Accent := $00BFD42D;     // #2DD4BF
    Result.AccentText := $00271811;
    Result.Success := $0080DE4A;    // #4ADE80
    Result.Warning := $0024BFFB;    // #FBBF24
    Result.Danger := $008571FB;     // #FB7185
  end
  else
  begin
    Result.Background := $00FAF6F3; // #F3F6FA
    Result.Surface := $00FFFFFF;    // #FFFFFF
    Result.Border := $00F0E8E2;     // #E2E8F0
    Result.Text := $002A170F;       // #0F172A
    Result.Muted := $008B7464;      // #64748B
    Result.Accent := $006E760F;     // #0F766E
    Result.AccentText := $00FFFFFF;
    Result.Success := $003D8015;    // #15803D
    Result.Warning := $000E5492;    // #92540E
    Result.Danger := $003C1CB9;     // #B91C3C
  end;
  Result.Sidebar := $002D2316;       // #16232D
  Result.SidebarText := $00E1D5CB;   // #CBD5E1
  Result.SidebarMuted := $008B7464;  // #64748B
  Result.SidebarHover := $0040331E;  // #1E3340
  Result.SidebarActive := $006E760F; // #0F766E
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
