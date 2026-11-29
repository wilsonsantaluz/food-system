program IconRasterizer;

// Ferramenta de desenvolvimento: converte os SVG de build\icons\svg\<variante> em PNG
// (24 e 48 px) usando o Skia que acompanha o Delphi. Os PNG são embutidos no .dfm do
// módulo de ícones; o executável do administrativo NÃO depende do Skia.
// Uso: IconRasterizer <pasta svg> <pasta png>

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.IOUtils, System.Types, System.UITypes, System.Skia;

procedure Render(const ASvgFile, APngFile: string; const ASize: Integer);
var Dom: ISkSVGDOM; Surface: ISkSurface; Image: ISkImage;
begin
  Dom := TSkSVGDOM.MakeFromFile(ASvgFile);
  if Dom = nil then raise Exception.Create('SVG inválido: ' + ASvgFile);
  Surface := TSkSurface.MakeRaster(ASize, ASize);
  Surface.Canvas.Clear(TAlphaColors.Null);
  Surface.Canvas.Scale(ASize / 24, ASize / 24);
  Dom.SetContainerSize(TSizeF.Create(24, 24));
  Dom.Render(Surface.Canvas);
  Image := Surface.MakeImageSnapshot;
  TFile.WriteAllBytes(APngFile, Image.Encode(TSkEncodedImageFormat.PNG));
end;

var Variant, SvgFile, Target: string; Size: Integer;
begin
  try
    if ParamCount <> 2 then raise Exception.Create('Uso: IconRasterizer <pasta svg> <pasta png>');
    for Variant in TDirectory.GetDirectories(ParamStr(1)) do
    begin
      Target := TPath.Combine(ParamStr(2), ExtractFileName(Variant));
      TDirectory.CreateDirectory(Target);
      for SvgFile in TDirectory.GetFiles(Variant, '*.svg') do
        for Size in [24, 48] do
          Render(SvgFile, TPath.Combine(Target, Format('%s-%d.png', [TPath.GetFileNameWithoutExtension(SvgFile), Size])), Size);
    end;
    WriteLn('PNG gerados em ', ParamStr(2));
  except
    on E: Exception do begin WriteLn(ErrOutput, E.Message); ExitCode := 1; end;
  end;
end.
