program SvgRender;

// Ferramenta de desenvolvimento: converte cada *.svg de uma pasta em PNG no tamanho
// declarado no próprio SVG (largura/altura), usando o Skia que acompanha o Delphi.
// Usada para as ilustrações da base de demonstração (scripts\demo.ps1).
// Uso: SvgRender <pasta svg> <pasta png>

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.IOUtils, System.Types, System.UITypes, System.Skia;

procedure Render(const ASvgFile, APngFile: string);
var Dom: ISkSVGDOM; Surface: ISkSurface; Size: TSizeF; W, H: Integer;
begin
  Dom := TSkSVGDOM.MakeFromFile(ASvgFile);
  if Dom = nil then raise Exception.Create('SVG inválido: ' + ASvgFile);
  Size := Dom.Root.GetIntrinsicSize(TSizeF.Create(0, 0));
  W := Round(Size.Width); H := Round(Size.Height);
  if (W < 1) or (H < 1) then raise Exception.Create('SVG sem largura/altura: ' + ASvgFile);
  Dom.SetContainerSize(TSizeF.Create(W, H));
  Surface := TSkSurface.MakeRaster(W, H);
  Surface.Canvas.Clear(TAlphaColors.Null);
  Dom.Render(Surface.Canvas);
  TFile.WriteAllBytes(APngFile, Surface.MakeImageSnapshot.Encode(TSkEncodedImageFormat.PNG));
end;

var SvgFile: string;
begin
  try
    if ParamCount <> 2 then raise Exception.Create('Uso: SvgRender <pasta svg> <pasta png>');
    TDirectory.CreateDirectory(ParamStr(2));
    for SvgFile in TDirectory.GetFiles(ParamStr(1), '*.svg') do
      Render(SvgFile, TPath.Combine(ParamStr(2), TPath.GetFileNameWithoutExtension(SvgFile) + '.png'));
    WriteLn('PNG gerados em ', ParamStr(2));
  except
    on E: Exception do begin WriteLn(ErrOutput, E.Message); ExitCode := 1; end;
  end;
end.
