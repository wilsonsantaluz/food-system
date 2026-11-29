unit RhemAliceFood.UI.Register;

// Registro dos componentes RhemAlice-Food na paleta do IDE (somente design-time).

interface

procedure Register;

implementation

uses
  System.Classes, DesignIntf, DesignEditors, RhemAliceFood.UI.Theme, RhemAliceFood.UI.Controls,
  RhemAliceFood.UI.ImagePicker, RhemAliceFood.UI.DataGrid;

type
  // Lista os ícones da biblioteca central no Object Inspector.
  TRhemIconNameProperty = class(TStringProperty)
  public
    function GetAttributes: TPropertyAttributes; override;
    procedure GetValues(Proc: TGetStrProc); override;
  end;

function TRhemIconNameProperty.GetAttributes: TPropertyAttributes;
begin
  Result := [paValueList, paSortList, paRevertable, paMultiSelect];
end;

procedure TRhemIconNameProperty.GetValues(Proc: TGetStrProc);
var I: Integer;
begin
  Proc('');
  for I := 0 to TRhemIcons.Names.Count - 1 do Proc(TRhemIcons.Names[I]);
end;

procedure Register;
begin
  RegisterComponents('RhemAlice-Food', [TRhemCard, TRhemButton, TRhemSearchBox, TRhemTabBar,
    TRhemPagination, TRhemStatusIndicator, TRhemFormField, TRhemImagePicker, TRhemDataGrid]);
  RegisterPropertyEditor(TypeInfo(string), TRhemButton, 'IconName', TRhemIconNameProperty);
  RegisterPropertyEditor(TypeInfo(string), TRhemCard, 'TitleIcon', TRhemIconNameProperty);
  RegisterPropertyEditor(TypeInfo(string), TRhemGridColumn, 'IconName', TRhemIconNameProperty);
end;

end.
