unit RhemAliceFood.Infrastructure.Catalog.OptionGroupRepository;

// Persistência FireDAC de pergunta. Sem commit.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.OptionGroup,
  RhemAliceFood.Application.Catalog.OptionGroupPorts, RhemAliceFood.Infrastructure.Core.ScopedTable;

type
  TOptionGroupRepository = class(TScopedRepository, IOptionGroupRepository)
  public
    function Find(const ACompanyId, AEstablishmentId, AId: string; out AOptionGroup: TOptionGroup): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TOptionGroup>;
    procedure Insert(const AOptionGroup: TOptionGroup);
    function Update(const AOptionGroup: TOptionGroup; const AExpectedVersion: Integer): Boolean;
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
  end;

implementation

uses
  System.SysUtils, FireDAC.Comp.Client, FireDAC.Stan.Param;

const
  Fields = 'question,min_answers,max_answers,min_quantity,max_quantity,pricing';

function Table: TScopedTable;
begin
  Result.Name := 'option_groups';
  Result.Columns := Fields;
  Result.SearchColumns := 'question';
  Result.DefaultOrder := 'question';
  Result.NumericColumns := 'min_answers,max_answers,min_quantity,max_quantity';
  Result.ByEstablishment := False;
end;

function ReadOptionGroup(const AQuery: TFDQuery): TOptionGroup;
begin
  Result.Id := AQuery.FieldByName('id').AsString;
  Result.CompanyId := AQuery.FieldByName('company_id').AsString;
  Result.Question := AQuery.FieldByName('question').AsString;
  Result.MinAnswers := AQuery.FieldByName('min_answers').AsInteger;
  Result.MaxAnswers := AQuery.FieldByName('max_answers').AsInteger;
  Result.MinQuantity := AQuery.FieldByName('min_quantity').AsInteger;
  Result.MaxQuantity := AQuery.FieldByName('max_quantity').AsInteger;
  Result.Pricing := AQuery.FieldByName('pricing').AsString;
  Result.Active := AQuery.FieldByName('active').AsInteger = 1;
  Result.Version := AQuery.FieldByName('version').AsInteger;
  Result.CreatedAt := AQuery.FieldByName('created_at').AsString;
  Result.UpdatedAt := AQuery.FieldByName('updated_at').AsString;
end;

procedure BindOptionGroup(const AQuery: TFDQuery; const AOptionGroup: TOptionGroup);
begin
  AQuery.ParamByName('id').AsString := AOptionGroup.Id;
  AQuery.ParamByName('active').AsInteger := Ord(AOptionGroup.Active);
  BindText(AQuery, 'question', AOptionGroup.Question);
  BindNumber(AQuery, 'min_answers', AOptionGroup.MinAnswers);
  BindNumber(AQuery, 'max_answers', AOptionGroup.MaxAnswers);
  BindNumber(AQuery, 'min_quantity', AOptionGroup.MinQuantity);
  BindNumber(AQuery, 'max_quantity', AOptionGroup.MaxQuantity);
  BindText(AQuery, 'pricing', AOptionGroup.Pricing);
end;

function TOptionGroupRepository.Find(const ACompanyId, AEstablishmentId, AId: string; out AOptionGroup: TOptionGroup): Boolean;
var
  Q: TFDQuery;
begin
  Q := OpenRow(Table, ACompanyId, AEstablishmentId, AId);
  try
    Result := not Q.Eof;
    if Result then
      AOptionGroup := ReadOptionGroup(Q);
  finally
    Q.Free;
  end;
end;

function TOptionGroupRepository.List(const ACompanyId, AEstablishmentId: string;
  const AQuery: TListQuery): TListResult<TOptionGroup>;
var
  Q: TFDQuery;
begin
  Result.Items := nil;
  Q := OpenPage(Table, ACompanyId, AEstablishmentId, AQuery, Result.Total);
  try
    while not Q.Eof do
    begin
      Result.Items := Result.Items + [ReadOptionGroup(Q)];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TOptionGroupRepository.Insert(const AOptionGroup: TOptionGroup);
var
  Q: TFDQuery;
begin
  Q := NewInsert(Table, Fields);
  try
    BindScope(Q, Table, AOptionGroup.CompanyId, '');
    BindOptionGroup(Q, AOptionGroup);
    Execute(Q);
  finally
    Q.Free;
  end;
end;

function TOptionGroupRepository.Update(const AOptionGroup: TOptionGroup; const AExpectedVersion: Integer): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewUpdate(Table, Fields);
  try
    BindScope(Q, Table, AOptionGroup.CompanyId, '');
    BindOptionGroup(Q, AOptionGroup);
    Q.ParamByName('expected').AsInteger := AExpectedVersion;
    Execute(Q);
    Result := Q.RowsAffected = 1;
  finally
    Q.Free;
  end;
end;

function TOptionGroupRepository.Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
begin
  Result := DeleteRow(Table, ACompanyId, AEstablishmentId, AId);
end;

end.
