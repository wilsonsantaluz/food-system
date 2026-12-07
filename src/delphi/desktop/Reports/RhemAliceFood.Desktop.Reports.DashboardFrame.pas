unit RhemAliceFood.Desktop.Reports.DashboardFrame;

// Dashboard do administrativo (layout no .dfm, cartões Rhem como as demais telas), com dados
// reais da filial carregados pelo formulário principal (RefreshDashboard):
//  - indicadores: vendas de hoje, mesas ocupadas, pedidos de hoje e ticket médio;
//  - gráficos TeeChart: vendas de hoje por hora e vendas por canal;
//  - mapa das mesas: livre ou ocupada (com o total). Clique numa mesa livre abre um pedido nela;
//    numa ocupada, abre o pedido (como no Consumer);
//  - atalhos para as tarefas mais usadas.
// Os blocos do mapa dependem dos dados (um por mesa) e por isso são criados em código.

interface

uses
  System.Classes, System.SysUtils, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Graphics,
  VCLTee.TeeGDIPlus, VCLTee.TeEngine, VCLTee.Series, VCLTee.TeeProcs, VCLTee.Chart,
  RhemAliceFood.Desktop.Core.Palette, RhemAliceFood.UI.Controls;

type
  TDashboardTable = record
    Id, Identification, RoomName: string;
    Capacity: Integer;   // 0 = não informado
    OrderId: string;     // pedido aberto na mesa ('' = livre)
    OrderStatus: string; // open (em atendimento) ou closing (em fechamento)
    OrderNumber: Integer;
    TotalCents: Int64;
  end;

  TDashboardChannel = record
    Channel: string;
    Count: Integer;
    TotalCents: Int64;
  end;

  TDashboardData = record
    EstablishmentName: string;
    TablesAvailable: Boolean;  // False = sem permissão ou sem filial
    Tables: TArray<TDashboardTable>;
    OrdersAvailable: Boolean;  // False = sem permissão de pedidos
    SalesCents: Int64;         // pedidos pagos hoje
    PaidCount: Integer;        // pedidos pagos hoje (ticket médio)
    OrdersToday: Integer;      // pedidos de hoje, menos cancelados
    OpenCount: Integer;        // em andamento
    SalesByHour: array[0..23] of Int64;
    Channels: TArray<TDashboardChannel>;
    CashAvailable, CashOpen: Boolean;
  end;

  // Atalhos: 0 novo produto, 1 nova mesa, 2 novo cardápio, 3 novo usuário, 4 pedidos, 5 caixa.
  TShortcutEvent = reference to procedure(AShortcut: Integer);
  // Mesa clicada no mapa: AOrderId vazio = mesa livre (abrir pedido nela).
  TTableEvent = reference to procedure(const ATableId, AOrderId: string);

  TDashboardFrame = class(TFrame)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    ButtonRefresh: TRhemButton;
    MetricsRow: TRhemCard;
    MetricSales: TRhemCard;
    MetricTables: TRhemCard;
    MetricOrders: TRhemCard;
    MetricTicket: TRhemCard;
    ShortcutsRow: TRhemCard;
    ButtonShortcutOrders: TRhemButton;
    ButtonShortcutCash: TRhemButton;
    ButtonShortcutProduct: TRhemButton;
    ButtonShortcutTable: TRhemButton;
    ButtonShortcutMenu: TRhemButton;
    ButtonShortcutUser: TRhemButton;
    ChartsColumn: TRhemCard;
    SalesCard: TRhemCard;
    ChartSales: TChart;
    SeriesSales: TBarSeries;
    ChannelsCard: TRhemCard;
    ChartChannels: TChart;
    SeriesChannels: TPieSeries;
    TablesCard: TRhemCard;
    ScrollBoxTables: TScrollBox;
    FlowPanelTables: TFlowPanel;
    procedure ButtonShortcutClick(Sender: TObject);
    procedure ButtonRefreshClick(Sender: TObject);
    procedure ChartsColumnResize(Sender: TObject);
  private
    FData: TDashboardData;
    FPalette: TUiPalette;
    FOnShortcut: TShortcutEvent;
    FOnRefresh: TNotifyEvent;
    FOnTable: TTableEvent;
    procedure Render;
    procedure RenderTables;
    procedure TableClick(Sender: TObject);
    procedure StyleChart(const AChart: TChart);
  public
    constructor Create(AOwner: TComponent); override;
    procedure ShowData(const AData: TDashboardData);
    procedure ShowSignedOut;
    procedure ApplyPalette(const APalette: TUiPalette);
    // Mostra apenas atalhos de operações existentes e permitidas.
    procedure SetShortcuts(const AProduct, ATable, AMenu, AUser: Boolean; const AOrders: Boolean = True;
      const ACash: Boolean = True);
    property OnShortcut: TShortcutEvent read FOnShortcut write FOnShortcut;
    property OnRefresh: TNotifyEvent read FOnRefresh write FOnRefresh;
    property OnTable: TTableEvent read FOnTable write FOnTable;
  end;

function ChannelLabel(const AChannel: string): string;

const
  // Cores fixas de situação das mesas (não seguem o tema, iguais em claro e escuro).
  TableFreeColor = $0050AF4C;    // verde: livre
  TableServingColor = $0026A7FF; // âmbar: em atendimento
  TableClosingColor = $00F5A542; // azul: em fechamento (recebendo)

implementation

{$R *.dfm}

uses
  Winapi.Windows, RhemAliceFood.Desktop.Core.Api;

function ChannelLabel(const AChannel: string): string;
begin
  if AChannel = 'salon' then Result := 'Salão'
  else if AChannel = 'counter' then Result := 'Balcão'
  else if AChannel = 'pickup' then Result := 'Retirada'
  else if AChannel = 'delivery' then Result := 'Entrega'
  else Result := AChannel;
end;

constructor TDashboardFrame.Create(AOwner: TComponent);
begin
  inherited;
  FPalette := TUiPalette.Current;
  // Rosca: propriedade pública (não publicada) no TeeChart Standard instalado.
  SeriesChannels.DonutPercent := 60;
  ChartChannels.Legend.TextStyle := ltsPlain; // só o rótulo (canal e valor)
  ShowSignedOut;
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

procedure TDashboardFrame.ApplyPalette(const APalette: TUiPalette);
begin
  FPalette := APalette;
  StyleChart(ChartSales);
  StyleChart(ChartChannels);
  Render;
end;

procedure TDashboardFrame.SetShortcuts(const AProduct, ATable, AMenu, AUser, AOrders, ACash: Boolean);
begin
  ButtonShortcutProduct.Visible := AProduct;
  ButtonShortcutTable.Visible := ATable;
  ButtonShortcutMenu.Visible := AMenu;
  ButtonShortcutUser.Visible := AUser;
  ButtonShortcutOrders.Visible := AOrders;
  ButtonShortcutCash.Visible := ACash;
end;

procedure TDashboardFrame.ButtonShortcutClick(Sender: TObject);
begin
  // Tag do botão = código do atalho (definido no .dfm).
  if Assigned(FOnShortcut) then
    FOnShortcut((Sender as TComponent).Tag);
end;

procedure TDashboardFrame.ChartsColumnResize(Sender: TObject);
begin
  // Os dois gráficos dividem a altura da coluna (a rosca não fica espremida em telas baixas).
  SalesCard.Height := (ChartsColumn.ClientHeight - ChannelsCard.Margins.Top) div 2;
end;

procedure TDashboardFrame.ButtonRefreshClick(Sender: TObject);
begin
  if Assigned(FOnRefresh) then
    FOnRefresh(Self);
end;

procedure TDashboardFrame.ShowSignedOut;
begin
  FData := Default(TDashboardData);
  Render;
  HeaderCard.Description := 'Entre no sistema e escolha a filial para ver o resumo da operação.';
end;

procedure TDashboardFrame.ShowData(const AData: TDashboardData);
begin
  FData := AData;
  Render;
end;

procedure TDashboardFrame.Render;
const
  Colors: array[0..3] of TColor = ($00A6B814, $00F68B3B, $000B9EF5, $009B59B6);
var
  I, Busy, Hour: Integer;
  HasSales: Boolean;
begin
  // Cores dos gráficos sempre do tema atual (o tema pode mudar depois da criação da tela).
  FPalette := TUiPalette.Current;
  StyleChart(ChartSales);
  StyleChart(ChartChannels);
  if FData.EstablishmentName <> '' then
    HeaderCard.Description := 'Resumo de hoje · ' + FData.EstablishmentName
  else
    HeaderCard.Description := 'Resumo de hoje';
  // Indicadores: "—" quando o perfil não pode ver (nunca valores inventados).
  Busy := 0;
  for I := 0 to High(FData.Tables) do
    if FData.Tables[I].OrderId <> '' then
      Inc(Busy);
  if FData.OrdersAvailable then
  begin
    MetricSales.Title := FormatCents(FData.SalesCents);
    MetricOrders.Title := IntToStr(FData.OrdersToday);
    MetricOrders.Description := Format('Pedidos de hoje · %d em andamento', [FData.OpenCount]);
    if FData.PaidCount > 0 then
      MetricTicket.Title := FormatCents(FData.SalesCents div FData.PaidCount)
    else
      MetricTicket.Title := FormatCents(0);
  end
  else
  begin
    MetricSales.Title := #8212;
    MetricOrders.Title := #8212;
    MetricOrders.Description := 'Pedidos de hoje';
    MetricTicket.Title := #8212;
  end;
  if FData.TablesAvailable then
    MetricTables.Title := Format('%d / %d', [Busy, Length(FData.Tables)])
  else
    MetricTables.Title := #8212;
  if FData.CashAvailable and FData.CashOpen then
    ButtonShortcutCash.Caption := 'Caixa aberto'
  else if FData.CashAvailable then
    ButtonShortcutCash.Caption := 'Abrir caixa'
  else
    ButtonShortcutCash.Caption := 'Caixa';
  // Vendas de hoje por hora (das 6h às 23h, mais as horas com venda fora dessa faixa).
  SeriesSales.Clear;
  HasSales := False;
  for Hour := 0 to 23 do
  begin
    if (Hour < 6) and (FData.SalesByHour[Hour] = 0) then
      Continue;
    SeriesSales.Add(FData.SalesByHour[Hour] / 100, Format('%dh', [Hour]), FPalette.Accent);
    if FData.SalesByHour[Hour] > 0 then
      HasSales := True;
  end;
  if HasSales then
    SalesCard.Description := 'Total ' + FormatCents(FData.SalesCents)
  else
    SalesCard.Description := 'Nenhuma venda paga hoje.';
  // Vendas por canal (rosca).
  SeriesChannels.Clear;
  for I := 0 to High(FData.Channels) do
    SeriesChannels.Add(FData.Channels[I].TotalCents / 100, ChannelLabel(FData.Channels[I].Channel) + ' ' +
      FormatCents(FData.Channels[I].TotalCents), Colors[I mod Length(Colors)]);
  if Length(FData.Channels) = 0 then
    ChannelsCard.Description := 'Sem vendas hoje.'
  else
    ChannelsCard.Description := Format('%d pedido(s) pago(s)', [FData.PaidCount]);
  RenderTables;
end;

procedure TDashboardFrame.RenderTables;
var
  I: Integer;
  Tile: TRhemButton;
  Table: TDashboardTable;
  Busy: Integer;
begin
  // Um bloco por mesa (dados): criado em tempo de execução.
  while FlowPanelTables.ControlCount > 0 do
    FlowPanelTables.Controls[0].Free;
  Busy := 0;
  for I := 0 to High(FData.Tables) do
  begin
    Table := FData.Tables[I];
    Tile := TRhemButton.Create(FlowPanelTables);
    Tile.Parent := FlowPanelTables;
    Tile.Tag := I;
    Tile.Width := MulDiv(132, CurrentPPI, 96);
    Tile.AlignWithMargins := True;
    Tile.Margins.SetBounds(4, 4, 4, 4);
    Tile.ShowHint := True;
    if Table.OrderId <> '' then
    begin
      Inc(Busy);
      Tile.Caption := Table.Identification + ' · ' + FormatCents(Table.TotalCents);
      if Table.OrderStatus = 'closing' then
      begin
        Tile.StatusColor := TableClosingColor;
        Tile.Hint := 'Em fechamento';
      end
      else
      begin
        Tile.StatusColor := TableServingColor;
        Tile.Hint := 'Em atendimento';
      end;
      Tile.Hint := Format('Mesa %s · %s · pedido %d · %s. Clique para abrir o pedido.', [Table.Identification,
        Tile.Hint, Table.OrderNumber, FormatCents(Table.TotalCents)]);
    end
    else
    begin
      Tile.StatusColor := TableFreeColor;
      Tile.Caption := Table.Identification;
      Tile.Hint := 'Mesa ' + Table.Identification + ' livre';
      if Table.RoomName <> '' then
        Tile.Hint := Tile.Hint + ' · ' + Table.RoomName;
      if Table.Capacity > 0 then
        Tile.Hint := Tile.Hint + Format(' · %d lugares', [Table.Capacity]);
      Tile.Hint := Tile.Hint + '. Clique para abrir um pedido.';
    end;
    Tile.OnClick := TableClick;
  end;
  if not FData.TablesAvailable then
    TablesCard.Description := 'Sem permissão de salão ou sem estabelecimento selecionado.'
  else if Length(FData.Tables) = 0 then
    TablesCard.Description := 'Nenhuma mesa cadastrada. Use o atalho Nova mesa.'
  else
    TablesCard.Description := Format('Verde: livre (%d) · âmbar: em atendimento · azul: em fechamento. ' +
      'Clique na mesa para abrir ou continuar o pedido.', [Length(FData.Tables) - Busy]);
end;

procedure TDashboardFrame.TableClick(Sender: TObject);
var
  Index: Integer;
begin
  Index := (Sender as TComponent).Tag;
  if (Index >= 0) and (Index <= High(FData.Tables)) and Assigned(FOnTable) then
    FOnTable(FData.Tables[Index].Id, FData.Tables[Index].OrderId);
end;

end.
