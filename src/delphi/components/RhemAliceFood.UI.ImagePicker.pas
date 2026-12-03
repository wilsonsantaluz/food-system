unit RhemAliceFood.UI.ImagePicker;

// TRhemImagePicker: seleção, pré-visualização, troca e remoção de imagem com
// placeholder, arrastar-e-soltar, validação de formato/tamanho e redimensionamento.
//
// O componente não envia nada: após validar e preparar o arquivo dispara
// OnImageSelected(bytes, tipo); a tela envia à API. Remoção dispara OnRemove.
// TRhemImageTools.PrepareFile é reutilizável e testável sem interface.

interface

uses
  System.Classes, System.SysUtils, System.Types, Winapi.Windows, Winapi.Messages, Winapi.ShellAPI,
  Vcl.Controls, Vcl.Graphics, Vcl.Dialogs, RhemAliceFood.UI.Theme, RhemAliceFood.UI.Controls, RhemAliceFood.UI.Dialog;

type
  EImagePrepare = class(Exception);

  TRhemPreparedImage = record
    Bytes: TBytes;
    MediaType: string;
    Width, Height: Integer;
    SourceBytes: Int64;
    Resized: Boolean;
  end;

  TRhemImageTools = class
  public
    // Formatos aceitos na seleção (WebP e BMP são convertidos para JPEG).
    class function IsSupportedFile(const AFileName: string): Boolean; static;
    // Lê, valida e, se preciso, reduz/recomprime para caber em AMaxBytes e AMaxSide.
    // Mantém PNG/JPEG originais quando já cabem. Levanta EImagePrepare com mensagem em português.
    class function PrepareFile(const AFileName: string; const AMaxBytes: Integer = 524288;
      const AMaxSide: Integer = 1600; const AMaxSourceBytes: Int64 = 20 * 1024 * 1024): TRhemPreparedImage; static;
    class function PrepareBytes(const ABytes: TBytes; const AMaxBytes: Integer = 524288;
      const AMaxSide: Integer = 1600): TRhemPreparedImage; static;
    class function DetectMediaType(const ABytes: TBytes): string; static;
  end;

  TRhemImageSelectedEvent = procedure(Sender: TObject; const AImage: TRhemPreparedImage) of object;
  TRhemMessageEvent = procedure(Sender: TObject; const AMessage: string) of object;

  TRhemImagePicker = class(TRhemCustomControl)
  private
    FImage: TWICImage;
    FPreview: TWICImage;
    FInfo: string;
    FBusy: string;
    FEmptyText, FFormatsText: string;
    FReadOnly: Boolean;
    FMaxBytes, FMaxSide: Integer;
    FHover: Integer;
    FDragOver: Boolean;
    FOnImageSelected: TRhemImageSelectedEvent;
    FOnRemove: TNotifyEvent;
    FOnValidationError: TRhemMessageEvent;
    procedure WMDropFiles(var Message: TWMDropFiles); message WM_DROPFILES;
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
    procedure WMSetFocus(var Message: TWMSetFocus); message WM_SETFOCUS;
    procedure WMKillFocus(var Message: TWMKillFocus); message WM_KILLFOCUS;
    procedure SetReadOnly(const Value: Boolean);
    procedure SetEmptyText(const Value: string);
    procedure SetFormatsText(const Value: string);
    procedure Layout(out APreview, AChange, ARemove, AFormats: TRect);
    procedure HandleFile(const AFileName: string);
    procedure ReportError(const AMessage: string);
  protected
    procedure CreateWnd; override;
    procedure DestroyWnd; override;
    procedure Paint; override;
    procedure Resize; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure LoadFromBytes(const ABytes: TBytes; const AInfo: string = '');
    procedure ClearImage(const AInfo: string = '');
    procedure SetBusy(const AMessage: string);
    // Abre o diálogo de seleção de arquivo (também por clique, Enter ou Espaço).
    procedure Choose;
    function HasImage: Boolean;
  published
    property EmptyText: string read FEmptyText write SetEmptyText;
    property FormatsText: string read FFormatsText write SetFormatsText;
    property ReadOnly: Boolean read FReadOnly write SetReadOnly default False;
    property MaxBytes: Integer read FMaxBytes write FMaxBytes default 524288;
    property MaxSide: Integer read FMaxSide write FMaxSide default 1600;
    property Align;
    property AlignWithMargins;
    property Anchors;
    property Constraints;
    property Enabled;
    property Hint;
    property Margins;
    property ShowHint;
    property TabOrder;
    property TabStop default True;
    property Visible;
    property OnImageSelected: TRhemImageSelectedEvent read FOnImageSelected write FOnImageSelected;
    property OnRemove: TNotifyEvent read FOnRemove write FOnRemove;
    property OnValidationError: TRhemMessageEvent read FOnValidationError write FOnValidationError;
  end;

implementation

uses
  System.Math, System.IOUtils, System.UITypes, Vcl.Imaging.jpeg, Vcl.Forms;

{ TRhemImageTools }

class function TRhemImageTools.IsSupportedFile(const AFileName: string): Boolean;
var Ext: string;
begin
  Ext := LowerCase(ExtractFileExt(AFileName));
  Result := (Ext = '.jpg') or (Ext = '.jpeg') or (Ext = '.png') or (Ext = '.webp') or (Ext = '.bmp');
end;

class function TRhemImageTools.DetectMediaType(const ABytes: TBytes): string;
begin
  Result := '';
  if (Length(ABytes) >= 8) and (ABytes[0] = $89) and (ABytes[1] = $50) and (ABytes[2] = $4E) and (ABytes[3] = $47) then
    Result := 'image/png'
  else if (Length(ABytes) >= 3) and (ABytes[0] = $FF) and (ABytes[1] = $D8) and (ABytes[2] = $FF) then
    Result := 'image/jpeg';
end;

function EncodeJpeg(const ASource: TGraphic; const AWidth, AHeight: Integer; const AQuality: Integer): TBytes;
var Flat: TBitmap; Jpeg: TJPEGImage; Stream: TBytesStream; Scaled: TWICImage;
begin
  Flat := TBitmap.Create;
  Jpeg := TJPEGImage.Create;
  Stream := TBytesStream.Create;
  Scaled := nil;
  try
    Flat.PixelFormat := pf24bit;
    Flat.SetSize(AWidth, AHeight);
    Flat.Canvas.Brush.Color := clWhite; // transparência vira fundo branco
    Flat.Canvas.FillRect(Rect(0, 0, AWidth, AHeight));
    if (ASource is TWICImage) and ((ASource.Width <> AWidth) or (ASource.Height <> AHeight)) then
    begin
      Scaled := TWICImage(ASource).CreateScaledCopy(AWidth, AHeight, wipmHighQualityCubic);
      Flat.Canvas.Draw(0, 0, Scaled);
    end
    else Flat.Canvas.StretchDraw(Rect(0, 0, AWidth, AHeight), ASource);
    Jpeg.CompressionQuality := AQuality;
    Jpeg.Assign(Flat);
    Jpeg.Compress;
    Jpeg.SaveToStream(Stream);
    Result := Copy(Stream.Bytes, 0, Stream.Size);
  finally
    Scaled.Free;
    Stream.Free;
    Jpeg.Free;
    Flat.Free;
  end;
end;

class function TRhemImageTools.PrepareBytes(const ABytes: TBytes; const AMaxBytes, AMaxSide: Integer): TRhemPreparedImage;
var Image: TWICImage; Stream: TBytesStream; W, H, Quality: Integer; Scale: Double;
begin
  Result := Default(TRhemPreparedImage);
  Result.SourceBytes := Length(ABytes);
  if Length(ABytes) = 0 then raise EImagePrepare.Create('O arquivo está vazio.');
  Image := TWICImage.Create;
  Stream := TBytesStream.Create(ABytes);
  try
    try
      Image.LoadFromStream(Stream);
    except
      on E: Exception do
        raise EImagePrepare.Create('Não foi possível ler a imagem. Use um arquivo JPG, PNG ou WebP válido.');
    end;
    if (Image.Width < 1) or (Image.Height < 1) then
      raise EImagePrepare.Create('A imagem não tem dimensões válidas.');
    W := Image.Width; H := Image.Height;
    Result.MediaType := DetectMediaType(ABytes);
    // PNG/JPEG que já cabem nos limites seguem sem recompressão (preserva transparência).
    if (Result.MediaType <> '') and (Length(ABytes) <= AMaxBytes) and (W <= AMaxSide) and (H <= AMaxSide) then
    begin
      Result.Bytes := Copy(ABytes);
      Result.Width := W; Result.Height := H;
      Exit;
    end;
    Scale := Min(1.0, AMaxSide / Max(W, H));
    Quality := 85;
    repeat
      W := Max(1, Round(Image.Width * Scale));
      H := Max(1, Round(Image.Height * Scale));
      Result.Bytes := EncodeJpeg(Image, W, H, Quality);
      if Length(Result.Bytes) <= AMaxBytes then Break;
      if Quality > 70 then Dec(Quality, 10) else Scale := Scale * 0.8;
    until (W < 64) or (H < 64);
    if Length(Result.Bytes) > AMaxBytes then
      raise EImagePrepare.Create('Não foi possível reduzir a imagem ao limite permitido.');
    Result.MediaType := 'image/jpeg';
    Result.Width := W; Result.Height := H;
    Result.Resized := True;
  finally
    Stream.Free;
    Image.Free;
  end;
end;

class function TRhemImageTools.PrepareFile(const AFileName: string; const AMaxBytes, AMaxSide: Integer;
  const AMaxSourceBytes: Int64): TRhemPreparedImage;
var Size: Int64;
begin
  if not IsSupportedFile(AFileName) then
    raise EImagePrepare.Create('Formato não suportado. Use JPG, PNG ou WebP.');
  if not TFile.Exists(AFileName) then raise EImagePrepare.Create('Arquivo não encontrado.');
  Size := TFile.GetSize(AFileName);
  if Size > AMaxSourceBytes then
    raise EImagePrepare.CreateFmt('O arquivo tem %d MB; o limite para seleção é %d MB.',
      [Size div (1024 * 1024), AMaxSourceBytes div (1024 * 1024)]);
  Result := PrepareBytes(TFile.ReadAllBytes(AFileName), AMaxBytes, AMaxSide);
  Result.SourceBytes := Size;
end;

{ TRhemImagePicker }

constructor TRhemImagePicker.Create(AOwner: TComponent);
begin
  inherited;
  ControlStyle := ControlStyle + [csCaptureMouse];
  TabStop := True;
  Width := 280; Height := 300;
  FMaxBytes := 524288;
  FMaxSide := 1600;
  FHover := -1;
  FEmptyText := 'Arraste uma imagem ou clique para selecionar';
  FFormatsText := 'JPG, PNG ou WebP · grandes são reduzidas.';
end;

destructor TRhemImagePicker.Destroy;
begin
  FPreview.Free;
  FImage.Free;
  inherited;
end;

procedure TRhemImagePicker.CreateWnd;
begin
  inherited;
  if not (csDesigning in ComponentState) then DragAcceptFiles(Handle, True);
end;

procedure TRhemImagePicker.DestroyWnd;
begin
  if not (csDesigning in ComponentState) and HandleAllocated then DragAcceptFiles(Handle, False);
  inherited;
end;

function TRhemImagePicker.HasImage: Boolean;
begin
  Result := (FImage <> nil) and not FImage.Empty;
end;

procedure TRhemImagePicker.Layout(out APreview, AChange, ARemove, AFormats: TRect);
var Bottom, ButtonH: Integer;
begin
  ButtonH := S(TRhemMetrics.ControlHeightSmall + 2);
  AFormats := Rect(0, Height - S(36), Width, Height);
  if FReadOnly then
  begin
    AChange := Rect(0, 0, 0, 0); ARemove := AChange;
    Bottom := AFormats.Top - S(4);
  end
  else
  begin
    // "Alterar" ocupa a linha; "Remover" é um botão só com ícone à direita (dica no Hint).
    AChange := Rect(0, AFormats.Top - S(4) - ButtonH, Width, AFormats.Top - S(4));
    ARemove := Rect(0, 0, 0, 0);
    if HasImage then
    begin
      ARemove := Rect(Width - ButtonH, AChange.Top, Width, AChange.Bottom);
      AChange.Right := ARemove.Left - S(8);
    end;
    Bottom := AChange.Top - S(10);
  end;
  APreview := Rect(0, 0, Width, Max(S(60), Bottom));
end;

procedure TRhemImagePicker.Paint;
var
  T: TRhemTokens; Preview, Change, Remove, Formats, Target, IconR: TRect; Back: TColor;
  Scale: Double; W, H: Integer; Rgn: HRGN;
  procedure DrawButton(const R: TRect; const AIcon, ACaption: string; const AIndex: Integer; const ADanger: Boolean);
  var Fill, Border, Fore: TColor; X, TextW: Integer;
  begin
    if R.IsEmpty then Exit;
    if ADanger then
    begin
      Fill := Back; Border := T.Border; Fore := T.Danger;
      if FHover = AIndex then Fill := T.DangerSoft;
    end
    else
    begin
      Fill := T.Surface; Border := T.Border; Fore := T.Text;
      if FHover = AIndex then Fill := T.SurfaceHover;
    end;
    if not Enabled then Fore := T.TextDisabled;
    RhemFillRoundRect(Canvas, R, S(TRhemMetrics.Radius), Fill, Border);
    if ACaption = '' then
    begin
      TRhemIcons.Draw(Canvas, AIcon, R, S(TRhemMetrics.IconSizeSmall), Fore);
      Exit;
    end;
    SetFont(TRhemMetrics.FontSize, Fore, [fsBold]);
    TextW := Canvas.TextWidth(ACaption) + S(TRhemMetrics.IconSizeSmall) + S(8);
    X := R.Left + (R.Width - TextW) div 2;
    TRhemIcons.Draw(Canvas, AIcon, Rect(X, R.Top, X + S(TRhemMetrics.IconSizeSmall), R.Bottom),
      S(TRhemMetrics.IconSizeSmall), Fore);
    RhemDrawText(Canvas, ACaption, Rect(X + S(TRhemMetrics.IconSizeSmall) + S(8), R.Top, R.Right, R.Bottom));
  end;
begin
  T := Tokens;
  Back := RhemParentSurface(Self);
  Canvas.Brush.Color := Back;
  Canvas.FillRect(ClientRect);
  Layout(Preview, Change, Remove, Formats);
  if HasImage then
  begin
    // "cover": preenche a área mantendo a proporção, recortando o excedente.
    Scale := Max(Preview.Width / FImage.Width, Preview.Height / FImage.Height);
    W := Max(1, Round(FImage.Width * Scale)); H := Max(1, Round(FImage.Height * Scale));
    if (FPreview = nil) or (FPreview.Width <> W) or (FPreview.Height <> H) then
    begin
      FreeAndNil(FPreview);
      FPreview := FImage.CreateScaledCopy(W, H, wipmHighQualityCubic);
    end;
    Target := Rect(Preview.Left + (Preview.Width - W) div 2, Preview.Top + (Preview.Height - H) div 2, 0, 0);
    Rgn := CreateRoundRectRgn(Preview.Left, Preview.Top, Preview.Right + 1, Preview.Bottom + 1,
      S(TRhemMetrics.RadiusLarge) * 2, S(TRhemMetrics.RadiusLarge) * 2);
    try
      SelectClipRgn(Canvas.Handle, Rgn);
      Canvas.Draw(Target.Left, Target.Top, FPreview);
      SelectClipRgn(Canvas.Handle, 0);
    finally
      DeleteObject(Rgn);
    end;
    RhemFillRoundRect(Canvas, Preview, S(TRhemMetrics.RadiusLarge), clNone, T.Border);
  end
  else
  begin
    if FDragOver or (FHover = 0) then
      RhemFillRoundRect(Canvas, Preview, S(TRhemMetrics.RadiusLarge), T.AccentSoft, T.Accent, 1.5)
    else
      RhemFillRoundRect(Canvas, Preview, S(TRhemMetrics.RadiusLarge), T.SurfaceElevated, T.BorderStrong, 1);
    if Preview.Height >= S(130) then
      IconR := Rect(Preview.CenterPoint.X - S(26), Preview.CenterPoint.Y - S(40), Preview.CenterPoint.X + S(26),
        Preview.CenterPoint.Y + S(12))
    else
      IconR := Rect(Preview.CenterPoint.X - S(20), Preview.CenterPoint.Y - S(20), Preview.CenterPoint.X + S(20),
        Preview.CenterPoint.Y + S(20));
    RhemFillRoundRect(Canvas, IconR, S(26), RhemBlend(T.SurfaceElevated, T.Accent, 0.14), clNone);
    TRhemIcons.Draw(Canvas, 'image', IconR, S(24), T.Accent);
    if Preview.Height >= S(130) then
    begin
      SetFont(TRhemMetrics.FontSize, T.TextMuted);
      RhemDrawText(Canvas, FEmptyText, Rect(Preview.Left + S(16), IconR.Bottom + S(8), Preview.Right - S(16),
        IconR.Bottom + S(48)), taCenter, True);
    end;
  end;
  if FBusy <> '' then
  begin
    IconR := Rect(Preview.Left + S(12), Preview.Bottom - S(40), Preview.Right - S(12), Preview.Bottom - S(12));
    RhemFillRoundRect(Canvas, IconR, S(14), T.SurfaceElevated, T.Border);
    SetFont(TRhemMetrics.FontSizeSmall, T.Accent, [fsBold]);
    RhemDrawText(Canvas, FBusy, IconR, taCenter);
  end;
  if ShowFocusCue then
    RhemFillRoundRect(Canvas, Rect(Preview.Left + 1, Preview.Top + 1, Preview.Right - 1, Preview.Bottom - 1),
      S(TRhemMetrics.RadiusLarge), clNone, T.FocusRing, 2);
  if HasImage then DrawButton(Change, 'upload', 'Alterar imagem', 1, False)
  else DrawButton(Change, 'upload', 'Selecionar imagem', 1, False);
  DrawButton(Remove, 'trash', '', 2, True);
  SetFont(TRhemMetrics.FontSizeSmall, T.TextMuted);
  if FInfo <> '' then RhemDrawText(Canvas, FInfo + sLineBreak + FFormatsText, Formats, taLeftJustify, True)
  else RhemDrawText(Canvas, FFormatsText, Formats, taLeftJustify, True);
end;

procedure TRhemImagePicker.Resize;
begin
  inherited;
  FreeAndNil(FPreview);
end;

procedure TRhemImagePicker.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var Preview, Change, Remove, Formats: TRect; P: TPoint;
begin
  inherited;
  if (Button <> mbLeft) or not Enabled then Exit;
  if TabStop and CanFocus then SetFocus;
  Layout(Preview, Change, Remove, Formats);
  P := Point(X, Y);
  if FReadOnly or (FBusy <> '') then Exit;
  if Change.Contains(P) or (not HasImage and Preview.Contains(P)) then Choose
  else if Remove.Contains(P) and HasImage then
  begin
    if TRhemDialog.Confirm('Remover imagem', 'Remover a imagem do produto?', rdkWarning, 'Remover', 'Cancelar') then
      if Assigned(FOnRemove) then FOnRemove(Self);
  end;
end;

procedure TRhemImagePicker.MouseMove(Shift: TShiftState; X, Y: Integer);
var Preview, Change, Remove, Formats: TRect; P: TPoint; Hover: Integer;
begin
  inherited;
  Layout(Preview, Change, Remove, Formats);
  P := Point(X, Y);
  Hover := -1;
  if not FReadOnly then
    if Change.Contains(P) then Hover := 1
    else if Remove.Contains(P) and HasImage then Hover := 2
    else if Preview.Contains(P) and not HasImage then Hover := 0;
  if Hover >= 0 then Cursor := crHandPoint else Cursor := crDefault;
  if Hover = 2 then Hint := 'Remover imagem' else if Hover = 1 then Hint := 'Selecionar ou substituir a imagem (JPG, PNG ou WebP)'
  else Hint := '';
  ShowHint := Hint <> '';
  if Hover <> FHover then
  begin
    FHover := Hover; Invalidate;
    Application.CancelHint;
  end;
end;

procedure TRhemImagePicker.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  FHover := -1; Invalidate;
end;

procedure TRhemImagePicker.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited;
  if FReadOnly or (FBusy <> '') then Exit;
  if (Key = VK_RETURN) or (Key = VK_SPACE) then
  begin
    Key := 0; Choose;
  end
  else if (Key = VK_DELETE) and HasImage and Assigned(FOnRemove) then
  begin
    Key := 0;
    if TRhemDialog.Confirm('Remover imagem', 'Remover a imagem do produto?', rdkWarning, 'Remover', 'Cancelar') then FOnRemove(Self);
  end;
end;

procedure TRhemImagePicker.WMSetFocus(var Message: TWMSetFocus);
begin
  inherited; Invalidate;
end;

procedure TRhemImagePicker.WMKillFocus(var Message: TWMKillFocus);
begin
  inherited; Invalidate;
end;

procedure TRhemImagePicker.WMDropFiles(var Message: TWMDropFiles);
var Buffer: array[0..MAX_PATH] of Char; Count: Integer;
begin
  try
    Count := DragQueryFile(Message.Drop, $FFFFFFFF, nil, 0);
    if (Count > 0) and not FReadOnly and Enabled and (FBusy = '') then
    begin
      DragQueryFile(Message.Drop, 0, Buffer, Length(Buffer));
      if Count > 1 then ReportError('Solte apenas uma imagem por vez.')
      else HandleFile(Buffer);
    end;
  finally
    DragFinish(Message.Drop);
  end;
  Message.Result := 0;
end;

procedure TRhemImagePicker.Choose;
var Dialog: TOpenDialog;
begin
  if FReadOnly or (FBusy <> '') or not Enabled then Exit;
  Dialog := TOpenDialog.Create(nil);
  try
    Dialog.Title := 'Selecionar imagem';
    Dialog.Filter := 'Imagens (*.jpg;*.jpeg;*.png;*.webp)|*.jpg;*.jpeg;*.png;*.webp|Todos os arquivos|*.*';
    Dialog.Options := Dialog.Options + [ofFileMustExist, ofPathMustExist];
    if Dialog.Execute then HandleFile(Dialog.FileName);
  finally
    Dialog.Free;
  end;
end;

procedure TRhemImagePicker.HandleFile(const AFileName: string);
var Prepared: TRhemPreparedImage;
begin
  try
    Prepared := TRhemImageTools.PrepareFile(AFileName, FMaxBytes, FMaxSide);
  except
    on E: EImagePrepare do
    begin
      ReportError(E.Message);
      Exit;
    end;
  end;
  if Assigned(FOnImageSelected) then FOnImageSelected(Self, Prepared);
end;

procedure TRhemImagePicker.ReportError(const AMessage: string);
begin
  if Assigned(FOnValidationError) then FOnValidationError(Self, AMessage)
  else TRhemDialog.Warning('Imagem', AMessage);
end;

procedure TRhemImagePicker.LoadFromBytes(const ABytes: TBytes; const AInfo: string);
var Stream: TBytesStream; Image: TWICImage;
begin
  Image := TWICImage.Create;
  Stream := TBytesStream.Create(ABytes);
  try
    Image.LoadFromStream(Stream);
  except
    Image.Free;
    Stream.Free;
    raise;
  end;
  Stream.Free;
  FreeAndNil(FPreview);
  FImage.Free;
  FImage := Image;
  FInfo := AInfo;
  FBusy := '';
  Invalidate;
end;

procedure TRhemImagePicker.ClearImage(const AInfo: string);
begin
  FreeAndNil(FPreview);
  FreeAndNil(FImage);
  FInfo := AInfo;
  FBusy := '';
  Invalidate;
end;

procedure TRhemImagePicker.SetBusy(const AMessage: string);
begin
  FBusy := AMessage;
  Invalidate;
end;

procedure TRhemImagePicker.SetEmptyText(const Value: string);
begin
  FEmptyText := Value; Invalidate;
end;

procedure TRhemImagePicker.SetFormatsText(const Value: string);
begin
  FFormatsText := Value; Invalidate;
end;

procedure TRhemImagePicker.SetReadOnly(const Value: Boolean);
begin
  FReadOnly := Value; Invalidate;
end;

end.
