unit RhemAliceFood.Setup.QrCode;

// Geração local do QR Code do Setup (ACBr DelphiZXingQRCode, já no projeto).
// Usado pela tela final e por um verificador de build que decodifica o bitmap real.

interface

uses
  Vcl.Graphics;

type
  TSetupQrCode = class
  public
    class procedure Paint(const AText: string; const ABitmap: Vcl.Graphics.TBitmap; const AModule: Integer); static;
  end;

implementation

uses
  System.SysUtils, System.Types, ACBrDelphiZXingQRCode;

class procedure TSetupQrCode.Paint(const AText: string; const ABitmap: Vcl.Graphics.TBitmap; const AModule: Integer);
const
  Quiet = 2;
var
  Encoder: TDelphiZXingQRCode;
  Row, Column, Size: Integer;
begin
  Encoder := TDelphiZXingQRCode.Create;
  try
    // A URL do Setup é ASCII; ISO-8859-1 grava os bytes exatos, sem BOM/ECI.
    // (No ACBr, qrUTF8NoBOM mapeia para a opção que ADICIONA BOM.)
    Encoder.Encoding := qrISO88591;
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
          ABitmap.Canvas.FillRect(Rect(Column * AModule, Row * AModule,
            (Column + 1) * AModule, (Row + 1) * AModule));
  finally
    Encoder.Free;
  end;
end;

end.
