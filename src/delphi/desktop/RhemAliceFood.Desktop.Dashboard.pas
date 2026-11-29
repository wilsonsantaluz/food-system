unit RhemAliceFood.Desktop.Dashboard;

// Dashboard do administrativo (layout no .dfm: indicadores, gráficos TeeChart,
// mapa do salão, pedidos recentes e atalhos).
// Vendas, pedidos e atendimento ainda NÃO existem na API: esses blocos mostram
// "indisponível". Dados fictícios aparecem somente com o Modo demonstração ligado,
// sempre identificados. O mapa usa as mesas reais cadastradas (sem ocupação).

interface

uses
  System.Classes, System.SysUtils, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls,
  Vcl.ComCtrls, Vcl.BaseImageCollection, Vcl.ImageCollection, Vcl.VirtualImage,
  Vcl.ImgList, Vcl.VirtualImageList, Vcl.Buttons, VCLTee.TeeGDIPlus, VCLTee.TeEngine, VCLTee.Series,
  VCLTee.TeeProcs, VCLTee.Chart, RhemAliceFood.Desktop.Palette;

type
  TDashboardTable = record
    Identification, RoomName: string;
    Capacity: Integer; // 0 = não informado
  end;

  TDashboardData = record
    EstablishmentName: string;
    TablesAvailable: Boolean; // False = sem permissão ou sem filial
    Tables: TArray<TDashboardTable>;
  end;

  // Atalhos: 0 novo produto, 1 nova mesa, 2 novo cardápio, 3 novo usuário.
  TShortcutEvent = reference to procedure(AShortcut: Integer);

  TDashboardFrame = class(TFrame)
    PanelPage: TPanel;
    PanelHead: TPanel;
    LabelTitle: TLabel;
    LabelSubtitle: TLabel;
    LabelDemoBadge: TLabel;
    CheckBoxDemo: TCheckBox;
    ComboBoxPeriod: TComboBox;
    PanelShortcuts: TPanel;
    LabelShortcuts: TLabel;
    PanelShortcutProduct: TPanel;
    PanelShortcutProductBody: TPanel;
    VirtualImageShortcutProduct: TVirtualImage;
    LabelShortcutProduct: TLabel;
    PanelShortcutTable: TPanel;
    PanelShortcutTableBody: TPanel;
    VirtualImageShortcutTable: TVirtualImage;
    LabelShortcutTable: TLabel;
    PanelShortcutMenu: TPanel;
    PanelShortcutMenuBody: TPanel;
    VirtualImageShortcutMenu: TVirtualImage;
    LabelShortcutMenu: TLabel;
    PanelShortcutUser: TPanel;
    PanelShortcutUserBody: TPanel;
    VirtualImageShortcutUser: TVirtualImage;
    LabelShortcutUser: TLabel;
    GridPanelKpis: TGridPanel;
    PanelCardKpiRevenue: TPanel;
    PanelCardKpiRevenueBody: TPanel;
    LabelKpiRevenueTitle: TLabel;
    VirtualImageKpiRevenue: TVirtualImage;
    LabelKpiRevenueValue: TLabel;
    LabelKpiRevenueDetail: TLabel;
    PanelCardKpiOrders: TPanel;
    PanelCardKpiOrdersBody: TPanel;
    LabelKpiOrdersTitle: TLabel;
    VirtualImageKpiOrders: TVirtualImage;
    LabelKpiOrdersValue: TLabel;
    LabelKpiOrdersDetail: TLabel;
    PanelCardKpiOccupancy: TPanel;
    PanelCardKpiOccupancyBody: TPanel;
    LabelKpiOccupancyTitle: TLabel;
    VirtualImageKpiOccupancy: TVirtualImage;
    LabelKpiOccupancyValue: TLabel;
    LabelKpiOccupancyDetail: TLabel;
    PanelCardKpiTicket: TPanel;
    PanelCardKpiTicketBody: TPanel;
    LabelKpiTicketTitle: TLabel;
    VirtualImageKpiTicket: TVirtualImage;
    LabelKpiTicketValue: TLabel;
    LabelKpiTicketDetail: TLabel;
    GridPanelBody: TGridPanel;
    GridPanelCharts: TGridPanel;
    PanelCardSales: TPanel;
    PanelCardSalesBody: TPanel;
    PanelCardSalesHead: TPanel;
    VirtualImageCardSales: TVirtualImage;
    LabelCardSalesTitle: TLabel;
    LabelCardSalesNote: TLabel;
    ChartSales: TChart;
    SeriesSales: TBarSeries;
    LabelSalesEmpty: TLabel;
    PanelCardChannels: TPanel;
    PanelCardChannelsBody: TPanel;
    PanelCardChannelsHead: TPanel;
    VirtualImageCardChannels: TVirtualImage;
    LabelCardChannelsTitle: TLabel;
    LabelCardChannelsNote: TLabel;
    ChartChannels: TChart;
    SeriesChannels: TPieSeries;
    LabelChannelsEmpty: TLabel;
    GridPanelOperations: TGridPanel;
    PanelCardTables: TPanel;
    PanelCardTablesBody: TPanel;
    PanelCardTablesHead: TPanel;
    VirtualImageCardTables: TVirtualImage;
    LabelCardTablesTitle: TLabel;
    LabelCardTablesNote: TLabel;
    ScrollBoxTables: TScrollBox;
    FlowPanelTables: TFlowPanel;
    LabelTablesLegend: TLabel;
    PanelCardOrders: TPanel;
    PanelCardOrdersBody: TPanel;
    PanelCardOrdersHead: TPanel;
    VirtualImageCardOrders: TVirtualImage;
    LabelCardOrdersTitle: TLabel;
    LabelCardOrdersNote: TLabel;
    ListViewOrders: TListView;
    LabelOrdersEmpty: TLabel;
    procedure CheckBoxDemoClick(Sender: TObject);
    procedure ComboBoxPeriodChange(Sender: TObject);
    procedure ButtonShortcutClick(Sender: TObject);
  private
    FData: TDashboardData;
    FPalette: TUiPalette;
    FOnShortcut: TShortcutEvent;
    procedure Render;
    procedure RenderUnavailable;
    procedure RenderDemo;
    procedure RenderTables(const ADemo: Boolean);
    procedure SetKpi(const AValue, ADetail: TLabel; const AText, ADetailText: string);
    procedure StyleChart(const AChart: TChart);
    function Cards: TArray<TPanel>;
  public
    constructor Create(AOwner: TComponent); override;
    procedure ShowData(const AData: TDashboardData);
    procedure ShowSignedOut;
    procedure ApplyPalette(const APalette: TUiPalette);
    // Mostra apenas atalhos de operações existentes e permitidas.
    procedure SetShortcuts(const AProduct, ATable, AMenu, AUser: Boolean);
    property OnShortcut: TShortcutEvent read FOnShortcut write FOnShortcut;
  end;

implementation

{$R *.dfm}

uses
  Winapi.Windows, Vcl.Graphics, RhemAliceFood.Desktop.Icons;

constructor TDashboardFrame.Create(AOwner: TComponent);
begin
  inherited;
  FPalette := TUiPalette.Current;
  // Rosca: propriedade pública (não publicada) no TeeChart Standard instalado.
  SeriesChannels.DonutPercent := 60;
  ShowSignedOut;
end;

function TDashboardFrame.Cards: TArray<TPanel>;
begin
  Result := [PanelCardKpiRevenue, PanelCardKpiOrders, PanelCardKpiOccupancy, PanelCardKpiTicket,
    PanelCardSales, PanelCardChannels, PanelCardTables, PanelCardOrders];
end;

procedure TDashboardFrame.ApplyPalette(const APalette: TUiPalette);
var Card, Body: TPanel; Grid: TGridPanel; Item: TLabel; I: Integer;
begin
  FPalette := APalette;
  PaintSurface(PanelPage, APalette.Background);
  PaintSurface(PanelHead, APalette.Background);
  PaintSurface(PanelShortcuts, APalette.Background);
  for Grid in [GridPanelKpis, GridPanelBody, GridPanelCharts, GridPanelOperations] do
  begin
    Grid.ParentBackground := False;
    Grid.Color := APalette.Background;
  end;
  for Card in Cards do
  begin
    Body := TPanel(Card.Controls[0]);
    PaintCard(Card, Body, APalette);
    for I := 0 to Body.ControlCount - 1 do
      if Body.Controls[I] is TPanel then PaintSurface(TPanel(Body.Controls[I]), APalette.Surface);
  end;
  for Item in [LabelSubtitle, LabelKpiRevenueDetail, LabelKpiOrdersDetail, LabelKpiOccupancyDetail,
    LabelKpiTicketDetail, LabelCardSalesNote, LabelCardChannelsNote, LabelCardTablesNote, LabelCardOrdersNote,
    LabelSalesEmpty, LabelChannelsEmpty, LabelOrdersEmpty, LabelTablesLegend, LabelKpiRevenueTitle,
    LabelKpiOrdersTitle, LabelKpiOccupancyTitle, LabelKpiTicketTitle] do
  begin
    Item.StyleElements := [];
    Item.Font.Color := APalette.Muted;
  end;
  LabelDemoBadge.StyleElements := []; LabelDemoBadge.Font.Color := APalette.Warning;
  for Card in [PanelShortcutProduct, PanelShortcutTable, PanelShortcutMenu, PanelShortcutUser] do
    PaintCard(Card, TPanel(Card.Controls[0]), APalette);
  ListViewOrders.StyleElements := [seBorder, seFont]; ListViewOrders.Color := APalette.Surface;
  StyleChart(ChartSales); StyleChart(ChartChannels);
  Render;
end;

procedure TDashboardFrame.StyleChart(const AChart: TChart);
begin
  AChart.Color := FPalette.Surface;
  AChart.Gradient.Visible := False;
  AChart.BackWall.Color := FPalette.Surface;
  AChart.BackWall.Gradient.Visible := False;
  AChart.BackWall.Pen.Visible := False;
  AChart.LeftAxis.LabelsFont.Color := FPalette.Muted;
  AChart.BottomAxis.LabelsFont.Color := FPalette.Muted;
  AChart.LeftAxis.Axis.Color := FPalette.Border;
  AChart.BottomAxis.Axis.Color := FPalette.Border;
  AChart.LeftAxis.Grid.Color := FPalette.Border;
  AChart.Legend.Font.Color := FPalette.Text;
  AChart.Legend.Color := FPalette.Surface;
end;

procedure TDashboardFrame.SetKpi(const AValue, ADetail: TLabel; const AText, ADetailText: string);
begin
  AValue.Caption := AText;
  ADetail.Caption := ADetailText;
  ADetail.Hint := ADetailText; ADetail.ShowHint := True;
end;

procedure TDashboardFrame.ShowSignedOut;
begin
  FData := Default(TDashboardData);
  Render;
end;

procedure TDashboardFrame.ShowData(const AData: TDashboardData);
begin
  FData := AData;
  Render;
end;

procedure TDashboardFrame.SetShortcuts(const AProduct, ATable, AMenu, AUser: Boolean);
begin
  PanelShortcutProduct.Visible := AProduct;
  PanelShortcutTable.Visible := ATable;
  PanelShortcutMenu.Visible := AMenu;
  PanelShortcutUser.Visible := AUser;
end;

procedure TDashboardFrame.Render;
begin
  if FData.EstablishmentName <> '' then
    LabelSubtitle.Caption := 'Resumo da operação · ' + FData.EstablishmentName
  else LabelSubtitle.Caption := 'Resumo da operação';
  LabelDemoBadge.Visible := CheckBoxDemo.Checked;
  LabelCardSalesNote.Caption := ComboBoxPeriod.Text;
  if CheckBoxDemo.Checked then RenderDemo else RenderUnavailable;
end;

procedure TDashboardFrame.RenderUnavailable;
const
  NoSales = 'Indisponível · sem módulo de vendas';
begin
  SetKpi(LabelKpiRevenueValue, LabelKpiRevenueDetail, '—', NoSales);
  SetKpi(LabelKpiOrdersValue, LabelKpiOrdersDetail, '—', 'Indisponível · sem módulo de pedidos');
  SetKpi(LabelKpiTicketValue, LabelKpiTicketDetail, '—', NoSales);
  if FData.TablesAvailable then
    SetKpi(LabelKpiOccupancyValue, LabelKpiOccupancyDetail, '—',
      Format('%d mesas · sem atendimento ainda', [Length(FData.Tables)]))
  else
    SetKpi(LabelKpiOccupancyValue, LabelKpiOccupancyDetail, '—', 'Sem permissão de salão ou sem filial');
  SeriesSales.Clear; SeriesChannels.Clear;
  ChartSales.Visible := False; ChartChannels.Visible := False;
  LabelSalesEmpty.Caption := 'Sem dados de vendas.'#13#10'O gráfico será alimentado quando o módulo de vendas existir.';
  LabelChannelsEmpty.Caption := 'Sem dados por canal.'#13#10'Salão e delivery aparecerão com as vendas.';
  LabelSalesEmpty.Visible := True; LabelChannelsEmpty.Visible := True;
  LabelCardChannelsNote.Caption := '';
  ListViewOrders.Items.Clear; ListViewOrders.Visible := False;
  LabelOrdersEmpty.Caption := 'Nenhum pedido.'#13#10'O módulo de pedidos ainda não foi implementado.';
  LabelOrdersEmpty.Visible := True;
  LabelCardOrdersNote.Caption := '';
  RenderTables(False);
end;

procedure TDashboardFrame.RenderDemo;
const
  Days: array[0..6] of string = ('Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom');
  Sales: array[0..6] of Integer = (10800, 12600, 10200, 15900, 19100, 21300, 17600);
  Orders: array[0..3, 0..3] of string = (('#1048', 'Mesa 08', 'Em preparo', 'R$ 86,50'),
    ('#1047', 'Mesa 12', 'Pronto', 'R$ 142,00'), ('#1046', 'Delivery', 'Em preparo', 'R$ 58,90'),
    ('#1045', 'Mesa 04', 'Entregue', 'R$ 210,30'));
var I: Integer; Item: TListItem;
begin
  SetKpi(LabelKpiRevenueValue, LabelKpiRevenueDetail, 'R$ 12.480', 'Fictício · +12,6% no período');
  SetKpi(LabelKpiOrdersValue, LabelKpiOrdersDetail, '148', 'Fictício · +8,2% no período');
  SetKpi(LabelKpiOccupancyValue, LabelKpiOccupancyDetail, '72%', 'Fictício · 18 de 25 mesas');
  SetKpi(LabelKpiTicketValue, LabelKpiTicketDetail, 'R$ 84,32', 'Fictício · por pedido');
  LabelSalesEmpty.Visible := False; LabelChannelsEmpty.Visible := False;
  ChartSales.Visible := True; ChartChannels.Visible := True;
  SeriesSales.Clear;
  for I := Low(Days) to High(Days) do SeriesSales.Add(Sales[I], Days[I], FPalette.Accent);
  SeriesChannels.Clear;
  SeriesChannels.Add(68, 'Salão 68%', $00A6B814);
  SeriesChannels.Add(22, 'Delivery 22%', $00F68B3B);
  SeriesChannels.Add(10, 'Balcão 10%', $000B9EF5);
  LabelCardChannelsNote.Caption := '148 pedidos';
  ListViewOrders.Items.BeginUpdate;
  try
    ListViewOrders.Items.Clear;
    for I := Low(Orders) to High(Orders) do
    begin
      Item := ListViewOrders.Items.Add;
      Item.Caption := Orders[I, 0];
      Item.SubItems.Add(Orders[I, 1]); Item.SubItems.Add(Orders[I, 2]); Item.SubItems.Add(Orders[I, 3]);
    end;
  finally
    ListViewOrders.Items.EndUpdate;
  end;
  ListViewOrders.Visible := True; LabelOrdersEmpty.Visible := False;
  LabelCardOrdersNote.Caption := 'Fictícios';
  RenderTables(True);
end;

procedure TDashboardFrame.RenderTables(const ADemo: Boolean);
const
  DemoStates: array[0..2] of string = ('Livre', 'Ocupada', 'Reservada');
var
  I, Count: Integer;
  Tile: TPanel;
  Tables: TArray<TDashboardTable>;
begin
  // Blocos do mapa dependem dos dados (um por mesa): criados em tempo de execução.
  while FlowPanelTables.ControlCount > 0 do FlowPanelTables.Controls[0].Free;
  Tables := FData.Tables;
  if ADemo and (Length(Tables) = 0) then
  begin
    SetLength(Tables, 15);
    for I := 0 to High(Tables) do Tables[I].Identification := Format('%.2d', [I + 1]);
  end;
  Count := Length(Tables);
  for I := 0 to Count - 1 do
  begin
    Tile := TPanel.Create(FlowPanelTables);
    Tile.Parent := FlowPanelTables;
    Tile.Width := MulDiv(64, CurrentPPI, 96); Tile.Height := MulDiv(40, CurrentPPI, 96);
    Tile.AlignWithMargins := True;
    Tile.Margins.SetBounds(3, 3, 3, 3);
    Tile.BevelOuter := bvNone; Tile.ParentBackground := False;
    Tile.StyleElements := [seFont];
    Tile.Caption := Tables[I].Identification;
    Tile.Font.Style := [fsBold];
    if ADemo then
    begin
      case I mod 3 of
        0: Tile.Color := FPalette.Success;
        1: Tile.Color := FPalette.Warning;
      else Tile.Color := FPalette.Accent;
      end;
      Tile.StyleElements := []; Tile.Font.Color := FPalette.AccentText;
      Tile.Hint := 'Mesa ' + Tables[I].Identification + ' · ' + DemoStates[I mod 3] + ' (fictício)';
    end
    else
    begin
      Tile.Color := FPalette.Background;
      Tile.BevelKind := bkFlat;
      Tile.Hint := 'Mesa ' + Tables[I].Identification + ' · ' + Tables[I].RoomName;
      if Tables[I].Capacity > 0 then Tile.Hint := Tile.Hint + Format(' · %d lugares', [Tables[I].Capacity]);
    end;
    Tile.ShowHint := True;
  end;
  if ADemo then
  begin
    LabelTablesLegend.Caption := 'Fictício: verde livre · amarelo ocupada · azul reservada';
    LabelCardTablesNote.Caption := Format('%d mesas', [Count]);
  end
  else if not FData.TablesAvailable then
  begin
    LabelTablesLegend.Caption := 'Sem permissão de salão ou sem estabelecimento selecionado.';
    LabelCardTablesNote.Caption := '';
  end
  else if Count = 0 then
  begin
    LabelTablesLegend.Caption := 'Nenhuma mesa cadastrada. Use o atalho Nova mesa.';
    LabelCardTablesNote.Caption := '0 mesas';
  end
  else
  begin
    LabelTablesLegend.Caption := 'Mesas cadastradas. A ocupação aparecerá quando o atendimento existir.';
    LabelCardTablesNote.Caption := Format('%d mesas', [Count]);
  end;
end;

procedure TDashboardFrame.CheckBoxDemoClick(Sender: TObject);
begin
  Render;
end;

procedure TDashboardFrame.ComboBoxPeriodChange(Sender: TObject);
begin
  Render;
end;

procedure TDashboardFrame.ButtonShortcutClick(Sender: TObject);
begin
  if Assigned(FOnShortcut) then FOnShortcut(TComponent(Sender).Tag);
end;

end.
