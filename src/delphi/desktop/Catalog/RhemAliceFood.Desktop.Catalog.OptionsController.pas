unit RhemAliceFood.Desktop.Catalog.OptionsController;

// Perguntas, escolhas e vínculo com produtos: carga, texto das linhas, validação e gravação.

interface

uses
  System.SysUtils, System.Classes, System.JSON, RhemAliceFood.Desktop.Core.Tasks,
  RhemAliceFood.Desktop.Catalog.Gateway;

type
  TOptionKind = (okGroup, okItem, okProductGroup);

  TOptionForm = record
    Question, MinAnswers, MaxAnswers, MinQuantity, MaxQuantity: string;
    AveragePricing: Boolean;
    GroupId, ProductId, Additional, Position: string;
    Included, Active: Boolean;
  end;

  TOptionChoice = record
    Id, Text: string;
  end;

  TOptionsController = class
  private
    FTasks: ITaskRunner;
    FGateway: TFunc<ICatalogGateway>;
    FKind: TOptionKind;
    FBusy: Boolean;
  public
    OnStatus: TProc<string>;
    OnBusy: TProc<Boolean>;
    OnLoading: TProc;
    OnFailed: TProc<string>;
    // Combos de pergunta e de produto, e as linhas já com display_name/display_detail.
    OnLoaded: TProc<TArray<TOptionChoice>, TArray<TOptionChoice>, TJSONArray>;
    constructor Create(const ATasks: ITaskRunner; const AGateway: TFunc<ICatalogGateway>);
    destructor Destroy; override;
    function BuildBody(const AForm: TOptionForm): TJSONObject;
    procedure Refresh;
    procedure Save(const AForm: TOptionForm; const AId: string; const AVersion: Integer);
    property Kind: TOptionKind read FKind write FKind;
    property Busy: Boolean read FBusy;
  end;

implementation

uses
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Core.Fields;

const
  Routes: array[TOptionKind] of string = ('option-groups', 'option-group-items', 'product-option-groups');

constructor TOptionsController.Create(const ATasks: ITaskRunner; const AGateway: TFunc<ICatalogGateway>);
begin
  inherited Create;
  FTasks := ATasks;
  FGateway := AGateway;
end;

destructor TOptionsController.Destroy;
begin
  FTasks := nil;
  inherited;
end;

function TOptionsController.BuildBody(const AForm: TOptionForm): TJSONObject;
var
  Cents: Int64;
  Body: TJSONObject;

  procedure Fail(const AText: string);
  begin
    raise EFieldError.Create(AText, []);
  end;

  procedure IntField(const AName, AText: string);
  var
    Number: Int64;
  begin
    if not TryStrToInt64(Trim(AText), Number) then
      Fail('Informe um inteiro: ' + AName);
    Body.AddPair(AName, TJSONNumber.Create(Number));
  end;

begin
  Body := TJSONObject.Create;
  try
    Body.AddPair('active', TJSONBool.Create(AForm.Active));
    if FKind = okGroup then
    begin
      Body.AddPair('question', Trim(AForm.Question));
      IntField('min_answers', AForm.MinAnswers);
      IntField('max_answers', AForm.MaxAnswers);
      IntField('min_quantity', AForm.MinQuantity);
      IntField('max_quantity', AForm.MaxQuantity);
      if AForm.AveragePricing then
        Body.AddPair('pricing', 'average')
      else
        Body.AddPair('pricing', 'additional');
    end
    else
    begin
      if AForm.GroupId = '' then
        Fail('Escolha a pergunta.');
      Body.AddPair('option_group_id', AForm.GroupId);
      if AForm.ProductId <> '' then
        Body.AddPair('product_id', AForm.ProductId)
      else if FKind = okProductGroup then
        Fail('Escolha o produto.');
      IntField('position', AForm.Position);
      if FKind = okItem then
      begin
        Body.AddPair('description', Trim(AForm.Question));
        if not ParseCents(AForm.Additional, Cents) then
          Fail('Valor adicional inválido.');
        Body.AddPair('additional_cents', TJSONNumber.Create(Cents));
        Body.AddPair('included', TJSONBool.Create(AForm.Included));
      end;
    end;
    Result := Body;
  except
    Body.Free;
    raise;
  end;
end;

function Choices(const ARows: TJSONArray; const AIsProduct: Boolean): TArray<TOptionChoice>;
var
  Value: TJSONValue;
  Row: TJSONObject;
  Choice: TOptionChoice;
begin
  Result := [];
  for Value in ARows do
  begin
    Row := Value as TJSONObject;
    Choice.Id := JsonText(Row, 'id');
    if AIsProduct then
      Choice.Text := JsonText(Row, 'code') + ' - ' + JsonText(Row, 'description')
    else
      Choice.Text := JsonText(Row, 'question');
    Result := Result + [Choice];
  end;
end;

function ChoiceText(const AChoices: TArray<TOptionChoice>; const AId: string): string;
var
  Choice: TOptionChoice;
begin
  Result := '';
  for Choice in AChoices do
    if Choice.Id = AId then
      Exit(Choice.Text);
end;

procedure Describe(const AKind: TOptionKind; const ARows: TJSONArray; const AGroups, AProducts: TArray<TOptionChoice>);
var
  Value: TJSONValue;
  Row: TJSONObject;
  Name, Detail, Group: string;
begin
  for Value in ARows do
  begin
    Row := Value as TJSONObject;
    Group := ChoiceText(AGroups, JsonText(Row, 'option_group_id'));
    case AKind of
      okGroup:
        begin
          Name := JsonText(Row, 'question');
          Detail := Format('%d a %d respostas; %d a %d un.', [JsonInt(Row, 'min_answers'),
            JsonInt(Row, 'max_answers'), JsonInt(Row, 'min_quantity'), JsonInt(Row, 'max_quantity')]);
        end;
      okItem:
        begin
          Name := JsonText(Row, 'description');
          if JsonBool(Row, 'included') then
            Detail := 'Incluso'
          else
            Detail := 'Adicional R$ ' + FormatCents(JsonInt(Row, 'additional_cents'));
          if Group <> '' then
            Detail := Group + ' / ' + Detail;
        end;
    else
      begin
        Name := ChoiceText(AProducts, JsonText(Row, 'product_id'));
        if Name = '' then
          Name := JsonText(Row, 'product_id');
        if Group <> '' then
          Name := Name + ' / ' + Group;
        Detail := 'Ordem ' + JsonText(Row, 'position');
      end;
    end;
    Row.AddPair('display_name', Name);
    Row.AddPair('display_detail', Detail);
  end;
end;

procedure TOptionsController.Refresh;
var
  Gateway: ICatalogGateway;
  Kind: TOptionKind;
  Groups, Products, Rows: TJSONArray;
begin
  Gateway := FGateway();
  if (Gateway = nil) or FBusy then
    Exit;
  Kind := FKind;
  Groups := nil;
  Products := nil;
  Rows := nil;
  FBusy := True;
  OnBusy(True);
  OnLoading();
  FTasks.Run(
    procedure
    begin
      Groups := Gateway.ListAll('option-groups');
      Products := Gateway.ListAll('products');
      Rows := Gateway.ListAll(Routes[Kind]);
    end,
    procedure(AError: string)
    var
      Current: ICatalogGateway;
      GroupChoices, ProductChoices: TArray<TOptionChoice>;
    begin
      try
        FBusy := False;
        OnBusy(False);
        Current := FGateway();
        if (Current = nil) or (Current.Context <> Gateway.Context) then
        begin
          Refresh; // a empresa mudou durante a consulta
          Exit;
        end;
        if AError <> '' then
        begin
          OnStatus(AError);
          OnFailed(AError);
          Exit;
        end;
        GroupChoices := Choices(Groups, False);
        ProductChoices := Choices(Products, True);
        Describe(Kind, Rows, GroupChoices, ProductChoices);
        OnLoaded(GroupChoices, ProductChoices, Rows);
        OnStatus(Format('%d registro(s).', [Rows.Count]));
      finally
        FreeAndNil(Groups);
        FreeAndNil(Products);
        FreeAndNil(Rows);
      end;
    end);
end;

procedure TOptionsController.Save(const AForm: TOptionForm; const AId: string; const AVersion: Integer);
var
  Gateway: ICatalogGateway;
  Body: TJSONObject;
  Text, Id, Route: string;
  Version: Integer;
begin
  Gateway := FGateway();
  if (Gateway = nil) or FBusy then
    Exit;
  try
    Body := BuildBody(AForm);
  except
    on E: EFieldError do
    begin
      OnStatus(E.Message);
      Exit;
    end;
  end;
  try
    Text := Body.ToJSON;
  finally
    Body.Free;
  end;
  Id := AId;
  Version := AVersion;
  Route := Routes[FKind];
  FBusy := True;
  OnBusy(True);
  FTasks.Run(
    procedure
    begin
      Gateway.Save(Route, Id, Text, Version);
    end,
    procedure(AError: string)
    begin
      FBusy := False;
      OnBusy(False);
      if AError <> '' then
        OnStatus(AError)
      else
        Refresh;
    end);
end;

end.
