unit RhemAliceFood.CrudActions.Tests;

interface

uses DUnitX.TestFramework;

type
  [TestFixture]
  TCrudActionsTests = class
  public
    [Test] procedure ValuesReturnToCleanStateAndCancelAlwaysCloses;
    [Test] procedure FailedSaveRetainsValuesAndPreventsDuplicateWrites;
    [Test] procedure ReadRunnerRunsTheLatestRequestInsteadOfDroppingIt;
    [Test] procedure LateSaveDoesNotCloseNextEditor;
    [Test] procedure DesignedEditorsWireChangeEvents;
    [Test] procedure TerminalAndStationDialogsTrackChanges;
    [Test] procedure LoadingUncheckedPermissionsDoesNotChangeState;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils, System.Classes, System.JSON, System.SyncObjs,
  Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.CheckLst,
  RhemAliceFood.Desktop.Core.Crud, RhemAliceFood.Desktop.Core.Api,
  RhemAliceFood.Desktop.Shell.Main, RhemAliceFood.Desktop.SelfService.TerminalEditForm, RhemAliceFood.Desktop.Printing.StationForm,
  RhemAliceFood.Desktop.Core.SessionClient, RhemAliceFood.Desktop.Core.Http,
  RhemAliceFood.UI.Controls, RhemAliceFood.UI.DataGrid;

type
  TControlledTransport = class(TInterfacedObject, IAdminTransport)
  public
    Started, ReleaseWrite: TEvent;
    Writes: Integer;
    FailWrite: Boolean;
    constructor Create;
    destructor Destroy; override;
    function Send(const ARequest: TAdminRequest): THttpResult;
  end;

  TEditorFixture = class
  public
    Host: TForm;
    Session: TDesktopSession;
    Transport: TControlledTransport;
    Controller: TGridCrudController;
    Editor: TRhemCard;
    NameEdit: TEdit;
    Active: TCheckBox;
    SaveButton, CancelButton: TRhemButton;
    Status: string;
    constructor Create;
    destructor Destroy; override;
    procedure Changed(Sender: TObject);
    procedure WaitForIdle;
  end;

constructor TControlledTransport.Create;
begin
  inherited;
  Started := TEvent.Create(nil, True, False, '');
  ReleaseWrite := TEvent.Create(nil, True, False, '');
end;

destructor TControlledTransport.Destroy;
begin
  Started.Free; ReleaseWrite.Free;
  inherited;
end;

function TControlledTransport.Send(const ARequest: TAdminRequest): THttpResult;
begin
  Result := Default(THttpResult);
  Result.ContentType := 'application/json';
  if ARequest.Method = 'GET' then
  begin
    Result.StatusCode := 200;
    Result.Content := '{"data":[{"id":"row","version":2,"name":"Saved","active":true}],"meta":{"total":1}}';
    Exit;
  end;
  TInterlocked.Increment(Writes);
  Started.SetEvent;
  if ReleaseWrite.WaitFor(5000) <> wrSignaled then raise Exception.Create('Fixture write timeout');
  if FailWrite then
  begin
    Result.StatusCode := 500; Result.Content := '{"error":"fixture_write_failure"}';
  end
  else
  begin
    if ARequest.Method = 'POST' then Result.StatusCode := 201 else Result.StatusCode := 200;
    Result.Content := '{"id":"row","version":2,"name":"Saved","active":true}';
  end;
end;

constructor TEditorFixture.Create;
var Grid: TRhemDataGrid; Rows: TJSONArray;
begin
  inherited;
  Host := TForm.CreateNew(nil);
  Transport := TControlledTransport.Create;
  Session := TDesktopSession.Create(TApiClient.Create(Transport, 8080));
  Session.SignedIn(StringOfChar('a', 64), TJSONObject.ParseJSONValue('{"companies":[]}') as TJSONObject);
  Editor := TRhemCard.Create(Host); Editor.Parent := Host;
  NameEdit := TEdit.Create(Host); NameEdit.Parent := Editor; NameEdit.OnChange := Changed;
  Active := TCheckBox.Create(Host); Active.Parent := Editor; Active.OnClick := Changed;
  SaveButton := TRhemButton.Create(Host); SaveButton.Parent := Editor;
  CancelButton := TRhemButton.Create(Host); CancelButton.Parent := Editor;
  Grid := TRhemDataGrid.Create(Host); Grid.Parent := Host;
  Rows := TJSONObject.ParseJSONValue('[{"id":"row","version":1,"name":"Original","active":true}]') as TJSONArray;
  try Grid.SetRows(Rows, 1); finally Rows.Free; end;
  Grid.SelectById('row');
  Controller := TGridCrudController.Create(Host);
  Controller.Session := Session; Controller.Grid := Grid; Controller.Editor := Editor;
  Controller.SaveButton := SaveButton; Controller.CancelButton := CancelButton;
  Controller.OnPath := function: string begin Result := '/v1/fixture'; end;
  Controller.OnEditorState := function: string begin Result := CaptureEditorState([NameEdit, Active]); end;
  Controller.OnClear := procedure begin NameEdit.Clear; Active.Checked := True; end;
  Controller.OnLoad := procedure(Row: TJSONObject)
    begin NameEdit.Text := JsonText(Row, 'name'); Active.Checked := JsonBool(Row, 'active'); end;
  Controller.OnBuild := function: TJSONObject
    begin
      if Trim(NameEdit.Text) = '' then raise EInputError.Create('name required');
      Result := TJSONObject.Create.AddPair('name', Trim(NameEdit.Text));
    end;
  Controller.OnStatus := procedure(Text: string) begin Status := Text; end;
end;

destructor TEditorFixture.Destroy;
begin
  Transport.ReleaseWrite.SetEvent;
  Host.Free;
  Session.Free;
  inherited;
end;

procedure TEditorFixture.Changed(Sender: TObject);
begin
  if Controller <> nil then Controller.UpdateActions;
end;

procedure TEditorFixture.WaitForIdle;
var Limit: UInt64;
begin
  Limit := GetTickCount64 + 5000;
  while Controller.Busy and (GetTickCount64 < Limit) do
  begin Application.ProcessMessages; TThread.Sleep(5); end;
  Assert.IsFalse(Controller.Busy, 'Fixture operation timed out');
end;

procedure TCrudActionsTests.ValuesReturnToCleanStateAndCancelAlwaysCloses;
var F: TEditorFixture;
begin
  F := TEditorFixture.Create;
  try
    F.Controller.EditRecord;
    Assert.IsFalse(F.SaveButton.Enabled); Assert.IsTrue(F.CancelButton.Enabled);
    F.NameEdit.Text := 'Changed'; Assert.IsTrue(F.SaveButton.Enabled);
    F.NameEdit.Text := ' Original '; Assert.IsFalse(F.SaveButton.Enabled);
    F.Active.Checked := False; Assert.IsTrue(F.SaveButton.Enabled);
    F.Active.Checked := True; Assert.IsFalse(F.SaveButton.Enabled);
    F.Controller.Save; Assert.AreEqual(0, F.Transport.Writes);
    F.Controller.Cancel; Assert.IsFalse(F.Editor.Visible);
    F.Controller.NewRecord;
    Assert.IsFalse(F.SaveButton.Enabled); Assert.IsTrue(F.CancelButton.Enabled);
    F.NameEdit.Text := 'New'; Assert.IsTrue(F.SaveButton.Enabled);
    F.NameEdit.Clear; Assert.IsFalse(F.SaveButton.Enabled);
    F.Controller.Cancel; Assert.IsFalse(F.Editor.Visible);
  finally F.Free; end;
end;

procedure TCrudActionsTests.FailedSaveRetainsValuesAndPreventsDuplicateWrites;
var F: TEditorFixture;
begin
  F := TEditorFixture.Create;
  try
    F.Controller.EditRecord;
    F.NameEdit.Clear;
    F.Controller.Save; Assert.Contains(F.Status, 'name required');
    Assert.AreEqual(0, F.Transport.Writes); Assert.IsTrue(F.CancelButton.Enabled);
    F.NameEdit.Text := 'Retry'; F.Transport.FailWrite := True;
    F.Controller.Save;
    Assert.AreEqual(Ord(wrSignaled), Ord(F.Transport.Started.WaitFor(2000)));
    Assert.IsFalse(F.SaveButton.Enabled); Assert.IsTrue(F.CancelButton.Enabled);
    F.Controller.Save; Assert.AreEqual(1, F.Transport.Writes);
    F.Transport.ReleaseWrite.SetEvent; F.WaitForIdle;
    Assert.AreEqual('Retry', F.NameEdit.Text);
    Assert.IsTrue(F.Editor.Visible); Assert.IsTrue(F.SaveButton.Enabled);
    Assert.Contains(F.Status, 'fixture_write_failure');
    F.Transport.FailWrite := False; F.Controller.Save; F.WaitForIdle;
    Assert.IsFalse(F.Editor.Visible); Assert.AreEqual(2, F.Transport.Writes);
  finally F.Free; end;
end;

procedure TCrudActionsTests.ReadRunnerRunsTheLatestRequestInsteadOfDroppingIt;
var
  Runner: TApiRunner;
  Seen: string;

  function Ask(const ABranch: string): Boolean;
  var Branch: string;
  begin
    Branch := ABranch;
    Result := Runner.Run(
      function: TJSONValue
      begin
        Sleep(30);
        Result := TJSONString.Create(Branch);
      end,
      procedure(const AResult: TJSONValue; const AError: string; const AStatus: Integer)
      begin
        Seen := Seen + AResult.Value;
      end);
  end;

begin
  Runner := TApiRunner.Create(nil);
  try
    Runner.KeepLatest := True;
    // Três trocas de filial seguidas: a primeira já saiu, a última precisa chegar.
    Assert.IsTrue(Ask('A'));
    Assert.IsTrue(Ask('B'));
    Assert.IsTrue(Ask('C'));
    for var I := 1 to 400 do
    begin
      Application.ProcessMessages;
      if Seen = 'AC' then Break;
      TThread.Sleep(5);
    end;
    Assert.AreEqual('AC', Seen);
  finally Runner.Free; end;
end;

procedure TCrudActionsTests.LateSaveDoesNotCloseNextEditor;
var F: TEditorFixture;
begin
  F := TEditorFixture.Create;
  try
    F.Controller.EditRecord; F.NameEdit.Text := 'First edit'; F.Controller.Save;
    Assert.AreEqual(Ord(wrSignaled), Ord(F.Transport.Started.WaitFor(2000)));
    F.Controller.Cancel; Assert.IsFalse(F.Editor.Visible);
    F.Controller.NewRecord; F.NameEdit.Text := 'Second edit';
    Assert.IsTrue(F.CancelButton.Enabled); Assert.IsFalse(F.SaveButton.Enabled);
    F.Transport.ReleaseWrite.SetEvent; F.WaitForIdle;
    Assert.IsTrue(F.Editor.Visible); Assert.AreEqual('Second edit', F.NameEdit.Text);
    Assert.IsTrue(F.SaveButton.Enabled); Assert.IsTrue(F.Controller.IsNew);
    F.Controller.Cancel; F.WaitForIdle;
    Assert.IsFalse(F.Editor.Visible);
    Assert.IsTrue(F.Controller.Grid.SelectById('row'));
  finally F.Free; end;
end;

procedure TCrudActionsTests.DesignedEditorsWireChangeEvents;
var Form: TMainForm; Frame: TFrame; Component: TComponent; Controller: TGridCrudController;
  Count, Fields: Integer; Session: TDesktopSession; Page: IDesktopPage;

  procedure CheckFields(Parent: TWinControl);
  var I: Integer; Control: TControl; Original: string; WasChecked: Boolean;
  begin
    for I := 0 to Parent.ControlCount - 1 do
    begin
      Control := Parent.Controls[I];
      if (Control is TEdit) and Control.Enabled and Assigned(TEdit(Control).OnChange) then
      begin
        Original := TEdit(Control).Text;
        TEdit(Control).Text := '17';
        if Original = '17' then TEdit(Control).Text := '18';
        Assert.IsTrue(Controller.SaveButton.Enabled, Frame.Name + '.' + Control.Name);
        TEdit(Control).Text := Original;
        Assert.IsFalse(Controller.SaveButton.Enabled, 'Restore ' + Control.Name);
        Inc(Fields);
      end
      else if (Control is TCheckBox) and Control.Enabled and Assigned(TCheckBox(Control).OnClick) then
      begin
        WasChecked := TCheckBox(Control).Checked;
        TCheckBox(Control).Checked := not WasChecked;
        Assert.IsTrue(Controller.SaveButton.Enabled, Frame.Name + '.' + Control.Name);
        TCheckBox(Control).Checked := WasChecked;
        Assert.IsFalse(Controller.SaveButton.Enabled, 'Restore ' + Control.Name);
        Inc(Fields);
      end;
      if Control is TWinControl then CheckFields(TWinControl(Control));
    end;
  end;

begin
  Form := TMainForm.Create(nil);
  Session := TDesktopSession.Create(TApiClient.Create(TControlledTransport.Create, 8080));
  try
    Session.SignedIn(StringOfChar('a', 64), TJSONObject.ParseJSONValue('{"companies":[]}') as TJSONObject);
    Session.SelectContext('fixture-company', 'fixture-establishment');
    Count := 0; Fields := 0;
    for Frame in [TFrame(Form.Catalog), TFrame(Form.Floor), TFrame(Form.Menus),
      TFrame(Form.Organization), TFrame(Form.Printing), TFrame(Form.Users), TFrame(Form.Customers)] do
    begin
      Assert.IsTrue(Supports(Frame, IDesktopPage, Page));
      Page.AttachSession(Session);
      for Component in Frame do
        if Component is TGridCrudController then
        begin
          Controller := TGridCrudController(Component);
          if Controller.Editor = nil then Continue; // Terminais usam diálogo independente.
          Assert.IsTrue(Assigned(Controller.OnEditorState), Frame.Name);
          Controller.NewRecord;
          Assert.IsTrue(Controller.CancelButton.Enabled, Frame.Name);
          Assert.IsFalse(Controller.SaveButton.Enabled, Frame.Name);
          Assert.AreEqual(Ord(bkSecondary), Ord(TRhemButton(Controller.CancelButton).Kind));
          Assert.IsTrue(Controller.CancelButton.Margins.Right >= 12);
          CheckFields(Controller.Editor);
          Controller.Cancel;
          Assert.IsFalse(Controller.Editor.Visible);
          Inc(Count);
        end;
    end;
    Assert.AreEqual(18, Count);
    Assert.IsTrue(Fields >= 35, 'Persistent fields must be wired in the actual DFM resources');
  finally Form.Free; Session.Free; end;
end;

procedure TCrudActionsTests.TerminalAndStationDialogsTrackChanges;
var Terminal: TTerminalEditForm; Station: TStationForm;
begin
  Terminal := TTerminalEditForm.Create(nil);
  try
    Terminal.EditTerminalName.Text := 'Tablet QA';
    Terminal.CheckTerminalActive.Checked := True;
    Terminal.Show;
    Assert.IsFalse(Terminal.ButtonSave.Enabled); Assert.IsTrue(Terminal.ButtonCancel.Enabled);
    Terminal.EditTerminalName.Text := 'Tablet changed'; Assert.IsTrue(Terminal.ButtonSave.Enabled);
    Terminal.EditTerminalName.Text := ' Tablet QA '; Assert.IsFalse(Terminal.ButtonSave.Enabled);
    Terminal.CheckTerminalActive.Checked := False; Assert.IsTrue(Terminal.ButtonSave.Enabled);
    Terminal.CheckTerminalActive.Checked := True; Assert.IsFalse(Terminal.ButtonSave.Enabled);
  finally Terminal.Free; end;
  Station := TStationForm.Create(nil);
  try
    Station.EditServer.Text := 'http://127.0.0.1:8080';
    Station.ComboPrinter.Items.Add('Printer QA'); Station.ComboPrinter.ItemIndex := 0;
    Station.Show;
    Assert.IsFalse(Station.ButtonSave.Enabled); Assert.IsTrue(Station.ButtonCancel.Enabled);
    Station.EditServer.Text := 'http://127.0.0.1:8090'; Assert.IsTrue(Station.ButtonSave.Enabled);
    Station.EditServer.Text := 'http://127.0.0.1:8080'; Assert.IsFalse(Station.ButtonSave.Enabled);
  finally Station.Free; end;
end;

procedure TCrudActionsTests.LoadingUncheckedPermissionsDoesNotChangeState;
var Host: TForm; Permissions: TCheckListBox; Number: TEdit; Original: string;
begin
  Host := TForm.CreateNew(nil);
  try
    Permissions := TCheckListBox.Create(Host); Permissions.Parent := Host;
    Number := TEdit.Create(Host); Number.Parent := Host; Number.NumbersOnly := True; Number.Text := '4';
    Original := CaptureEditorState([Permissions, Number]);
    Permissions.Items.Add('Read'); Permissions.Items.Add('Write');
    Number.Text := '04';
    Assert.AreEqual(Original, CaptureEditorState([Permissions, Number]));
    Permissions.Checked[1] := True;
    Assert.AreNotEqual(Original, CaptureEditorState([Permissions, Number]));
    Permissions.Checked[1] := False;
    Assert.AreEqual(Original, CaptureEditorState([Permissions, Number]));
  finally Host.Free; end;
end;

initialization
  TDUnitX.RegisterTestFixture(TCrudActionsTests);
end.
