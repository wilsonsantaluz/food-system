unit FoodSystem.Desktop.RecordForm;

// Prévia visual de formulário de cadastro. Campos ilustrativos, sem validação
// nem persistência. Serve de modelo para as telas de cadastro reais.

interface

uses
  System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls;

type
  TRecordFormFrame = class(TFrame)
    PanelHeader: TPanel;
    LabelTitle: TLabel;
    LabelDescription: TLabel;
    PanelToolbar: TPanel;
    ButtonClearPreview: TButton;
    ButtonSave: TButton;
    GroupBoxFields: TGroupBox;
    LabelDescriptionField: TLabel;
    EditDescription: TEdit;
    LabelReference: TLabel;
    EditReference: TEdit;
    LabelNote: TLabel;
    EditNote: TEdit;
    procedure ButtonClearPreviewClick(Sender: TObject);
  end;

implementation

{$R *.dfm}

procedure TRecordFormFrame.ButtonClearPreviewClick(Sender: TObject);
begin
  EditDescription.Clear;
  EditReference.Clear;
  EditNote.Clear;
  if EditDescription.Showing and EditDescription.CanFocus then
    EditDescription.SetFocus;
end;

end.
