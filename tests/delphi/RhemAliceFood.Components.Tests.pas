unit RhemAliceFood.Components.Tests;

// Testes dos componentes visuais RhemAlice-Food: modelo do grid (pesquisa, situação,
// filtros, ordenação, paginação e modo servidor), formatação, grid real (nós, seleção e
// exportação CSV), preparação de imagens, design tokens e biblioteca de ícones.

interface

uses
  DUnitX.TestFramework;

type
  {$M+}
  [TestFixture]
  TComponentTests = class
  published
    [Test] procedure SearchIgnoresCaseAndAccents;
    [Test] procedure StatusAndColumnFiltersCombine;
    [Test] procedure SortsNumbersTextAndKeepsEmptyLast;
    [Test] procedure PaginatesAndClampsPage;
    [Test] procedure ServerModeKeepsApiOrderAndTotal;
    [Test] procedure FormatsMoneyNumbersDatesAndStatus;
    [Test] procedure GridShowsOnlyRealRowsAndSelectsAcrossPages;
    [Test] procedure GridExportsFilteredRowsAsCsv;
    [Test] procedure GridReloadKeepsFocusByKeyAndSurvivesShrink;
    [Test] procedure ImagePreparationKeepsSmallAndShrinksLarge;
    [Test] procedure ImagePreparationRejectsInvalidInput;
    [Test] procedure ProductTokensFollowApprovedPalette;
    [Test] procedure IconLibraryIsEmbedded;
  end;
  {$M-}

implementation

uses
  System.SysUtils, System.Classes, System.JSON, System.IOUtils, System.Math, System.DateUtils, Winapi.Windows,
  Vcl.Forms, Vcl.Controls, Vcl.Graphics,
  Vcl.Imaging.pngimage, VirtualTrees.Header,
  RhemAliceFood.UI.Theme, RhemAliceFood.UI.Controls, RhemAliceFood.UI.DataGrid, RhemAliceFood.UI.ImagePicker;

const
  RowsJson =
    '[{"id":"1","name":"Salão principal","code":"AMB-001","tables":24,"ticket":8750,"at":"2026-11-20T15:00:00Z","active":true},' +
    '{"id":"2","name":"Praça de alimentação","code":"AMB-002","tables":18,"ticket":4590,"at":"2026-11-18T12:00:00Z","active":true},' +
    '{"id":"3","name":"Varanda externa","code":"AMB-003","tables":12,"ticket":null,"at":"2026-11-02T18:30:00Z","active":true},' +
    '{"id":"4","name":"Espaço VIP","code":"AMB-004","tables":8,"ticket":15800,"at":"2026-10-28T21:10:00Z","active":true},' +
    '{"id":"5","name":"Salão de eventos","code":"AMB-005","tables":16,"ticket":6100,"at":"2026-09-12T10:00:00Z","active":false}]';

function Columns: TArray<TRhemColumnDef>;
var Name, Tables, Ticket, Active: TRhemColumnDef;
begin
  Name := TRhemColumnDef.Make('name', ckTwoLine); Name.SecondaryField := 'code';
  Tables := TRhemColumnDef.Make('tables', ckNumber);
  Ticket := TRhemColumnDef.Make('ticket', ckMoney);
  Active := TRhemColumnDef.Make('active', ckStatus);
  Result := [Name, Tables, Ticket, Active];
end;

function NewModel: TRhemGridModel;
var Data: TJSONArray;
begin
  Result := TRhemGridModel.Create;
  Result.SetColumns(Columns);
  Data := TJSONObject.ParseJSONValue(RowsJson) as TJSONArray;
  try Result.Load(Data); finally Data.Free; end;
end;

function ViewNames(const AModel: TRhemGridModel): string;
var I: Integer;
begin
  Result := '';
  for I := 0 to AModel.ViewCount - 1 do
  begin
    if Result <> '' then Result := Result + '|';
    Result := Result + AModel.RowAt(I).GetValue<string>('id');
  end;
end;

procedure TComponentTests.SearchIgnoresCaseAndAccents;
var Model: TRhemGridModel;
begin
  Model := NewModel;
  try
    Model.Search := 'SALAO'; Model.Apply;
    Assert.AreEqual('1|5', ViewNames(Model));
    Model.Search := 'amb-004'; Model.Apply; // segunda linha (código) também é pesquisada
    Assert.AreEqual('4', ViewNames(Model));
    Model.Search := 'inexistente'; Model.Apply;
    Assert.AreEqual(0, Model.ViewCount);
    Assert.AreEqual(Int64(0), Model.TotalCount);
  finally Model.Free; end;
end;

procedure TComponentTests.StatusAndColumnFiltersCombine;
var Model: TRhemGridModel;
begin
  Model := NewModel;
  try
    Model.Status := sfInactive; Model.Apply;
    Assert.AreEqual('5', ViewNames(Model));
    Model.Status := sfActive; Model.Filter['name'] := 'sal'; Model.Apply;
    Assert.AreEqual('1', ViewNames(Model));
    Assert.AreEqual(1, Model.ActiveFilterCount);
    Model.ClearFilters; Model.Apply;
    Assert.AreEqual(5, Model.ViewCount);
  finally Model.Free; end;
end;

procedure TComponentTests.SortsNumbersTextAndKeepsEmptyLast;
var Model: TRhemGridModel;
begin
  Model := NewModel;
  try
    Model.SortColumn := 1; Model.Apply; // mesas, numérico (não alfabético: 8 < 12)
    Assert.AreEqual('4|3|5|2|1', ViewNames(Model));
    Model.SortDescending := True; Model.Apply;
    Assert.AreEqual('1|2|5|3|4', ViewNames(Model));
    Model.SortColumn := 2; Model.SortDescending := False; Model.Apply; // valor nulo sempre por último
    Assert.AreEqual('2|5|1|4|3', ViewNames(Model));
    Model.SortDescending := True; Model.Apply;
    Assert.AreEqual('4|1|5|2|3', ViewNames(Model));
    Model.SortColumn := 0; Model.SortDescending := False; Model.Apply; // texto com acentos (locale)
    Assert.AreEqual('4|2|5|1|3', ViewNames(Model)); // Espaço, Praça, Salão de eventos, Salão principal, Varanda
  finally Model.Free; end;
end;

procedure TComponentTests.PaginatesAndClampsPage;
var Model: TRhemGridModel;
begin
  Model := NewModel;
  try
    Model.PageSize := 2; Model.PageIndex := 1; Model.Apply;
    Assert.AreEqual('3|4', ViewNames(Model));
    Assert.AreEqual(3, Model.PageCount);
    Model.PageIndex := 9; Model.Apply; // página além do fim volta à última
    Assert.AreEqual(2, Model.PageIndex);
    Assert.AreEqual('5', ViewNames(Model));
  finally Model.Free; end;
end;

procedure TComponentTests.ServerModeKeepsApiOrderAndTotal;
var Model: TRhemGridModel; Page, Index: Integer;
begin
  Model := NewModel;
  try
    Model.ServerMode := True; Model.ServerTotal := 250;
    Model.Search := 'salão'; Model.SortColumn := 1; Model.Apply; // a API já filtrou/ordenou
    Assert.AreEqual('1|2|3|4|5', ViewNames(Model));
    Assert.AreEqual(Int64(250), Model.TotalCount);
    Model.ServerSort := False; Model.Apply; // API sem ordenação: ordena apenas a página recebida
    Assert.AreEqual('4|3|5|2|1', ViewNames(Model));
    Assert.IsTrue(Model.Locate('id', '2', Page, Index));
    Assert.AreEqual(3, Index);
  finally Model.Free; end;
end;

procedure TComponentTests.FormatsMoneyNumbersDatesAndStatus;
var Row: TJSONObject; Def: TRhemColumnDef;
begin
  Assert.AreEqual('R$ 1.234,56', TRhemFormat.Money(123456));
  Assert.AreEqual('R$ 0,05', TRhemFormat.Money(5));
  Assert.AreEqual('1.234,500', TRhemFormat.Number(1234.5, 3));
  Assert.AreEqual('salao principal', TRhemFormat.Fold('Salão Principal'));
  Row := TJSONObject.ParseJSONValue('{"active":false,"qty":2.5,"at":"2026-03-01T15:00:00Z","n":null}') as TJSONObject;
  try
    Def := TRhemColumnDef.Make('active', ckStatus);
    Assert.AreEqual('Inativo', TRhemFormat.Value(Row, Def));
    Def := TRhemColumnDef.Make('qty', ckNumber); Def.DecimalPlaces := 2; Def.Suffix := ' kg';
    Assert.AreEqual('2,50 kg', TRhemFormat.Value(Row, Def));
    Def := TRhemColumnDef.Make('at', ckDate);
    Assert.AreEqual(FormatDateTime('dd/mm/yyyy', TTimeZone.Local.ToLocalTime(EncodeDate(2026, 3, 1) + EncodeTime(15, 0, 0, 0))),
      TRhemFormat.Value(Row, Def));
    Def := TRhemColumnDef.Make('n', ckMoney);
    Assert.AreEqual('', TRhemFormat.Value(Row, Def));
  finally Row.Free; end;
end;

function NewGrid(const AHost: TForm): TRhemDataGrid;
var Column: TRhemGridColumn;
begin
  Result := TRhemDataGrid.Create(AHost);
  Result.Parent := AHost;
  Result.SetBounds(0, 0, 600, 400);
  Column := Result.Header.Columns.Add as TRhemGridColumn;
  Column.Text := 'Ambiente'; Column.FieldName := 'name'; Column.Kind := ckTwoLine; Column.SecondaryField := 'code';
  Column := Result.Header.Columns.Add as TRhemGridColumn;
  Column.Text := 'Mesas'; Column.FieldName := 'tables'; Column.Kind := ckNumber;
  Column := Result.Header.Columns.Add as TRhemGridColumn;
  Column.Text := 'Ticket'; Column.FieldName := 'ticket'; Column.Kind := ckMoney;
  Column := Result.Header.Columns.Add as TRhemGridColumn;
  Column.Text := 'Situação'; Column.FieldName := 'active'; Column.Kind := ckStatus;
  Column := Result.Header.Columns.Add as TRhemGridColumn;
  Column.Kind := ckActions;
end;

procedure TComponentTests.GridShowsOnlyRealRowsAndSelectsAcrossPages;
var Host: TForm; Grid: TRhemDataGrid; Pager: TRhemPagination; Data: TJSONArray;
begin
  Host := TForm.CreateNew(nil);
  Data := TJSONObject.ParseJSONValue(RowsJson) as TJSONArray;
  try
    Grid := NewGrid(Host);
    Pager := TRhemPagination.Create(Host); Pager.Parent := Host; Pager.PageSize := 2;
    Grid.Pagination := Pager;
    Grid.SetRows(Data);
    // Só as linhas reais da página: nenhuma linha vazia de preenchimento.
    Assert.AreEqual(2, Integer(Grid.Perform(CM_RHEMGRIDINFO, 0, 0)));
    Assert.AreEqual(5, Integer(Grid.Perform(CM_RHEMGRIDINFO, 1, 0)));
    Assert.AreEqual(Int64(5), Pager.TotalCount);
    Assert.IsTrue(Grid.SelectById('5')); // muda de página para mostrar o registro
    Assert.AreEqual(2, Pager.PageIndex);
    Assert.AreEqual('5', Grid.FocusedRow.GetValue<string>('id'));
    Assert.AreEqual(1, Length(Grid.SelectedRows));
    Grid.ClearRows;
    Assert.AreEqual(0, Integer(Grid.Perform(CM_RHEMGRIDINFO, 0, 0)));
    Grid.ShowError('falha');
    Assert.AreEqual(Ord(gsError), Integer(Grid.Perform(CM_RHEMGRIDINFO, 2, 0)));
  finally Data.Free; Host.Free; end;
end;

// Regressão (chamados das mesas): recarregar com menos linhas usava índices antigos da visão
// ("List index out of bounds" ao resolver o último chamado). O foco segue o registro pela chave.
procedure TComponentTests.GridReloadKeepsFocusByKeyAndSurvivesShrink;
var Host: TForm; Grid: TRhemDataGrid; Data, Fewer, Empty: TJSONArray;
begin
  Host := TForm.CreateNew(nil);
  Data := TJSONObject.ParseJSONValue(RowsJson) as TJSONArray;
  Fewer := TJSONObject.ParseJSONValue('[{"id":"9","name":"Novo"},{"id":"4","name":"Espaço VIP"}]') as TJSONArray;
  Empty := TJSONArray.Create;
  try
    Grid := NewGrid(Host);
    Grid.SetRows(Data);
    Assert.IsTrue(Grid.SelectById('4'));
    Grid.SetRows(Fewer);
    Assert.IsNotNull(Grid.FocusedRow);
    Assert.AreEqual('4', Grid.FocusedRow.GetValue<string>('id'));
    Grid.SetRows(Empty);
    Assert.IsNull(Grid.FocusedRow);
    Assert.AreEqual(0, Integer(Grid.Perform(CM_RHEMGRIDINFO, 0, 0)));
  finally Empty.Free; Fewer.Free; Data.Free; Host.Free; end;
end;

procedure TComponentTests.GridExportsFilteredRowsAsCsv;
var Host: TForm; Grid: TRhemDataGrid; Data: TJSONArray; FileName: string; Lines: TStringList;
begin
  Host := TForm.CreateNew(nil);
  Data := TJSONObject.ParseJSONValue(RowsJson) as TJSONArray;
  Lines := TStringList.Create;
  FileName := TPath.Combine(TPath.GetTempPath, 'rhem-grid-' + IntToStr(Random(MaxInt)) + '.csv');
  try
    Grid := NewGrid(Host);
    Grid.SetRows(Data);
    Grid.StatusFilter := sfActive;
    Grid.Rebuild;
    Grid.ExportToCsv(FileName);
    Lines.LoadFromFile(FileName, TEncoding.UTF8);
    Assert.AreEqual(5, Lines.Count); // cabeçalho + 4 ativos (colunas de ação não exportadas)
    Assert.AreEqual('"Ambiente";"Mesas";"Ticket";"Situação"', Lines[0]);
    Assert.AreEqual('"Salão principal (AMB-001)";"24";"R$ 87,50";"Ativo"', Lines[1]);
  finally
    Lines.Free; Data.Free; Host.Free;
    if TFile.Exists(FileName) then TFile.Delete(FileName);
  end;
end;

function PngBytes(const AWidth, AHeight: Integer): TBytes;
var Bitmap: TBitmap; Png: TPngImage; Stream: TBytesStream; X: Integer;
begin
  Bitmap := TBitmap.Create; Png := TPngImage.Create; Stream := TBytesStream.Create;
  try
    Bitmap.PixelFormat := pf24bit;
    Bitmap.SetSize(AWidth, AHeight);
    for X := 0 to AWidth - 1 do
    begin
      Bitmap.Canvas.Pen.Color := RGB(X mod 256, (X * 7) mod 256, (X * 13) mod 256); // conteúdo pouco compressível
      Bitmap.Canvas.MoveTo(X, 0); Bitmap.Canvas.LineTo(X, AHeight);
    end;
    Png.Assign(Bitmap);
    Png.SaveToStream(Stream);
    Result := Copy(Stream.Bytes, 0, Stream.Size);
  finally Stream.Free; Png.Free; Bitmap.Free; end;
end;

procedure TComponentTests.ImagePreparationKeepsSmallAndShrinksLarge;
var Small, Large: TRhemPreparedImage; Bytes: TBytes;
begin
  Bytes := PngBytes(320, 240);
  Small := TRhemImageTools.PrepareBytes(Bytes);
  Assert.IsFalse(Small.Resized);
  Assert.AreEqual('image/png', Small.MediaType);
  Assert.AreEqual(Length(Bytes), Length(Small.Bytes)); // original preservado (sem recompressão)
  Large := TRhemImageTools.PrepareBytes(PngBytes(3200, 1800), 524288, 1600);
  Assert.IsTrue(Large.Resized);
  Assert.AreEqual('image/jpeg', Large.MediaType);
  Assert.AreEqual(1600, Large.Width);
  Assert.AreEqual(900, Large.Height);
  Assert.IsTrue(Length(Large.Bytes) <= 524288);
  Assert.AreEqual('image/jpeg', TRhemImageTools.DetectMediaType(Large.Bytes));
end;

procedure TComponentTests.ImagePreparationRejectsInvalidInput;
begin
  Assert.IsFalse(TRhemImageTools.IsSupportedFile('foto.gif'));
  Assert.IsTrue(TRhemImageTools.IsSupportedFile('FOTO.WEBP'));
  Assert.WillRaise(procedure begin TRhemImageTools.PrepareBytes(TEncoding.UTF8.GetBytes('<svg/>')); end, EImagePrepare);
  Assert.WillRaise(procedure begin TRhemImageTools.PrepareBytes(nil); end, EImagePrepare);
  Assert.WillRaise(procedure begin TRhemImageTools.PrepareFile('arquivo.gif'); end, EImagePrepare);
end;

procedure TComponentTests.ProductTokensFollowApprovedPalette;
var Dark, Light: TRhemTokens;
begin
  Dark := TRhemTheme.ProductTokens(True);
  Light := TRhemTheme.ProductTokens(False);
  // Valores de referência do proprietário (TColor é BGR).
  Assert.AreEqual(Integer($00271811), Integer(Dark.Background));   // #111827
  Assert.AreEqual(Integer($0037291F), Integer(Dark.Surface));      // #1F2937
  Assert.AreEqual(Integer($00433226), Integer(Dark.SurfaceElevated)); // #263243
  Assert.AreEqual(Integer($004D3D30), Integer(Dark.Border));       // #303D4D
  Assert.AreEqual(Integer($00BFD42D), Integer(Dark.Accent));       // #2DD4BF
  Assert.AreEqual(Integer($003C3B15), Integer(Dark.Selection));    // #153B3C
  Assert.AreEqual(Integer($00FAF6F3), Integer(Light.Background));  // #F3F6FA
  Assert.AreEqual(Integer($00E9DFD7), Integer(Light.Border));      // #D7DFE9
  Assert.AreEqual(Integer($006E760F), Integer(Light.Accent));      // #0F766E
  Assert.AreEqual(Integer($00F1F4E5), Integer(Light.Selection));   // #E5F4F1
  Assert.IsTrue(RhemLuminance(Dark.Text) > 0.9);
  Assert.IsTrue(RhemLuminance(Light.Text) < 0.2);
  Assert.IsTrue(TRhemTheme.IsProductStyle('Glow'));
  Assert.IsFalse(TRhemTheme.IsProductStyle('Aqua Light Slate'));
end;

procedure TComponentTests.IconLibraryIsEmbedded;
var Name: string;
begin
  Assert.AreEqual(63, TRhemIcons.Names.Count);
  for Name in ['plus', 'edit', 'save', 'x', 'trash', 'ban', 'search', 'filter', 'refresh', 'download', 'columns',
    'sort', 'image', 'image-off', 'upload', 'arrow-left', 'arrow-right'] do
    Assert.IsTrue(TRhemIcons.Exists(Name), Name);
end;

initialization
  TDUnitX.RegisterTestFixture(TComponentTests);
end.
