unit FoodSystem.Desktop.Pages;

interface

uses
  System.Classes, Vcl.Controls, Vcl.Forms, Vcl.ExtCtrls, Vcl.StdCtrls,
  Vcl.ComCtrls, FoodSystem.Desktop.Components;

type
  TPageFrame = class(TFrame)
  private
    FHeading, FNotice: TLabel;
  public
    Body: TScrollBox;
    constructor Create(AOwner: TComponent); override;
    procedure SetHeading(const ATitle, ADescription: string);
    procedure RefreshTheme;
  end;

  TDashboardFrame = class(TPageFrame)
  private
    FCards: array[0..3] of TIndicatorCard;
    FContent, FChartPanel, FMapPanel: TSurfacePanel;
    FChart: TDemoChart;
    FMap: TTableMap;
    FChartTitle, FMapTitle: TLabel;
    procedure LayoutContent(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
  end;

  TListingItem = record
    Code, Description, Detail: string;
    class function New(const ACode, ADescription, ADetail: string): TListingItem; static;
  end;

  TListingFrame = class(TPageFrame)
  private
    FItems: TArray<TListingItem>;
    FEmpty: TLabel;
    procedure FilterChanged(Sender: TObject);
  public
    Filter: TFilterBar;
    List: TListView;
    constructor Create(AOwner: TComponent); override;
    procedure SetItems(const AItems: array of TListingItem);
  end;

  TRecordFormFrame = class(TPageFrame)
  private
    FPanel: TSurfacePanel;
    FFields: TArray<TEdit>;
    FNextTop: Integer;
    procedure ClearPreview(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    function AddTextField(const ACaption: string): TEdit;
  end;

procedure RefreshVisualTree(const AControl: TControl);

implementation

{$R *.dfm}

uses
  System.SysUtils, System.StrUtils, System.Math, Vcl.Graphics, Winapi.Windows,
  FoodSystem.Desktop.Theme;

procedure RefreshVisualTree(const AControl: TControl);
var
  I: Integer;
  P: TUiPalette;
begin
  P := TUiPalette.Current;
  if AControl is TSurfacePanel then TSurfacePanel(AControl).RefreshTheme;
  if AControl is TLabel then TLabel(AControl).Font.Color := P.Text;
  if AControl is TListView then
  begin
    TListView(AControl).Color := P.Surface;
    TListView(AControl).Font.Color := P.Text;
  end;
  if AControl is TWinControl then
    for I := 0 to TWinControl(AControl).ControlCount - 1 do
      RefreshVisualTree(TWinControl(AControl).Controls[I]);
  AControl.Invalidate;
end;

constructor TPageFrame.Create(AOwner: TComponent);
var
  Header: TSurfacePanel;
begin
  inherited;
  Name := ''; // Multiple frame instances share this streamed base resource.
  Align := alClient;
  Font.Name := 'Segoe UI'; Font.Size := 10;
  Header := TSurfacePanel.Create(Self); Header.Parent := Self;
  Header.Align := alTop; Header.Height := 106;
  FHeading := AddLabel(Self, Header, '', 24, 14, 20);
  FHeading.Font.Style := [fsBold];
  FNotice := AddLabel(Self, Header, '', 24, 54, 10);
  FNotice.AutoSize := False; FNotice.WordWrap := True;
  FNotice.SetBounds(24, 54, 700, 46);
  FNotice.Anchors := [akLeft, akTop, akRight];
  Body := TScrollBox.Create(Self); Body.Parent := Self;
  Body.Align := alClient; Body.BorderStyle := bsNone;
  Body.HorzScrollBar.Visible := False;
  Body.VertScrollBar.Tracking := True;
  Body.ParentBackground := False;
  Body.StyleElements := [seBorder];
  RefreshTheme;
end;

procedure TPageFrame.SetHeading(const ATitle, ADescription: string);
begin
  FHeading.Caption := ATitle;
  FNotice.Caption := ADescription;
end;

procedure TPageFrame.RefreshTheme;
begin
  RefreshVisualTree(Self);
  Body.Color := TUiPalette.Current.Background;
  FNotice.Font.Color := TUiPalette.Current.Muted;
end;

constructor TDashboardFrame.Create(AOwner: TComponent);
var
  I: Integer;
begin
  inherited;
  SetHeading('Visão geral', 'DEMONSTRAÇÃO - Todos os valores e mesas são fictícios. Sem operações ou dados comerciais persistidos.');
  FContent := TSurfacePanel.Create(Self); FContent.Parent := Body;
  FContent.Align := alTop; FContent.Height := 770;
  for I := 0 to 3 do
  begin
    FCards[I] := TIndicatorCard.Create(Self); FCards[I].Parent := FContent;
  end;
  FCards[0].SetContent('Vendas ilustrativas', 'R$ 8.450', 'Valor fictício - sem vendas realizadas');
  FCards[1].SetContent('Mesas ilustrativas', '5 / 15', 'Mapa de demonstração, sem ocupacao real');
  FCards[2].SetContent('Pedidos ilustrativos', '32', 'Numero fictício - nenhum pedido criado');
  FCards[3].SetContent('Ticket ilustrativo', 'R$ 112,50', 'Valor fictício - sem calculo operacional');
  FChartPanel := TSurfacePanel.Create(Self); FChartPanel.Parent := FContent;
  FChartTitle := AddLabel(Self, FChartPanel, 'Movimento ilustrativo - série fictícia, sem unidade operacional', 16, 12, 11);
  FChartTitle.AutoSize := False; FChartTitle.WordWrap := True;
  FChart := TDemoChart.Create(Self); FChart.Parent := FChartPanel;
  FMapPanel := TSurfacePanel.Create(Self); FMapPanel.Parent := FContent;
  FMapTitle := AddLabel(Self, FMapPanel, 'Mapa de mesas - dados fictícios | Livre / Em uso / Reserva são exemplos', 16, 12, 11);
  FMapTitle.AutoSize := False; FMapTitle.WordWrap := True;
  FMap := TTableMap.Create(Self); FMap.Parent := FMapPanel;
  Body.OnResize := LayoutContent;
  OnResize := LayoutContent;
end;

procedure TDashboardFrame.LayoutContent(Sender: TObject);
var
  W, Gap, CardHeight, I, ChartTop, MapTop, MapHeight, Columns: Integer;
begin
  if (FMap = nil) or (Parent = nil) then Exit;
  Gap := MulDiv(16, CurrentPPI, 96);
  W := Max(400, Body.ClientWidth - Gap * 2);
  CardHeight := MulDiv(124, CurrentPPI, 96);
  for I := 0 to 3 do
    FCards[I].SetBounds(Gap + (I mod 2) * ((W + Gap) div 2),
      Gap + (I div 2) * (CardHeight + Gap), (W - Gap) div 2, CardHeight);
  ChartTop := Gap * 3 + CardHeight * 2;
  FChartPanel.SetBounds(Gap, ChartTop, W, MulDiv(216, CurrentPPI, 96));
  FChartTitle.SetBounds(Gap, Gap, W - Gap * 2, Gap * 2);
  FChart.SetBounds(Gap, Gap * 3, W - Gap * 2, FChartPanel.Height - Gap * 4);
  MapTop := ChartTop + FChartPanel.Height + Gap;
  Columns := Max(1, Min(5, (W - Gap * 2) div MulDiv(130, CurrentPPI, 96)));
  MapHeight := ((15 + Columns - 1) div Columns) * MulDiv(68, CurrentPPI, 96);
  FMapPanel.SetBounds(Gap, MapTop, W, MapHeight + Gap * 4);
  FMapTitle.SetBounds(Gap, Gap, W - Gap * 2, Gap * 2);
  FMap.SetBounds(Gap, Gap * 3, W - Gap * 2, MapHeight);
  FContent.Height := MapTop + FMapPanel.Height + Gap;
  FContent.Color := TUiPalette.Current.Background;
end;

class function TListingItem.New(const ACode, ADescription, ADetail: string): TListingItem;
begin
  Result.Code := ACode; Result.Description := ADescription; Result.Detail := ADetail;
end;

constructor TListingFrame.Create(AOwner: TComponent);
begin
  inherited;
  SetHeading('Listagem de demonstração', 'Dados fictícios. Filtro somente em memoria; nenhum cadastro e consultado ou alterado.');
  Filter := TFilterBar.Create(Self); Filter.Parent := Body; Filter.Align := alTop;
  Filter.Search.OnChange := FilterChanged;
  FEmpty := AddLabel(Self, Body, '', 0, 0, 11);
  FEmpty.AutoSize := False; FEmpty.Height := 48; FEmpty.Align := alTop;
  List := TListView.Create(Self); List.Parent := Body;
  List.Align := alClient; List.ViewStyle := vsReport;
  List.ReadOnly := True; List.RowSelect := True;
  List.StyleElements := [seBorder];
  List.Columns.Add.Caption := 'Código ilustrativo'; List.Columns[0].Width := 150;
  List.Columns.Add.Caption := 'Descrição de exemplo'; List.Columns[1].Width := 280;
  List.Columns.Add.Caption := 'Observação'; List.Columns[2].Width := 300;
  FEmpty.Caption := 'Nenhum exemplo encontrado. Ajuste o filtro.';
end;

procedure TListingFrame.SetItems(const AItems: array of TListingItem);
var I: Integer;
begin
  SetLength(FItems, Length(AItems));
  for I := 0 to High(AItems) do FItems[I] := AItems[I];
  FilterChanged(nil);
end;

procedure TListingFrame.FilterChanged(Sender: TObject);
var
  Item: TListingItem;
  Row: TListItem;
begin
  if List = nil then Exit;
  List.Items.BeginUpdate;
  try
    List.Items.Clear;
    for Item in FItems do
      if (Trim(Filter.Search.Text) = '') or
        ContainsText(Item.Code + ' ' + Item.Description + ' ' + Item.Detail, Filter.Search.Text) then
      begin
        Row := List.Items.Add; Row.Caption := Item.Code;
        Row.SubItems.Add(Item.Description); Row.SubItems.Add(Item.Detail);
      end;
  finally
    List.Items.EndUpdate;
  end;
  Filter.CountLabel.Caption := Format('%d exemplos', [List.Items.Count]);
  FEmpty.Visible := List.Items.Count = 0;
  FEmpty.Caption := 'Nenhum exemplo encontrado. Ajuste o filtro.';
end;

constructor TRecordFormFrame.Create(AOwner: TComponent);
var
  Toolbar: TSurfacePanel;
  Button: TButton;
begin
  inherited;
  SetHeading('Formulário-base', 'PRÉVIA VISUAL - Campos ilustrativos, sem regras de obrigatoriedade, validacao ou persistencia.');
  Toolbar := TSurfacePanel.Create(Self); Toolbar.Parent := Body;
  Toolbar.Align := alTop; Toolbar.Height := 68;
  Button := TButton.Create(Self); Button.Parent := Toolbar;
  Button.Name := 'ClearPreview';
  Button.SetBounds(16, 12, 180, 44); Button.Caption := 'Limpar prévia'; Button.OnClick := ClearPreview;
  Button := TButton.Create(Self); Button.Parent := Toolbar;
  Button.Name := 'UnavailableSave';
  Button.SetBounds(208, 12, 220, 44); Button.Caption := 'Salvar indisponível'; Button.Enabled := False;
  FPanel := TSurfacePanel.Create(Self); FPanel.Parent := Body;
  FPanel.Align := alTop; FPanel.Top := 100; FPanel.Height := 300;
  FNextTop := 20;
end;

function TRecordFormFrame.AddTextField(const ACaption: string): TEdit;
var LabelControl: TLabel;
begin
  LabelControl := AddLabel(Self, FPanel, ACaption, 24, FNextTop, 10);
  Result := TEdit.Create(Self); Result.Parent := FPanel;
  Result.SetBounds(24, FNextTop + 28, 460, 32);
  LabelControl.FocusControl := Result;
  SetLength(FFields, Length(FFields) + 1); FFields[High(FFields)] := Result;
  Inc(FNextTop, 90); FPanel.Height := FNextTop + 16;
end;

procedure TRecordFormFrame.ClearPreview(Sender: TObject);
var Field: TEdit;
begin
  for Field in FFields do Field.Clear;
  if (Length(FFields) > 0) and FFields[0].Showing and FFields[0].CanFocus then FFields[0].SetFocus;
end;

end.
