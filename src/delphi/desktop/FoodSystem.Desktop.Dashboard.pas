unit FoodSystem.Desktop.Dashboard;

// Tela "Visão geral". Layout (indicadores e gráfico TeeChart) está no .dfm.
// Sem sessão mostra um exemplo ilustrativo claramente identificado; com sessão
// mostra contagens reais devolvidas pela API (ShowSummary).

interface

uses
  System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls,
  VCLTee.TeeGDIPlus, VCLTee.TeEngine, VCLTee.Series, VCLTee.TeeProcs, VCLTee.Chart;

type
  TCategoryCount = record
    Name: string;
    Count: Integer;
  end;

  TDashboardSummary = record
    CompanyName: string;
    Companies, Establishments, Products, Tables: Integer;
    ProductsByCategory: TArray<TCategoryCount>;
  end;

  TDashboardFrame = class(TFrame)
    PanelHeader: TPanel;
    LabelTitle: TLabel;
    LabelDescription: TLabel;
    GridPanelKpis: TGridPanel;
    PanelKpiCompanies: TPanel;
    LabelKpiCompaniesTitle: TLabel;
    LabelKpiCompaniesValue: TLabel;
    LabelKpiCompaniesDetail: TLabel;
    PanelKpiEstablishments: TPanel;
    LabelKpiEstablishmentsTitle: TLabel;
    LabelKpiEstablishmentsValue: TLabel;
    LabelKpiEstablishmentsDetail: TLabel;
    PanelKpiProducts: TPanel;
    LabelKpiProductsTitle: TLabel;
    LabelKpiProductsValue: TLabel;
    LabelKpiProductsDetail: TLabel;
    PanelKpiTables: TPanel;
    LabelKpiTablesTitle: TLabel;
    LabelKpiTablesValue: TLabel;
    LabelKpiTablesDetail: TLabel;
    ChartMain: TChart;
    SeriesMain: TBarSeries;
  public
    constructor Create(AOwner: TComponent); override;
    procedure ShowSignedOut;
    procedure ShowSummary(const ASummary: TDashboardSummary);
    // Ajusta as cores do gráfico ao VCL Style ativo (chamado após trocar o tema).
    procedure ApplyThemeColors;
  end;

implementation

{$R *.dfm}

uses
  System.SysUtils, Vcl.Graphics, Vcl.Themes;

constructor TDashboardFrame.Create(AOwner: TComponent);
begin
  inherited;
  ShowSignedOut;
  ApplyThemeColors;
end;

procedure TDashboardFrame.ShowSignedOut;
const
  Days: array[0..6] of string = ('Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom');
  Values: array[0..6] of Integer = (30, 46, 36, 68, 92, 78, 105);
var
  I: Integer;
begin
  LabelKpiCompaniesValue.Caption := '—';
  LabelKpiEstablishmentsValue.Caption := '—';
  LabelKpiProductsValue.Caption := '—';
  LabelKpiTablesValue.Caption := '—';
  LabelKpiCompaniesDetail.Caption := 'Entre para consultar';
  LabelKpiEstablishmentsDetail.Caption := 'Entre para consultar';
  LabelKpiProductsDetail.Caption := 'Entre para consultar';
  LabelKpiTablesDetail.Caption := 'Entre para consultar';
  ChartMain.Title.Text.Text := 'EXEMPLO ILUSTRATIVO - valores fictícios, sem vendas reais';
  ChartMain.LeftAxis.Title.Caption := 'Valor fictício';
  ChartMain.LeftAxis.Increment := 0; // automático
  SeriesMain.Clear;
  for I := Low(Values) to High(Values) do
    SeriesMain.Add(Values[I], Days[I]);
end;

procedure TDashboardFrame.ShowSummary(const ASummary: TDashboardSummary);
var
  Item: TCategoryCount;
begin
  LabelKpiCompaniesValue.Caption := IntToStr(ASummary.Companies);
  LabelKpiEstablishmentsValue.Caption := IntToStr(ASummary.Establishments);
  LabelKpiCompaniesDetail.Caption := 'Acessíveis ao seu usuário';
  LabelKpiEstablishmentsDetail.Caption := 'Acessíveis ao seu usuário';
  // -1 indica que o perfil não tem permissão de consulta para o indicador.
  if ASummary.Products < 0 then
  begin
    LabelKpiProductsValue.Caption := '—'; LabelKpiProductsDetail.Caption := 'Sem permissão de catálogo';
  end
  else
  begin
    LabelKpiProductsValue.Caption := IntToStr(ASummary.Products); LabelKpiProductsDetail.Caption := ASummary.CompanyName;
  end;
  if ASummary.Tables < 0 then
  begin
    LabelKpiTablesValue.Caption := '—'; LabelKpiTablesDetail.Caption := 'Sem permissão ou sem filial';
  end
  else
  begin
    LabelKpiTablesValue.Caption := IntToStr(ASummary.Tables); LabelKpiTablesDetail.Caption := 'No estabelecimento selecionado';
  end;
  ChartMain.Title.Text.Text := 'Produtos ativos por categoria - ' + ASummary.CompanyName;
  ChartMain.LeftAxis.Title.Caption := 'Produtos';
  ChartMain.LeftAxis.Increment := 1; // contagens inteiras
  SeriesMain.Clear;
  for Item in ASummary.ProductsByCategory do
    SeriesMain.Add(Item.Count, Item.Name);
  if Length(ASummary.ProductsByCategory) = 0 then
    ChartMain.Title.Text.Text := 'Nenhuma categoria ativa (ou sem permissão de catálogo) - ' + ASummary.CompanyName;
end;

procedure TDashboardFrame.ApplyThemeColors;
var
  Back, Text: TColor;
begin
  Back := StyleServices.GetSystemColor(clWindow);
  Text := StyleServices.GetSystemColor(clWindowText);
  ChartMain.Color := Back;
  ChartMain.Gradient.Visible := False;
  ChartMain.BackWall.Color := Back;
  ChartMain.BackWall.Gradient.Visible := False;
  ChartMain.Title.Font.Color := Text;
  ChartMain.LeftAxis.LabelsFont.Color := Text;
  ChartMain.LeftAxis.Title.Font.Color := Text;
  ChartMain.BottomAxis.LabelsFont.Color := Text;
  // Barras na cor de destaque do estilo; rótulos mostram o valor, não a categoria.
  SeriesMain.Color := StyleServices.GetSystemColor(clHighlight);
  SeriesMain.Marks.Style := smsValue;
  ChartMain.Invalidate;
end;

end.
