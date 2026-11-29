unit FoodSystem.Desktop.Listing;

// Tela de listagem demonstrativa: filtro em memória sobre itens fictícios.
// Layout e colunas estão no .dfm. Nenhum cadastro é consultado ou alterado.

interface

uses
  System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls;

type
  TListingItem = record
    Code, Description, Detail: string;
    class function New(const ACode, ADescription, ADetail: string): TListingItem; static;
  end;

  TListingFrame = class(TFrame)
    PanelHeader: TPanel;
    LabelTitle: TLabel;
    LabelDescription: TLabel;
    PanelFilter: TPanel;
    LabelFilter: TLabel;
    EditFilter: TEdit;
    LabelCount: TLabel;
    LabelEmpty: TLabel;
    ListViewItems: TListView;
    procedure EditFilterChange(Sender: TObject);
  private
    FItems: TArray<TListingItem>;
    procedure ApplyFilter;
  public
    procedure SetItems(const AItems: array of TListingItem);
  end;

implementation

{$R *.dfm}

uses
  System.SysUtils, System.StrUtils;

class function TListingItem.New(const ACode, ADescription, ADetail: string): TListingItem;
begin
  Result.Code := ACode;
  Result.Description := ADescription;
  Result.Detail := ADetail;
end;

procedure TListingFrame.SetItems(const AItems: array of TListingItem);
var
  I: Integer;
begin
  SetLength(FItems, Length(AItems));
  for I := 0 to High(AItems) do
    FItems[I] := AItems[I];
  ApplyFilter;
end;

procedure TListingFrame.EditFilterChange(Sender: TObject);
begin
  ApplyFilter;
end;

procedure TListingFrame.ApplyFilter;
var
  Item: TListingItem;
  Row: TListItem;
  Search: string;
begin
  Search := Trim(EditFilter.Text);
  ListViewItems.Items.BeginUpdate;
  try
    ListViewItems.Items.Clear;
    for Item in FItems do
      if (Search = '') or ContainsText(Item.Code + ' ' + Item.Description + ' ' + Item.Detail, Search) then
      begin
        Row := ListViewItems.Items.Add;
        Row.Caption := Item.Code;
        Row.SubItems.Add(Item.Description);
        Row.SubItems.Add(Item.Detail);
      end;
  finally
    ListViewItems.Items.EndUpdate;
  end;
  LabelCount.Caption := Format('%d exemplos', [ListViewItems.Items.Count]);
  LabelEmpty.Visible := ListViewItems.Items.Count = 0;
end;

end.
