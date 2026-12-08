unit RhemAliceFood.Domain.Catalog.ImageRules;

// Regras das imagens de produto (3.2): somente PNG ou JPEG, identificados pelo
// conteúdo (assinatura e cabeçalho), no máximo 512 KiB e 4096x4096 pixels.
// O tipo informado pelo cliente precisa coincidir com o conteúdo real.

interface

uses
  System.SysUtils, RhemAliceFood.Domain.Core.Formats;

const
  MaxImageBytes = 524288;
  MaxImageSide = 4096;
  MaxImagesPerProduct = 5;

type
  TImageInfo = record
    MediaType: string;
    Width, Height: Integer;
  end;

function InspectImage(const ABytes: TBytes; const ADeclaredType: string): TImageInfo;

implementation

function Be16(const ABytes: TBytes; const AIndex: Integer): Integer;
begin
  Result := (ABytes[AIndex] shl 8) or ABytes[AIndex + 1];
end;

function Be32(const ABytes: TBytes; const AIndex: Integer): Int64;
begin
  Result := (Int64(ABytes[AIndex]) shl 24) or (ABytes[AIndex + 1] shl 16) or
    (ABytes[AIndex + 2] shl 8) or ABytes[AIndex + 3];
end;

function InspectPng(const ABytes: TBytes; out AInfo: TImageInfo): Boolean;
const Signature: array[0..7] of Byte = ($89, $50, $4E, $47, $0D, $0A, $1A, $0A);
var I: Integer; W, H: Int64;
begin
  Result := False;
  if Length(ABytes) < 33 then Exit;
  for I := 0 to 7 do
    if ABytes[I] <> Signature[I] then Exit;
  // Primeiro bloco obrigatório: IHDR com 13 bytes.
  if (Be32(ABytes, 8) <> 13) or (ABytes[12] <> Ord('I')) or (ABytes[13] <> Ord('H')) or
    (ABytes[14] <> Ord('D')) or (ABytes[15] <> Ord('R')) then Exit;
  W := Be32(ABytes, 16); H := Be32(ABytes, 20);
  if (W < 1) or (H < 1) or (W > MaxImageSide) or (H > MaxImageSide) then Exit;
  AInfo.MediaType := 'image/png'; AInfo.Width := W; AInfo.Height := H;
  Result := True;
end;

function InspectJpeg(const ABytes: TBytes; out AInfo: TImageInfo): Boolean;
var I, Len, Marker, W, H: Integer;
begin
  Result := False;
  if (Length(ABytes) < 4) or (ABytes[0] <> $FF) or (ABytes[1] <> $D8) then Exit;
  I := 2;
  while I + 3 < Length(ABytes) do
  begin
    if ABytes[I] <> $FF then Exit;
    Marker := ABytes[I + 1];
    if Marker = $FF then begin Inc(I); Continue; end;          // bytes de preenchimento
    if (Marker = $D9) or (Marker = $DA) then Exit;              // fim ou dados antes do SOF
    if (Marker >= $D0) and (Marker <= $D7) then begin Inc(I, 2); Continue; end;
    Len := Be16(ABytes, I + 2);
    if (Len < 2) or (I + 2 + Len > Length(ABytes)) then Exit;
    if (Marker in [$C0..$C3, $C5..$C7, $C9..$CB, $CD..$CF]) then
    begin
      if Len < 7 then Exit;
      H := Be16(ABytes, I + 5); W := Be16(ABytes, I + 7);
      if (W < 1) or (H < 1) or (W > MaxImageSide) or (H > MaxImageSide) then Exit;
      AInfo.MediaType := 'image/jpeg'; AInfo.Width := W; AInfo.Height := H;
      Exit(True);
    end;
    Inc(I, 2 + Len);
  end;
end;

function InspectImage(const ABytes: TBytes; const ADeclaredType: string): TImageInfo;
begin
  if (Length(ABytes) = 0) or (Length(ABytes) > MaxImageBytes) then
    raise EResourceValidation.Create('invalid_image_size');
  if not InspectPng(ABytes, Result) and not InspectJpeg(ABytes, Result) then
    raise EResourceValidation.Create('invalid_image_content');
  if Result.MediaType <> ADeclaredType then
    raise EResourceValidation.Create('image_type_mismatch');
end;

end.
