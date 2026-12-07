unit RhemAliceFood.Desktop.Catalog.OptionsFrame;
interface
uses System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.UI.Controls, RhemAliceFood.UI.DataGrid;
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
    FRunner: TApiRunner;
    FRows: TJSONArray;
    FGroups, FProducts: TStringList;
    FId: string;
    FVersion: Integer;
    function Route: string;
    procedure ClearEditor;
    procedure SetBusy(const AValue: Boolean);
    function BuildBody: TJSONObject;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure ApplyTheme;
    procedure AttachSession(ASession: TDesktopSession);
    procedure SessionChanged;
  end;
implementation
{$R *.dfm}
uses RhemAliceFood.Desktop.Core.Palette;

function ListAll(const AClient: TApiClient; const AToken, APath: string): TJSONArray;
var Page, Size, Total: Int64; Data: TJSONObject; Value: TJSONValue;
begin
  Result := TJSONArray.Create;
  try
    Page := 1;
    repeat
      Data := AClient.Get(AToken, APath + '?page_size=100&page=' + IntToStr(Page));
      try
        Size := 0;
        for Value in Data.GetValue('data') as TJSONArray do
        begin Result.AddElement(TJSONValue(Value.Clone)); Inc(Size); end;
        Total := JsonInt(Data.GetValue('meta') as TJSONObject, 'total');
      finally Data.Free; end;
      Inc(Page);
    until (Size = 0) or (Result.Count >= Total);
  except Result.Free; raise; end;
end;

constructor TOptionsFrame.Create(AOwner: TComponent);
begin
  inherited;
  FRunner := TApiRunner.Create(Self);
  FGroups := TStringList.Create; FProducts := TStringList.Create;
  ClearEditor;
  ApplyTheme;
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
  FRunner.Free;
  FRows.Free; FGroups.Free; FProducts.Free;
  inherited;
end;
procedure TOptionsFrame.AttachSession(ASession: TDesktopSession);
begin FSession := ASession; end;
function TOptionsFrame.Route: string;
begin
  case ComboKind.ItemIndex of
    1: Result := 'option-group-items';
    2: Result := 'product-option-groups';
  else Result := 'option-groups'; end;
end;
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
  FreeAndNil(FRows); GridRecords.ClearRows; FGroups.Clear; FProducts.Clear;
  ComboGroup.Clear; ComboProduct.Clear; ClearEditor;
  if not FRunner.Busy then RefreshClick(nil);
end;
procedure TOptionsFrame.RefreshClick(Sender: TObject);
var Token, Base, Resource: string; Client: TApiClient;
begin
  if (FSession = nil) or (FSession.Token = '') or (FSession.CompanyId = '') or FRunner.Busy then Exit;
  Token := FSession.Token; Client := FSession.Client;
  Base := '/v1/companies/' + FSession.CompanyId + '/'; Resource := Route;
  SetBusy(True);
  GridRecords.ShowLoading('Carregando cadastros...');
  FRunner.Run(
    function: TJSONValue
    var Data: TJSONObject;
    begin
      Data := TJSONObject.Create;
      try
        Data.AddPair('groups', ListAll(Client, Token, Base + 'option-groups'));
        Data.AddPair('products', ListAll(Client, Token, Base + 'products'));
        Data.AddPair('rows', ListAll(Client, Token, Base + Resource));
        Result := Data;
      except Data.Free; raise; end;
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    var Value: TJSONValue; Data, Row: TJSONObject; Text, Detail: string; Index: Integer;
    begin
      SetBusy(False);
      if (Token <> FSession.Token) or (Base <> '/v1/companies/' + FSession.CompanyId + '/') then
      begin SessionChanged; Exit; end;
      if AError <> '' then
      begin
        LabelMessage.Caption := AError;
        GridRecords.ShowError(AError);
        Exit;
      end;
      Data := AResult as TJSONObject;
      FGroups.Clear; FProducts.Clear; ComboGroup.Clear; ComboProduct.Clear;
      ComboProduct.Items.Add('(sem produto)'); FProducts.Add('');
      for Value in Data.GetValue('groups') as TJSONArray do
      begin
        Row := Value as TJSONObject;
        FGroups.Add(JsonText(Row, 'id')); ComboGroup.Items.Add(JsonText(Row, 'question'));
      end;
      for Value in Data.GetValue('products') as TJSONArray do
      begin
        Row := Value as TJSONObject;
        FProducts.Add(JsonText(Row, 'id'));
        ComboProduct.Items.Add(JsonText(Row, 'code') + ' - ' + JsonText(Row, 'description'));
      end;
      FreeAndNil(FRows); FRows := TJSONArray(Data.GetValue('rows').Clone);
      for Value in FRows do
      begin
        Row := Value as TJSONObject;
        Text := JsonText(Row, 'question');
        if Resource = 'option-group-items' then Text := JsonText(Row, 'description');
        if Resource = 'product-option-groups' then
        begin
          Text := JsonText(Row, 'product_id');
          if FProducts.IndexOf(Text) >= 0 then Text := ComboProduct.Items[FProducts.IndexOf(Text)];
          if FGroups.IndexOf(JsonText(Row, 'option_group_id')) >= 0 then
            Text := Text + ' / ' + ComboGroup.Items[FGroups.IndexOf(JsonText(Row, 'option_group_id'))];
        end;
        if Resource = 'option-groups' then
          Detail := Format('%d a %d respostas; %d a %d un.', [JsonInt(Row, 'min_answers'),
            JsonInt(Row, 'max_answers'), JsonInt(Row, 'min_quantity'), JsonInt(Row, 'max_quantity')])
        else if Resource = 'option-group-items' then
        begin
          Detail := 'Adicional R$ ' + FormatCents(JsonInt(Row, 'additional_cents'));
          if JsonBool(Row, 'included') then Detail := 'Incluso';
          Index := FGroups.IndexOf(JsonText(Row, 'option_group_id'));
          if Index >= 0 then Detail := ComboGroup.Items[Index] + ' / ' + Detail;
        end
        else
          Detail := 'Ordem ' + JsonText(Row, 'position');
        Row.AddPair('display_name', Text);
        Row.AddPair('display_detail', Detail);
      end;
      GridRecords.SetRows(FRows);
      ClearEditor; LabelMessage.Caption := Format('%d registro(s).', [FRows.Count]);
    end);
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
function TOptionsFrame.BuildBody: TJSONObject;
var Cents, Number: Int64;
  procedure IntField(const AName: string; const AEdit: TEdit);
  begin
    if not TryStrToInt64(Trim(AEdit.Text), Number) then raise EConvertError.Create('Informe um inteiro: ' + AName);
    Result.AddPair(AName, TJSONNumber.Create(Number));
  end;
begin
  Result := TJSONObject.Create;
  try
    Result.AddPair('active', TJSONBool.Create(CheckActive.Checked));
    if ComboKind.ItemIndex = 0 then
    begin
      Result.AddPair('question', Trim(EditQuestion.Text));
      IntField('min_answers', EditMinAnswers); IntField('max_answers', EditMaxAnswers);
      IntField('min_quantity', EditMinQuantity); IntField('max_quantity', EditMaxQuantity);
      if ComboPricing.ItemIndex = 1 then Result.AddPair('pricing', 'average')
      else Result.AddPair('pricing', 'additional');
    end
    else
    begin
      if ComboGroup.ItemIndex < 0 then raise EConvertError.Create('Escolha a pergunta.');
      Result.AddPair('option_group_id', FGroups[ComboGroup.ItemIndex]);
      if ComboProduct.ItemIndex > 0 then Result.AddPair('product_id', FProducts[ComboProduct.ItemIndex])
      else if ComboKind.ItemIndex = 2 then raise EConvertError.Create('Escolha o produto.');
      IntField('position', EditPosition);
      if ComboKind.ItemIndex = 1 then
      begin
        Result.AddPair('description', Trim(EditQuestion.Text));
        if not ParseCents(EditAdditional.Text, Cents) then raise EConvertError.Create('Valor adicional invalido.');
        Result.AddPair('additional_cents', TJSONNumber.Create(Cents));
        Result.AddPair('included', TJSONBool.Create(CheckIncluded.Checked));
      end;
    end;
  except Result.Free; raise; end;
end;
procedure TOptionsFrame.SaveClick(Sender: TObject);
var Body: TJSONObject; Text, Token, Path, Company: string; Version: Integer; Client: TApiClient;
begin
  if (FSession = nil) or (FSession.Token = '') or (FSession.CompanyId = '') or FRunner.Busy then Exit;
  try
    Body := BuildBody;
    try Text := Body.ToJSON; finally Body.Free; end;
  except on E: EConvertError do begin LabelMessage.Caption := E.Message; Exit; end; end;
  Token := FSession.Token; Client := FSession.Client; Company := FSession.CompanyId;
  Path := '/v1/companies/' + Company + '/' + Route;
  Version := FVersion;
  if FId <> '' then Path := Path + '/' + FId;
  SetBusy(True);
  FRunner.Run(
    function: TJSONValue
    begin
      if Version < 0 then Result := Client.Post(Token, Path, Text)
      else Result := Client.Put(Token, Path, Text, Version);
    end,
    procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
    begin
      SetBusy(False);
      if (Token <> FSession.Token) or (Company <> FSession.CompanyId) then begin SessionChanged; Exit; end;
      if AError <> '' then begin LabelMessage.Caption := AError; Exit; end;
      RefreshClick(nil);
    end);
end;
end.
