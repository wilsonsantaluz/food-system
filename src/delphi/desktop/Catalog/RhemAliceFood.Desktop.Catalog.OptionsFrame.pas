unit RhemAliceFood.Desktop.Catalog.OptionsFrame;
interface
uses System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Catalog.OptionsController,
  RhemAliceFood.UI.Controls, RhemAliceFood.UI.DataGrid;
type
  TOptionsFrame = class(TFrame, IDesktopPage)
    Toolbar, ListCard, ListHeader, EditorShell: TRhemCard;
    FieldKind: TRhemFormField;
    AnswersRow, QuantitiesRow: TGridPanel;
    ComboKind: TComboBox;
    ButtonNew: TRhemButton;
    ButtonSave: TRhemButton;
    ButtonRefresh: TRhemButton;
    GridRecords: TRhemDataGrid;
    Editor: TScrollBox;
    FieldQuestion: TRhemFormField;
    EditQuestion: TEdit;
    FieldMinAnswers: TRhemFormField;
    EditMinAnswers: TEdit;
    FieldMaxAnswers: TRhemFormField;
    EditMaxAnswers: TEdit;
    FieldMinQuantity: TRhemFormField;
    EditMinQuantity: TEdit;
    FieldMaxQuantity: TRhemFormField;
    EditMaxQuantity: TEdit;
    FieldPricing: TRhemFormField;
    ComboPricing: TComboBox;
    FieldGroup: TRhemFormField;
    ComboGroup: TComboBox;
    FieldProduct: TRhemFormField;
    ComboProduct: TComboBox;
    FieldAdditional: TRhemFormField;
    EditAdditional: TEdit;
    CheckIncluded: TCheckBox;
    FieldPosition: TRhemFormField;
    EditPosition: TEdit;
    CheckActive: TCheckBox;
    LabelMessage: TLabel;
    procedure KindChange(Sender: TObject);
    procedure NewClick(Sender: TObject);
    procedure SaveClick(Sender: TObject);
    procedure RefreshClick(Sender: TObject);
    procedure SelectRecord(Sender: TObject);
  private
    FSession: TDesktopSession;
    FController: TOptionsController;
    FGroups, FProducts: TStringList;
    FId: string;
    FVersion: Integer;
    procedure BindController;
    procedure ClearEditor;
    procedure SetBusy(const AValue: Boolean);
    procedure ShowRows(const AGroups, AProducts: TArray<TOptionChoice>; const ARows: TJSONArray);
    function Form: TOptionForm;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure ApplyTheme;
    procedure AttachSession(ASession: TDesktopSession);
    procedure SessionChanged;
  end;
implementation
{$R *.dfm}
uses RhemAliceFood.Desktop.Core.Palette, RhemAliceFood.Desktop.Core.Tasks, RhemAliceFood.Desktop.Catalog.Gateway;

constructor TOptionsFrame.Create(AOwner: TComponent);
begin
  inherited;
  FController := TOptionsController.Create(NewTaskRunner,
    function: ICatalogGateway
    begin
      Result := NewCatalogGateway(FSession);
    end);
  BindController;
  FGroups := TStringList.Create; FProducts := TStringList.Create;
  ClearEditor;
  ApplyTheme;
end;
procedure TOptionsFrame.BindController;
begin
  FController.OnStatus := procedure(AText: string) begin LabelMessage.Caption := AText; end;
  FController.OnBusy := procedure(ABusy: Boolean) begin SetBusy(ABusy); end;
  FController.OnLoading := procedure begin GridRecords.ShowLoading('Carregando cadastros...'); end;
  FController.OnFailed := procedure(AText: string) begin GridRecords.ShowError(AText); end;
  FController.OnLoaded := procedure(AGroups, AProducts: TArray<TOptionChoice>; ARows: TJSONArray)
    begin
      ShowRows(AGroups, AProducts, ARows);
    end;
end;
procedure TOptionsFrame.ApplyTheme;
var Palette: TUiPalette;
begin
  Palette := TUiPalette.Current;
  Color := Palette.Background;
  Font.Color := Palette.Text;
  Editor.ParentBackground := False; Editor.Color := Palette.Surface;
  AnswersRow.Color := Palette.Surface; QuantitiesRow.Color := Palette.Surface;
  LabelMessage.Font.Color := Palette.Muted;
  CheckActive.ParentColor := True; CheckIncluded.ParentColor := True;
end;
destructor TOptionsFrame.Destroy;
begin
  FreeAndNil(FController);
  FGroups.Free; FProducts.Free;
  inherited;
end;
procedure TOptionsFrame.AttachSession(ASession: TDesktopSession);
begin FSession := ASession; end;
procedure TOptionsFrame.SetBusy(const AValue: Boolean);
begin
  ComboKind.Enabled := not AValue; GridRecords.Enabled := not AValue;
  ButtonNew.Enabled := not AValue; ButtonSave.Enabled := not AValue;
  ButtonRefresh.Enabled := not AValue; Editor.Enabled := not AValue;
end;
procedure TOptionsFrame.ClearEditor;
var IsGroup, IsOption: Boolean; Control: TControl; Y: Integer;
begin
  FId := ''; FVersion := -1;
  EditQuestion.Clear; EditMinAnswers.Text := '0'; EditMaxAnswers.Text := '1';
  EditMinQuantity.Text := '0'; EditMaxQuantity.Text := '1'; ComboPricing.ItemIndex := 0;
  EditAdditional.Text := '0,00'; CheckIncluded.Checked := False;
  EditPosition.Text := '0'; CheckActive.Checked := True;
  ComboGroup.ItemIndex := -1; ComboProduct.ItemIndex := 0;
  IsGroup := ComboKind.ItemIndex = 0; IsOption := ComboKind.ItemIndex = 1;
  FieldQuestion.Visible := IsGroup or IsOption;
  FieldQuestion.Caption := 'Pergunta';
  EditorShell.Title := 'Dados da pergunta';
  if IsOption then
  begin
    FieldQuestion.Caption := 'Descrição da escolha';
    EditorShell.Title := 'Dados da escolha';
  end
  else if not IsGroup then
    EditorShell.Title := 'Pergunta por produto';
  AnswersRow.Visible := IsGroup;
  QuantitiesRow.Visible := IsGroup;
  FieldPricing.Visible := IsGroup;
  FieldGroup.Visible := not IsGroup;
  FieldProduct.Visible := not IsGroup;
  FieldProduct.Caption := 'Produto';
  FieldProduct.Required := not IsOption;
  if IsOption then FieldProduct.Caption := 'Produto (opcional)';
  FieldAdditional.Visible := IsOption;
  CheckIncluded.Visible := IsOption;
  FieldPosition.Visible := not IsGroup;
  // Campos alTop reexibidos voltam pelo Top antigo; reempilha na ordem do .dfm.
  Editor.VertScrollBar.Position := 0;
  Editor.DisableAlign;
  try
    Y := 0;
    for Control in TArray<TControl>.Create(FieldQuestion, AnswersRow, QuantitiesRow, FieldPricing, FieldGroup,
      FieldProduct, FieldAdditional, FieldPosition, CheckIncluded, CheckActive) do
      if Control.Visible then
      begin
        Control.Top := Y;
        Inc(Y, Control.Height + 100);
      end;
  finally
    Editor.EnableAlign;
  end;
end;
procedure TOptionsFrame.KindChange(Sender: TObject);
begin ClearEditor; RefreshClick(nil); end;
procedure TOptionsFrame.NewClick(Sender: TObject);
begin GridRecords.ClearSelection; ClearEditor; end;
procedure TOptionsFrame.SessionChanged;
begin
  GridRecords.ClearRows; FGroups.Clear; FProducts.Clear;
  ComboGroup.Clear; ComboProduct.Clear; ClearEditor;
  RefreshClick(nil);
end;
procedure TOptionsFrame.RefreshClick(Sender: TObject);
begin
  FController.Kind := TOptionKind(ComboKind.ItemIndex);
  FController.Refresh;
end;
procedure TOptionsFrame.ShowRows(const AGroups, AProducts: TArray<TOptionChoice>; const ARows: TJSONArray);
var Choice: TOptionChoice;
begin
  FGroups.Clear; FProducts.Clear; ComboGroup.Clear; ComboProduct.Clear;
  ComboProduct.Items.Add('(sem produto)'); FProducts.Add('');
  for Choice in AGroups do
  begin
    FGroups.Add(Choice.Id); ComboGroup.Items.Add(Choice.Text);
  end;
  for Choice in AProducts do
  begin
    FProducts.Add(Choice.Id); ComboProduct.Items.Add(Choice.Text);
  end;
  GridRecords.SetRows(ARows);
  ClearEditor;
end;
procedure TOptionsFrame.SelectRecord(Sender: TObject);
var Row: TJSONObject;
begin
  Row := GridRecords.FocusedRow;
  if Row = nil then Exit;
  ClearEditor; FId := JsonText(Row, 'id'); FVersion := JsonInt(Row, 'version');
  CheckActive.Checked := JsonBool(Row, 'active');
  if ComboKind.ItemIndex = 0 then
  begin
    EditQuestion.Text := JsonText(Row, 'question');
    EditMinAnswers.Text := JsonText(Row, 'min_answers'); EditMaxAnswers.Text := JsonText(Row, 'max_answers');
    EditMinQuantity.Text := JsonText(Row, 'min_quantity'); EditMaxQuantity.Text := JsonText(Row, 'max_quantity');
    if JsonText(Row, 'pricing') = 'average' then ComboPricing.ItemIndex := 1;
  end
  else
  begin
    ComboGroup.ItemIndex := FGroups.IndexOf(JsonText(Row, 'option_group_id'));
    ComboProduct.ItemIndex := FProducts.IndexOf(JsonText(Row, 'product_id'));
    EditPosition.Text := JsonText(Row, 'position');
    if ComboKind.ItemIndex = 1 then
    begin
      EditQuestion.Text := JsonText(Row, 'description');
      EditAdditional.Text := FormatCents(JsonInt(Row, 'additional_cents'));
      CheckIncluded.Checked := JsonBool(Row, 'included');
    end;
  end;
end;
function TOptionsFrame.Form: TOptionForm;
begin
  Result := Default(TOptionForm);
  Result.Question := EditQuestion.Text;
  Result.MinAnswers := EditMinAnswers.Text; Result.MaxAnswers := EditMaxAnswers.Text;
  Result.MinQuantity := EditMinQuantity.Text; Result.MaxQuantity := EditMaxQuantity.Text;
  Result.AveragePricing := ComboPricing.ItemIndex = 1;
  if ComboGroup.ItemIndex >= 0 then Result.GroupId := FGroups[ComboGroup.ItemIndex];
  if ComboProduct.ItemIndex > 0 then Result.ProductId := FProducts[ComboProduct.ItemIndex];
  Result.Additional := EditAdditional.Text;
  Result.Position := EditPosition.Text;
  Result.Included := CheckIncluded.Checked;
  Result.Active := CheckActive.Checked;
end;
procedure TOptionsFrame.SaveClick(Sender: TObject);
begin
  FController.Kind := TOptionKind(ComboKind.ItemIndex);
  FController.Save(Form, FId, FVersion);
end;
end.
