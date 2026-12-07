unit RhemAliceFood.Desktop.Core.StyleSource;

// Adapta o VSF instalado em memória, usando apenas a API pública do Delphi.
// O arquivo original/Redist nunca é sobrescrito. Nenhum controle é owner-drawn.
interface

uses System.Classes, Vcl.StyleAPI;

procedure CustomizeProductStyle(const ASource: TSeStyleSource);
procedure LoadProductStyle(const AFileName: string);

implementation

uses
  System.SysUtils, System.StrUtils, System.Types, System.IOUtils, Vcl.Graphics, Vcl.Styles,
  Vcl.Themes, Vcl.StyleBitmap, RhemAliceFood.UI.Theme;

procedure NormalizeFont(const AFont: TFont);
begin
  AFont.Name := TRhemMetrics.FontName;
  AFont.Size := TRhemMetrics.FontSize;
  AFont.Style := [];
  AFont.Quality := fqClearType;
end;

procedure NormalizeObjectFonts(const AObject: TSeStyleObject);
var I: Integer;
begin
  NormalizeFont(AObject.Font);
  if AObject is TSeActiveObject then
  begin
    NormalizeFont(TSeActiveObject(AObject).ActiveFont);
    NormalizeFont(TSeActiveObject(AObject).DisabledFont);
  end;
  if AObject is TSeActiveBitmap then NormalizeFont(TSeActiveBitmap(AObject).ActiveFont);
  if AObject is TSeTextObject then
  begin
    NormalizeFont(TSeTextObject(AObject).FontHot);
    NormalizeFont(TSeTextObject(AObject).FontFocused);
    NormalizeFont(TSeTextObject(AObject).FontPressed);
    NormalizeFont(TSeTextObject(AObject).FontDisabled);
  end;
  for I := 0 to AObject.Count - 1 do NormalizeObjectFonts(AObject.Objects[I]);
end;

procedure MenuBitmap(const ASource: TSeStyleSource; const ALink: TSeBitmapLink;
  const AFill, ABorder: TColor; const AFrame: Boolean);
var Bitmap: TSeBitmap; R: TRect;
begin
  // Mantém dimensões/margens do VSF, inclusive suas variantes para High DPI.
  R := ALink.Rect;
  if R.IsEmpty then raise EInvalidOpException.Create('Região de menu ausente no VSF.');
  Bitmap := TSeBitmap.Create;
  try
    Bitmap.Name := 'RhemaMenu' + IntToStr(ASource.Bitmaps.Count);
    // O serializador VSF grava sempre quatro bytes por pixel.
    Bitmap.PixelFormat := pf32bit;
    Bitmap.SetSize(R.Width, R.Height);
    Bitmap.AlphaBlend := False;
    Bitmap.Canvas.Brush.Color := AFill;
    Bitmap.Canvas.FillRect(Rect(0, 0, Bitmap.Width, Bitmap.Height));
    if AFrame then
    begin
      Bitmap.Canvas.Brush.Style := bsClear;
      Bitmap.Canvas.Pen.Color := ABorder;
      Bitmap.Canvas.Rectangle(0, 0, Bitmap.Width, Bitmap.Height);
    end;
    Bitmap.ClearAlpha(255);
    ASource.Bitmaps.Add(Bitmap); // O source passa a ser dono da imagem.
  except
    Bitmap.Free;
    raise;
  end;
  ALink.Image := Bitmap;
  ALink.Rect := Rect(0, 0, Bitmap.Width, Bitmap.Height);
  ALink.Name := Bitmap.Name;
  ALink.Masked := False;
  ALink.MaskedAngles := False;
  ALink.MaskedBorder := False;
end;

procedure NormalizeMenu(const ASource: TSeStyleSource; const AName: string;
  const ATokens: TRhemTokens);
var Root, Item: TSeStyleObject; I: Integer; Fill: TColor;
begin
  Root := ASource.GetObjectByName(AName);
  if Root = nil then raise EInvalidOpException.Create('Menu ausente no VSF: ' + AName);
  // A cor do objeto raiz pinta o fundo do menu; sem isto o VSF mantém a face
  // acinzentada/azulada original mesmo quando as cores do sistema foram trocadas.
  Root.Color := ATokens.Surface;
  Root.Font.Color := ATokens.Text;
  Root.Font.Style := [fsBold];
  for I := 0 to Root.Count - 1 do
  begin
    Item := Root.Objects[I];
    if not (Item is TSeBitmapObject) then Continue;
    if StartsText('Frame', Item.Name) or StartsText('Item', Item.Name) or
      StartsText('Separator', Item.Name) then
    begin
      Fill := ATokens.Surface;
      if StartsText('Separator', Item.Name) then Fill := ATokens.Divider;
      MenuBitmap(ASource, TSeBitmapObject(Item).Bitmap, Fill, ATokens.Border,
        StartsText('Frame', Item.Name));
      if Item is TSeActiveBitmap then
        MenuBitmap(ASource, TSeActiveBitmap(Item).ActiveBitmap,
          ATokens.SurfaceHover, ATokens.Border, False);
      Item.Masked := False;
      TSeBitmapObject(Item).MaskedAngles := False;
      TSeBitmapObject(Item).MaskedBorder := False;
      // Texto dos itens: mesma fonte/antialias e cor dos componentes Rhema.
      Item.Font.Color := ATokens.Text;
      Item.Font.Style := [fsBold];
      if Item is TSeActiveObject then
      begin
        TSeActiveObject(Item).ActiveFont.Color := ATokens.Text;
        TSeActiveObject(Item).ActiveFont.Style := [fsBold];
        TSeActiveObject(Item).DisabledFont.Color := ATokens.TextDisabled;
        TSeActiveObject(Item).DisabledFont.Style := [fsBold];
      end;
    end;
  end;
end;

procedure CustomizeProductStyle(const ASource: TSeStyleSource);
var Tokens: TRhemTokens; Font: TSeStyleFont; I: Integer;
begin
  if not TRhemTheme.IsProductStyle(ASource.Name) then Exit;
  Tokens := TRhemTheme.ProductTokens(RhemLuminance(ASource.SysColors[clWindow]) < 0.5);
  for Font := Low(TSeStyleFont) to High(TSeStyleFont) do NormalizeFont(ASource.Fonts[Font]);
  for I := 0 to ASource.Count - 1 do NormalizeObjectFonts(ASource.Objects[I]);
  ASource.SysColors[clMenu] := Tokens.Surface;
  ASource.SysColors[clMenuBar] := Tokens.Surface;
  ASource.SysColors[clMenuText] := Tokens.Text;
  ASource.SysColors[clMenuHighlight] := Tokens.SurfaceHover;
  ASource.SysColors[clBtnFace] := Tokens.Surface;
  ASource.SysColors[clBtnText] := Tokens.Text;
  ASource.SysColors[clWindow] := Tokens.InputBackground;
  ASource.SysColors[clWindowText] := Tokens.Text;
  ASource.SysColors[clHighlight] := Tokens.Selection;
  ASource.SysColors[clHighlightText] := Tokens.SelectionText;
  ASource.Colors[ktcListBox] := Tokens.InputBackground;
  ASource.Colors[ktcComboBox] := Tokens.InputBackground;
  ASource.Fonts[ktfMenuItemTextNormal].Color := Tokens.Text;
  ASource.Fonts[ktfMenuItemTextHot].Color := Tokens.Text;
  ASource.Fonts[ktfMenuItemTextSelected].Color := Tokens.Text;
  ASource.Fonts[ktfMenuItemTextDisabled].Color := Tokens.TextDisabled;
  ASource.Fonts[ktfPopupMenuItemTextNormal].Color := Tokens.Text;
  ASource.Fonts[ktfPopupMenuItemTextHot].Color := Tokens.Text;
  ASource.Fonts[ktfPopupMenuItemTextSelected].Color := Tokens.Text;
  ASource.Fonts[ktfPopupMenuItemTextDisabled].Color := Tokens.TextDisabled;
  // Mesmo destaque do cabeçalho do TRhemDataGrid: Segoe UI 9 em negrito.
  ASource.Fonts[ktfMenuItemTextNormal].Style := [fsBold];
  ASource.Fonts[ktfMenuItemTextSelected].Style := [fsBold];
  ASource.Fonts[ktfMenuItemTextHot].Style := [fsBold];
  ASource.Fonts[ktfMenuItemTextDisabled].Style := [fsBold];
  ASource.Fonts[ktfPopupMenuItemTextNormal].Style := [fsBold];
  ASource.Fonts[ktfPopupMenuItemTextSelected].Style := [fsBold];
  ASource.Fonts[ktfPopupMenuItemTextHot].Style := [fsBold];
  ASource.Fonts[ktfPopupMenuItemTextDisabled].Style := [fsBold];
  NormalizeMenu(ASource, 'MenuBar', Tokens);
  NormalizeMenu(ASource, 'PopupMenu', Tokens);
end;

procedure LoadProductStyle(const AFileName: string);
var Source: TSeStyleSource; TemporaryFile: string; Id: TGUID;
begin
  Source := TSeStyleSource.Create(nil);
  CreateGUID(Id);
  TemporaryFile := TPath.Combine(TPath.GetTempPath, 'RhemaStyle.' + GUIDToString(Id) + '.vsf');
  try
    Source.LoadFromFile(AFileName);
    CustomizeProductStyle(Source);
    // A API p?blica registra o arquivo e guarda sua c?pia em mem?ria.
    Source.SaveToFile(TemporaryFile);
    TStyleManager.LoadFromFile(TemporaryFile);
  finally
    Source.Free;
    if TFile.Exists(TemporaryFile) then TFile.Delete(TemporaryFile);
  end;
end;

end.
