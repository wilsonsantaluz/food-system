unit FoodSystem.Desktop.Components;

interface

uses
  System.Classes, System.Types, Winapi.Messages, Vcl.Controls, Vcl.ExtCtrls, Vcl.StdCtrls,
  Vcl.Graphics, FoodSystem.Desktop.Theme;

type
  TSurfacePanel = class(TPanel)
  public
    constructor Create(AOwner: TComponent); override;
    procedure RefreshTheme;
  end;

  TNavigationButton = class(TCustomControl)
  private
    FSelected, FHover: Boolean;
    procedure SetSelected(const AValue: Boolean);
    procedure MouseEnter(var Message: TMessage); message CM_MOUSEENTER;
    procedure MouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
    procedure ButtonClick(var Message: TMessage); message BM_CLICK;
  protected
    procedure Paint; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure DoEnter; override;
    procedure DoExit; override;
  public
    constructor Create(AOwner: TComponent); override;
    property Selected: Boolean read FSelected write SetSelected;
  published
    property Caption;
    property Font;
    property OnClick;
  end;

  TIndicatorCard = class(TCustomControl)
  private
    FTitle, FValue, FDetail: string;
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure SetContent(const ATitle, AValue, ADetail: string);
  end;

  TTableMap = class(TCustomControl)
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
  end;

  TDemoChart = class(TCustomControl)
  protected
    procedure Paint; override;
  public
    constructor Create(AOwner: TComponent); override;
  end;

  TFilterBar = class(TSurfacePanel)
  public
    Search: TEdit;
    CountLabel: TLabel;
    constructor Create(AOwner: TComponent); override;
  end;

function AddLabel(AOwner: TComponent; AParent: TWinControl;
  const AText: string; const X, Y, ASize: Integer): TLabel;

implementation

uses
  System.SysUtils, System.Math, Winapi.Windows, Vcl.Themes;

function AddLabel(AOwner: TComponent; AParent: TWinControl;
  const AText: string; const X, Y, ASize: Integer): TLabel;
begin
  Result := TLabel.Create(AOwner);
  Result.Parent := AParent;
  Result.Caption := AText;
  Result.SetBounds(X, Y, 100, 24);
  Result.Font.Size := ASize;
  Result.Font.Color := TUiPalette.Current.Text;
  Result.StyleElements := [];
end;

constructor TSurfacePanel.Create(AOwner: TComponent);
begin
  inherited;
  BevelOuter := bvNone;
  ParentBackground := False;
  StyleElements := [seFont];
  RefreshTheme;
end;

procedure TSurfacePanel.RefreshTheme;
begin
  Color := TUiPalette.Current.Surface;
  Font.Color := TUiPalette.Current.Text;
  Invalidate;
end;

constructor TNavigationButton.Create(AOwner: TComponent);
begin
  inherited;
  ControlStyle := ControlStyle + [csClickEvents, csCaptureMouse, csOpaque];
  TabStop := True;
  StyleElements := [];
  Cursor := crHandPoint;
  Height := 48;
  Align := alTop;
  AlignWithMargins := True;
  Margins.SetBounds(12, 4, 12, 4);
  ShowHint := True;
end;

procedure TNavigationButton.SetSelected(const AValue: Boolean);
begin
  FSelected := AValue; Invalidate;
end;

procedure TNavigationButton.MouseEnter(var Message: TMessage);
begin
  inherited; FHover := True; Invalidate;
end;

procedure TNavigationButton.MouseLeave(var Message: TMessage);
begin
  inherited; FHover := False; Invalidate;
end;

procedure TNavigationButton.ButtonClick(var Message: TMessage);
begin
  Click;
end;

procedure TNavigationButton.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited;
  if (Key = VK_RETURN) or (Key = VK_SPACE) then
  begin
    Click; Key := 0;
  end;
end;

procedure TNavigationButton.DoEnter;
begin inherited; Invalidate; end;

procedure TNavigationButton.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  if CanFocus then SetFocus;
  inherited;
end;

procedure TNavigationButton.DoExit;
begin inherited; Invalidate; end;

procedure TNavigationButton.Paint;
var P: TUiPalette; R: TRect;
begin
  P := TUiPalette.Current;
  Canvas.Brush.Color := P.Sidebar; Canvas.FillRect(ClientRect);
  if FSelected then Canvas.Brush.Color := P.Primary
  else if FHover or Focused then Canvas.Brush.Color := P.SidebarHover;
  Canvas.Pen.Style := psClear;
  Canvas.RoundRect(0, 0, Width, Height, 10, 10);
  Canvas.Pen.Style := psSolid;
  Canvas.Brush.Style := bsClear;
  Canvas.Font.Assign(Font);
  Canvas.Font.Color := P.SidebarText;
  if FSelected then Canvas.Font.Color := P.PrimaryText;
  R := ClientRect; InflateRect(R, -12, -2);
  DrawText(Canvas.Handle, PChar(Caption), -1, R, DT_LEFT or DT_VCENTER or DT_SINGLELINE or DT_END_ELLIPSIS);
  if Focused then begin R := ClientRect; InflateRect(R, -3, -3); Canvas.DrawFocusRect(R); end;
  Canvas.Brush.Style := bsSolid;
end;

constructor TIndicatorCard.Create(AOwner: TComponent);
begin
  inherited;
  Height := 112;
  Width := 220;
  Font.Name := 'Segoe UI';
end;

procedure TIndicatorCard.SetContent(const ATitle, AValue, ADetail: string);
begin
  FTitle := ATitle; FValue := AValue; FDetail := ADetail;
  // Exposes the same information to native accessibility clients.
  Caption := ATitle + ': ' + AValue + '. ' + ADetail;
  Invalidate;
end;

procedure TIndicatorCard.Paint;
var
  P: TUiPalette;
  R: TRect;
  S: Integer;
begin
  P := TUiPalette.Current;
  S := MulDiv(16, CurrentPPI, 96);
  Canvas.Brush.Color := P.Background;
  Canvas.FillRect(ClientRect);
  Canvas.Brush.Color := P.Surface;
  Canvas.Pen.Color := P.Border;
  Canvas.RoundRect(0, 0, Width, Height, S, S);
  Canvas.Font.Assign(Font);
  Canvas.Font.Color := P.Muted;
  Canvas.Font.Size := 10;
  R := Rect(S, S, Width - S, S * 3);
  DrawText(Canvas.Handle, PChar(FTitle), -1, R, DT_LEFT or DT_SINGLELINE or DT_END_ELLIPSIS);
  Canvas.Font.Size := 22;
  Canvas.Font.Color := P.Text;
  R := Rect(S, S * 3, Width - S, S * 6);
  DrawText(Canvas.Handle, PChar(FValue), -1, R, DT_LEFT or DT_SINGLELINE or DT_END_ELLIPSIS);
  Canvas.Font.Size := 9;
  Canvas.Font.Color := P.Muted;
  R := Rect(S, Height - S * 2, Width - S, Height - S div 2);
  DrawText(Canvas.Handle, PChar(FDetail), -1, R, DT_LEFT or DT_SINGLELINE or DT_END_ELLIPSIS);
end;

constructor TTableMap.Create(AOwner: TComponent);
begin
  inherited;
  Height := 210;
  Caption := 'Mapa demonstrativo: 15 mesas ficticias. Estados ilustrativos sem operações.';
  Hint := Caption; ShowHint := True;
end;

procedure TTableMap.Paint;
const
  Labels: array[0..2] of string = ('Livre', 'Em uso', 'Reserva');
var
  P: TUiPalette;
  I, Columns, CellWidth, CellHeight, Gap, X, Y: Integer;
  R: TRect;
  Text: string;
begin
  P := TUiPalette.Current;
  Gap := MulDiv(8, CurrentPPI, 96);
  Columns := Max(1, Min(5, Width div MulDiv(130, CurrentPPI, 96)));
  CellWidth := Width div Columns;
  CellHeight := MulDiv(68, CurrentPPI, 96);
  Canvas.Brush.Color := P.Surface;
  Canvas.FillRect(ClientRect);
  for I := 0 to 14 do
  begin
    X := (I mod Columns) * CellWidth; Y := (I div Columns) * CellHeight;
    R := Rect(X + Gap div 2, Y + Gap div 2, X + CellWidth - Gap div 2, Y + CellHeight - Gap div 2);
    Canvas.Brush.Color := P.Background;
    case I mod 3 of
      0: Canvas.Pen.Color := P.Success;
      1: Canvas.Pen.Color := P.Warning;
      2: Canvas.Pen.Color := P.Muted;
    end;
    Canvas.RoundRect(R.Left, R.Top, R.Right, R.Bottom, Gap, Gap);
    Canvas.Font.Name := 'Segoe UI'; Canvas.Font.Size := 10;
    Canvas.Font.Color := P.Text;
    Text := Format('Mesa %.2d  |  %s', [I + 1, Labels[I mod 3]]);
    DrawText(Canvas.Handle, PChar(Text), -1, R, DT_CENTER or DT_VCENTER or DT_SINGLELINE);
  end;
end;

constructor TDemoChart.Create(AOwner: TComponent);
begin
  inherited;
  Height := 170;
  Caption := 'Serie ficticia de segunda a domingo: 30, 46, 36, 68, 92, 78, 105. Sem unidade operacional.';
  Hint := Caption; ShowHint := True;
end;

procedure TDemoChart.Paint;
const
  Values: array[0..6] of Integer = (30, 46, 36, 68, 92, 78, 105);
  Days: array[0..6] of string = ('Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom');
var
  P: TUiPalette;
  I, Slot, BarHeight, Baseline: Integer;
  R: TRect;
begin
  P := TUiPalette.Current;
  Canvas.Brush.Color := P.Surface; Canvas.FillRect(ClientRect);
  Slot := Width div 7; Baseline := Height - MulDiv(28, CurrentPPI, 96);
  Canvas.Pen.Color := P.Border;
  for I := 1 to 3 do
  begin
    Canvas.MoveTo(12, Baseline * I div 4); Canvas.LineTo(Width - 12, Baseline * I div 4);
  end;
  Canvas.Font.Name := 'Segoe UI'; Canvas.Font.Size := 10;
  for I := 0 to 6 do
  begin
    BarHeight := Values[I] * (Baseline - 12) div 110;
    Canvas.Pen.Color := P.Primary; Canvas.Brush.Color := P.Primary;
    Canvas.RoundRect(I * Slot + Slot div 4, Baseline - BarHeight,
      (I + 1) * Slot - Slot div 4, Baseline, 10, 10);
    Canvas.Brush.Style := bsClear; Canvas.Font.Color := P.Muted;
    R := Rect(I * Slot, Baseline + 5, (I + 1) * Slot, Height);
    DrawText(Canvas.Handle, PChar(Days[I]), -1, R, DT_CENTER or DT_SINGLELINE);
    Canvas.Brush.Style := bsSolid;
  end;
end;

constructor TFilterBar.Create(AOwner: TComponent);
var
  SearchLabel: TLabel;
begin
  inherited;
  Height := 94;
  Search := TEdit.Create(Self); Search.Parent := Self;
  Search.Name := 'DemoFilter';
  Search.Text := '';
  Search.SetBounds(16, 36, 320, 32);
  Search.TextHint := 'Digite para filtrar exemplos';
  SearchLabel := AddLabel(Self, Self, 'Filtrar exemplos fictícios', 16, 8, 10);
  SearchLabel.FocusControl := Search;
  CountLabel := AddLabel(Self, Self, '', 352, 44, 10);
end;

end.
