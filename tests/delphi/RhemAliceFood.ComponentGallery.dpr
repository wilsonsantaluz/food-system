program RhemAliceFood.ComponentGallery;

{$APPTYPE CONSOLE}

// Ferramenta de teste visual dos componentes RhemAlice-Food (não é tela do produto).
// Monta os componentes com dados fictícios, aplica o VCL Style indicado e salva um PNG.
// Uso: RhemAliceFood.ComponentGallery <pasta de estilos> <nome do estilo> <saida.png>

uses
  System.SysUtils, System.Classes, System.JSON, System.IOUtils, Winapi.Windows, Vcl.Forms, Vcl.Controls,
  Vcl.Graphics, Vcl.Themes, Vcl.Styles, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Imaging.pngimage, Vcl.Menus,
  VirtualTrees.Types, VirtualTrees.Header,
  RhemAliceFood.UI.Theme in '..\..\src\delphi\components\RhemAliceFood.UI.Theme.pas',
  RhemAliceFood.UI.Controls in '..\..\src\delphi\components\RhemAliceFood.UI.Controls.pas',
  RhemAliceFood.UI.ImagePicker in '..\..\src\delphi\components\RhemAliceFood.UI.ImagePicker.pas',
  RhemAliceFood.UI.DataGrid in '..\..\src\delphi\components\RhemAliceFood.UI.DataGrid.pas';


function PrintWindow(AWnd: HWND; ADC: HDC; AFlags: UINT): BOOL; stdcall; external user32;

function AddColumn(const AGrid: TRhemDataGrid; const ACaption, AField: string; const AKind: TRhemColumnKind;
  const AWidth: Integer; const AAlign: TAlignment = taLeftJustify): TRhemGridColumn;
begin
  Result := AGrid.Header.Columns.Add as TRhemGridColumn;
  Result.Text := ACaption;
  Result.FieldName := AField;
  Result.Kind := AKind;
  Result.Width := AWidth;
  Result.Alignment := AAlign;
end;

procedure Capture(const AForm: TForm; const AFile: string);
var Bitmap: TBitmap; Png: TPngImage; DC: HDC;
begin
  Bitmap := TBitmap.Create;
  Png := TPngImage.Create;
  try
    Bitmap.SetSize(AForm.ClientWidth, AForm.ClientHeight);
    DC := GetDC(AForm.Handle); // pixels visíveis da área cliente (janela em primeiro plano)
    try
      BitBlt(Bitmap.Canvas.Handle, 0, 0, Bitmap.Width, Bitmap.Height, DC, 0, 0, SRCCOPY);
    finally
      ReleaseDC(AForm.Handle, DC);
    end;
    Png.Assign(Bitmap);
    Png.SaveToFile(AFile);
  finally
    Png.Free;
    Bitmap.Free;
  end;
end;

var
  Form: TForm; Page, Card, Side: TRhemCard; Grid: TRhemDataGrid; Search: TRhemSearchBox; Tabs, Status: TRhemTabBar;
  Pager: TRhemPagination; Bar, Toolbar: TPanel; Button: TRhemButton; Field: TRhemFormField; Edit: TEdit;
  Rows: TJSONArray; Column: TRhemGridColumn; Picker: TRhemImagePicker; Combo: TComboBox; Check: TCheckBox;
  StyleFile, Arg: string; Info: TStyleInfo; Menu: TPopupMenu; I: Integer;
  Names: array of string;
begin
  try
  Application.Initialize;
  for StyleFile in TDirectory.GetFiles(ParamStr(1), '*.vsf') do
    if TStyleManager.IsValidStyle(StyleFile, Info) then TStyleManager.LoadFromFile(StyleFile);
  if not TStyleManager.TrySetStyle(ParamStr(2), False) then
    raise Exception.Create('Estilo indisponível: ' + ParamStr(2));
  Application.CreateForm(TForm, Form);
  Form.Caption := 'RhemAlice-Food - galeria de componentes';
  Form.Font.Name := 'Segoe UI';
  Form.SetBounds(0, 0, 1280, 760);
  Form.Position := poDesigned;

  Page := TRhemCard.Create(Form); Page.Parent := Form; Page.Align := alClient; Page.Variant := cvPage;
  Page.Padding.SetBounds(24, 20, 24, 20);
  Page.Title := 'Ambientes'; Page.Description := 'Gerencie os espaços do estabelecimento.';

  Tabs := TRhemTabBar.Create(Form); Tabs.Parent := Page; Tabs.Align := alTop; Tabs.Height := 44;
  Tabs.Tabs.CommaText := 'Ambientes,Mesas,"Mapa do salão"';
  Tabs.TabIcons.CommaText := 'layers,seat,map';

  Side := TRhemCard.Create(Form); Side.Parent := Page; Side.Align := alRight; Side.Width := 340;
  Side.AlignWithMargins := True; Side.Margins.SetBounds(16, 16, 0, 0);
  Side.Title := 'Dados do ambiente'; Side.Description := 'Campos obrigatórios marcados com *';
  Field := TRhemFormField.Create(Form); Field.Parent := Side; Field.Align := alTop; Field.Caption := 'Nome do ambiente';
  Field.Required := True; Field.AlignWithMargins := True; Field.Margins.SetBounds(0, 0, 0, 12);
  Edit := TEdit.Create(Form); Edit.Parent := Field; Edit.Text := 'Salão principal';
  Field := TRhemFormField.Create(Form); Field.Parent := Side; Field.Align := alTop; Field.Top := 200;
  Field.Caption := 'Ordem de exibição'; Field.Description := 'Menor número aparece primeiro.';
  Field.AlignWithMargins := True; Field.Margins.SetBounds(0, 0, 0, 12);
  Edit := TEdit.Create(Form); Edit.Parent := Field; Edit.Text := '1';
  Field := TRhemFormField.Create(Form); Field.Parent := Side; Field.Align := alTop; Field.Top := 400;
  Field.Caption := 'Tipo'; Field.AlignWithMargins := True; Field.Margins.SetBounds(0, 0, 0, 12);
  Combo := TComboBox.Create(Form); Combo.Parent := Field; Combo.Style := csDropDownList; Combo.Items.Text := 'Interno';
  Combo.ItemIndex := 0;
  Field := TRhemFormField.Create(Form); Field.Parent := Side; Field.Align := alTop; Field.Top := 500;
  Field.Caption := 'Código'; Field.ErrorText := 'Código já utilizado por outro ambiente.';
  Field.AlignWithMargins := True; Field.Margins.SetBounds(0, 0, 0, 12);
  Edit := TEdit.Create(Form); Edit.Parent := Field; Edit.Text := 'AMB-001';
  Check := TCheckBox.Create(Form); Check.Parent := Side; Check.Align := alTop; Check.Top := 600; Check.Caption := 'Ambiente ativo';
  Check.Checked := True;
  Bar := TPanel.Create(Form); Bar.Parent := Side; Bar.Align := alBottom; Bar.Height := 40; Bar.BevelOuter := bvNone;
  Bar.ShowCaption := False; Bar.ParentBackground := False; Bar.StyleElements := []; Bar.Color := Side.SurfaceColor;
  Button := TRhemButton.Create(Form); Button.Parent := Bar; Button.Align := alRight; Button.Kind := bkPrimary;
  Button.Caption := 'Salvar'; Button.IconName := 'save'; Button.Width := 120;
  Button := TRhemButton.Create(Form); Button.Parent := Bar; Button.Align := alRight; Button.Kind := bkGhost;
  Button.Caption := 'Cancelar'; Button.IconName := 'x'; Button.Width := 110;
  Picker := TRhemImagePicker.Create(Form); Picker.Parent := Side; Picker.Align := alClient;
  Picker.AlignWithMargins := True; Picker.Margins.SetBounds(0, 8, 0, 8);

  Card := TRhemCard.Create(Form); Card.Parent := Page; Card.Align := alClient; Card.AlignWithMargins := True;
  Card.Margins.SetBounds(0, 16, 0, 0); Card.Padding.SetBounds(1, 12, 1, 1);
  Toolbar := TPanel.Create(Form); Toolbar.Parent := Card; Toolbar.Align := alTop; Toolbar.Height := 52;
  Toolbar.BevelOuter := bvNone; Toolbar.ShowCaption := False; Toolbar.ParentBackground := False;
  Toolbar.StyleElements := []; Toolbar.Color := Card.SurfaceColor; Toolbar.Padding.SetBounds(16, 4, 16, 12);
  Search := TRhemSearchBox.Create(Form); Search.Parent := Toolbar; Search.Align := alLeft; Search.Width := 280;
  Search.TextHint := 'Pesquisar ambientes...';
  Status := TRhemTabBar.Create(Form); Status.Parent := Toolbar; Status.Align := alLeft; Status.Width := 250;
  Status.AlignWithMargins := True; Status.Margins.SetBounds(12, 0, 0, 0); Status.Style := tsSegmented;
  Status.Tabs.CommaText := 'Todos,Ativos,Inativos';
  Names := ['download', 'columns', 'filter', 'refresh'];
  for I := 0 to High(Names) do
  begin
    Button := TRhemButton.Create(Form); Button.Parent := Toolbar; Button.Align := alRight; Button.IconOnly := True;
    Button.IconName := Names[I]; Button.Caption := Names[I]; Button.Width := 36; Button.AlignWithMargins := True;
    Button.Margins.SetBounds(8, 0, 0, 0);
  end;
  Button := TRhemButton.Create(Form); Button.Parent := Toolbar; Button.Align := alRight; Button.Kind := bkPrimary;
  Button.Caption := 'Novo ambiente'; Button.IconName := 'plus'; Button.Width := 150; Button.AlignWithMargins := True;
  Button.Margins.SetBounds(8, 0, 0, 0);

  Pager := TRhemPagination.Create(Form); Pager.Parent := Card; Pager.Align := alBottom; Pager.Height := 48;
  Grid := TRhemDataGrid.Create(Form); Grid.Parent := Card; Grid.Align := alClient;
  Grid.SearchBox := Search; Grid.Pagination := Pager; Grid.StatusTabs := Status; Grid.MultiSelect := True;
  Menu := TPopupMenu.Create(Form); Menu.Items.Add(NewItem('Editar', 0, False, True, nil, 0, 'MenuEdit'));
  Grid.RowActions := Menu;
  Column := AddColumn(Grid, '', '', ckSelect, 48);
  Column := AddColumn(Grid, 'Ambiente', 'name', ckTwoLine, 260); Column.SecondaryField := 'code';
  AddColumn(Grid, 'Mesas', 'tables', ckNumber, 90, taRightJustify);
  AddColumn(Grid, 'Ticket médio', 'ticket_cents', ckMoney, 130, taRightJustify);
  AddColumn(Grid, 'Atualizado em', 'updated_at', ckDate, 130);
  AddColumn(Grid, 'Situação', 'active', ckStatus, 120);
  AddColumn(Grid, '', '', ckActions, 56);
  Grid.Header.AutoSizeIndex := 1;
  Grid.Header.Options := Grid.Header.Options + [hoAutoResize];
  if ParamStr(4) = 'search' then Search.Text := 'Sal';
  Arg := ParamStr(4);
  Rows := TJSONObject.ParseJSONValue(
    '[{"id":"1","name":"Salão principal","code":"AMB-001","tables":24,"ticket_cents":8750,"updated_at":"2026-11-20T15:00:00Z","active":true},' +
    '{"id":"2","name":"Praça de alimentação","code":"AMB-002","tables":18,"ticket_cents":4590,"updated_at":"2026-11-18T12:00:00Z","active":true},' +
    '{"id":"3","name":"Varanda externa","code":"AMB-003","tables":12,"ticket_cents":6120,"updated_at":"2026-11-02T18:30:00Z","active":true},' +
    '{"id":"4","name":"Espaço VIP","code":"AMB-004","tables":8,"ticket_cents":15800,"updated_at":"2026-10-28T21:10:00Z","active":true},' +
    '{"id":"5","name":"Salão de eventos","code":"AMB-005","tables":16,"ticket_cents":null,"updated_at":"2026-09-12T10:00:00Z","active":false}]') as TJSONArray;
  try
    if Arg <> 'empty' then Grid.SetRows(Rows);
  finally
    Rows.Free;
  end;
  WriteLn('after SetRows: nodes=', Grid.Perform(CM_RHEMGRIDINFO, 0, 0), ' view=', Grid.Model.ViewCount, ' rows=', Grid.Model.Rows.Count);
  if Arg = 'error' then Grid.ShowError('A API local não respondeu (tempo esgotado).');
  Form.FormStyle := fsStayOnTop;
  Form.Show;
  SetForegroundWindow(Form.Handle);
  WriteLn('after Show: nodes=', Grid.Perform(CM_RHEMGRIDINFO, 0, 0), ' view=', Grid.Model.ViewCount, ' rows=', Grid.Model.Rows.Count, ' edit=', Search.Edit.BoundsRect.Left, ',', Search.Edit.BoundsRect.Top, ',', Search.Edit.Width, 'x', Search.Edit.Height, ' vis=', Search.Edit.Visible);
  WriteLn('col0 w=', Grid.Header.Columns[0].Width, ' vis=', coVisible in Grid.Header.Columns[0].Options, ' kind=', Ord(TRhemGridColumn(Grid.Header.Columns[0]).Kind), ' editwnd=', IsWindowVisible(Search.Edit.Handle), ' parent=', Search.Edit.Parent = Search);
  Grid.SelectById('2');
  for I := 1 to 20 do begin Application.ProcessMessages; Sleep(40); end;
  Capture(Form, ParamStr(3));
  WriteLn('ok ', ParamStr(3));
  except
    on E: Exception do begin WriteLn(ErrOutput, E.ClassName, ': ', E.Message); ExitCode := 1; end;
  end;
end.
