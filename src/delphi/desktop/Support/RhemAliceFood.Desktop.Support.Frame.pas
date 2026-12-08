unit RhemAliceFood.Desktop.Support.Frame;

// Tela "Suporte": consulta dos chamados; o formulário de abertura e a conversa aparecem no
// lugar da lista e voltam para ela ao enviar ou cancelar.

interface

uses
  System.SysUtils, System.Classes, System.JSON, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.Dialogs,
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Support.Controller, RhemAliceFood.UI.Controls,
  RhemAliceFood.UI.DataGrid;

type
  TSupportFrame = class(TFrame, IDesktopPage)
    PageBody: TRhemCard;
    HeaderCard: TRhemCard;
    ButtonNew: TRhemButton;
    ButtonView: TRhemButton;
    ButtonRefresh: TRhemButton;
    FooterCard: TRhemCard;
    LabelMessage: TLabel;
    ListCard: TRhemCard;
    GridTickets: TRhemDataGrid;
    EditorCard: TRhemCard;
    FieldTitle: TRhemFormField;
    EditTitle: TEdit;
    FieldContact: TRhemFormField;
    EditContact: TEdit;
    FieldDescription: TRhemFormField;
    MemoDescription: TMemo;
    ButtonAttach: TRhemButton;
    ButtonPaste: TRhemButton;
    ButtonRemove: TRhemButton;
    ListFiles: TListBox;
    CheckLogs: TCheckBox;
    ButtonSend: TRhemButton;
    ButtonCancel: TRhemButton;
    EditorActions: TRhemCard;
    ThreadCard: TRhemCard;
    MemoThread: TMemo;
    FieldReply: TRhemFormField;
    MemoReply: TMemo;
    ButtonReply: TRhemButton;
    ButtonBack: TRhemButton;
    ThreadActions: TRhemCard;
    DialogFiles: TOpenDialog;
    procedure ButtonNewClick(Sender: TObject);
    procedure ButtonViewClick(Sender: TObject);
    procedure ButtonRefreshClick(Sender: TObject);
    procedure ButtonAttachClick(Sender: TObject);
    procedure ButtonPasteClick(Sender: TObject);
    procedure ButtonRemoveClick(Sender: TObject);
    procedure ButtonSendClick(Sender: TObject);
    procedure ButtonCancelClick(Sender: TObject);
    procedure ButtonReplyClick(Sender: TObject);
    procedure GridTicketsRowActivate(Sender: TObject; ARow: TJSONObject);
  private
    FSession: TDesktopSession;
    FController: TSupportController;
    FFiles: TArray<TSupportFile>;
    FTicketId: Integer;
    procedure ShowCard(const ACard: TRhemCard);
    procedure AddFile(const AName: string; const AContent: TBytes);
    procedure SetBusy(const ABusy: Boolean);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure AttachSession(ASession: TDesktopSession);
    procedure SessionChanged;
  end;

implementation

{$R *.dfm}

uses
  Winapi.Windows, System.IOUtils, Vcl.Clipbrd, Vcl.Graphics, Vcl.Imaging.pngimage,
  RhemAliceFood.Desktop.Core.Tasks;

const
  MaxFiles = 6;
  MaxFilesBytes = 8 * 1024 * 1024;

constructor TSupportFrame.Create(AOwner: TComponent);
begin
  inherited;
  FController := TSupportController.Create(NewTaskRunner,
    function: ISupportGateway
    begin
      Result := NewSupportGateway(FSession);
    end);
  FController.OnStatus := procedure(AText: string) begin LabelMessage.Caption := AText; end;
  FController.OnBusy := procedure(ABusy: Boolean) begin SetBusy(ABusy); end;
  FController.OnRows := procedure(ARows: TJSONArray) begin GridTickets.SetRows(ARows); end;
  FController.OnSaved := procedure begin ShowCard(ListCard); end;
  ShowCard(ListCard);
end;

destructor TSupportFrame.Destroy;
begin
  FreeAndNil(FController);
  inherited;
end;

procedure TSupportFrame.AttachSession(ASession: TDesktopSession);
begin
  FSession := ASession;
end;

procedure TSupportFrame.SessionChanged;
begin
  if NewSupportGateway(FSession) = nil then
  begin
    GridTickets.ClearRows;
    ShowCard(ListCard);
    LabelMessage.Caption := 'Entre no sistema para falar com o suporte.';
    Exit;
  end;
  // Não descarta um chamado que está sendo escrito. A consulta depende da internet: só quando a
  // tela está aberta.
  if Visible and ListCard.Visible then
    FController.Load;
end;

procedure TSupportFrame.ShowCard(const ACard: TRhemCard);
begin
  ListCard.Visible := ACard = ListCard;
  EditorCard.Visible := ACard = EditorCard;
  ThreadCard.Visible := ACard = ThreadCard;
  ButtonNew.Visible := ACard = ListCard;
  ButtonView.Visible := ACard = ListCard;
  ButtonRefresh.Visible := ACard = ListCard;
end;

procedure TSupportFrame.SetBusy(const ABusy: Boolean);
begin
  ButtonSend.Enabled := not ABusy;
  ButtonReply.Enabled := not ABusy;
  ButtonRefresh.Enabled := not ABusy;
  if ABusy then Screen.Cursor := crHourGlass else Screen.Cursor := crDefault;
end;

procedure TSupportFrame.ButtonNewClick(Sender: TObject);
begin
  EditTitle.Clear;
  MemoDescription.Clear;
  ListFiles.Clear;
  FFiles := nil;
  CheckLogs.Checked := True;
  LabelMessage.Caption := '';
  ShowCard(EditorCard);
  if EditTitle.CanFocus then EditTitle.SetFocus;
end;

procedure TSupportFrame.ButtonViewClick(Sender: TObject);
var
  Row: TJSONObject;
begin
  if Length(GridTickets.SelectedRows) = 0 then
  begin
    LabelMessage.Caption := 'Selecione um chamado.';
    Exit;
  end;
  Row := GridTickets.SelectedRows[0];
  FTicketId := StrToIntDef(JsonText(Row, 'id'), 0);
  ThreadCard.Title := '#' + JsonText(Row, 'id') + ' ' + JsonText(Row, 'title');
  ThreadCard.Description := 'Situação: ' + JsonText(Row, 'status_label');
  MemoThread.Text := FController.Conversation(JsonText(Row, 'id'));
  MemoReply.Clear;
  LabelMessage.Caption := '';
  ShowCard(ThreadCard);
end;

procedure TSupportFrame.GridTicketsRowActivate(Sender: TObject; ARow: TJSONObject);
begin
  ButtonViewClick(Sender);
end;

procedure TSupportFrame.ButtonRefreshClick(Sender: TObject);
begin
  FController.Load;
end;

procedure TSupportFrame.AddFile(const AName: string; const AContent: TBytes);
var
  Item: TSupportFile;
  Total: Int64;
begin
  Total := Length(AContent);
  for Item in FFiles do
    Inc(Total, Length(Item.Content));
  if (Length(FFiles) >= MaxFiles) or (Total > MaxFilesBytes) then
  begin
    LabelMessage.Caption := 'Limite de anexos: 6 arquivos, 8 MB no total.';
    Exit;
  end;
  Item.Name := AName;
  Item.Content := AContent;
  FFiles := FFiles + [Item];
  ListFiles.Items.Add(Format('%s (%d KB)', [AName, (Length(AContent) + 1023) div 1024]));
end;

procedure TSupportFrame.ButtonAttachClick(Sender: TObject);
var
  FileName: string;
begin
  if not DialogFiles.Execute then Exit;
  for FileName in DialogFiles.Files do
    AddFile(ExtractFileName(FileName), TFile.ReadAllBytes(FileName));
end;

procedure TSupportFrame.ButtonPasteClick(Sender: TObject);
var
  Bitmap: Vcl.Graphics.TBitmap;
  Png: TPngImage;
  Stream: TBytesStream;
begin
  if not Clipboard.HasFormat(CF_BITMAP) then
  begin
    LabelMessage.Caption := 'Não há imagem copiada. Use a tecla Print Screen e tente de novo.';
    Exit;
  end;
  Bitmap := Vcl.Graphics.TBitmap.Create;
  Png := TPngImage.Create;
  Stream := TBytesStream.Create;
  try
    Bitmap.Assign(Clipboard);
    Png.Assign(Bitmap);
    Png.SaveToStream(Stream);
    AddFile(Format('print-%d.png', [Length(FFiles) + 1]), Copy(Stream.Bytes, 0, Stream.Size));
  finally
    Stream.Free;
    Png.Free;
    Bitmap.Free;
  end;
end;

procedure TSupportFrame.ButtonRemoveClick(Sender: TObject);
var
  Index: Integer;
begin
  Index := ListFiles.ItemIndex;
  if Index < 0 then Exit;
  Delete(FFiles, Index, 1);
  ListFiles.Items.Delete(Index);
end;

procedure TSupportFrame.ButtonSendClick(Sender: TObject);
var
  Draft: TSupportDraft;
  ErrorLog: string;
  Item: TSupportFile;
begin
  Draft.Title := EditTitle.Text;
  Draft.Description := MemoDescription.Text;
  Draft.Contact := EditContact.Text;
  Draft.Establishment := '';
  if FSession <> nil then
    Draft.Establishment := Trim(FSession.CompanyName + ' - ' + FSession.EstablishmentName);
  Draft.IncludeLogs := CheckLogs.Checked;
  Draft.Files := Copy(FFiles);
  // O log de erros do Desktop fica nesta máquina; o servidor só tem os dele.
  ErrorLog := TPath.Combine(TPath.GetTempPath, 'rhemalice-desktop-error.log');
  if CheckLogs.Checked and TFile.Exists(ErrorLog) and (TFile.GetSize(ErrorLog) <= 1024 * 1024) then
  begin
    Item.Name := 'desktop-erros.log';
    Item.Content := TFile.ReadAllBytes(ErrorLog);
    Draft.Files := Draft.Files + [Item];
  end;
  FController.Open(Draft);
end;

procedure TSupportFrame.ButtonCancelClick(Sender: TObject);
begin
  LabelMessage.Caption := '';
  ShowCard(ListCard);
end;

procedure TSupportFrame.ButtonReplyClick(Sender: TObject);
begin
  FController.Reply(FTicketId, MemoReply.Text);
end;

end.
