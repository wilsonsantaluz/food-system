unit RhemAliceFood.Infrastructure.Production.ProductionSectorRepository;

// Persistência FireDAC de setor de produção. Sem commit.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Production.ProductionSector,
  RhemAliceFood.Application.Production.ProductionSectorPorts, RhemAliceFood.Infrastructure.Core.ScopedTable;

type
  TProductionSectorRepository = class(TScopedRepository, IProductionSectorRepository)
  public
    function Find(const ACompanyId, AEstablishmentId, AId: string; out AProductionSector: TProductionSector): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TProductionSector>;
    procedure Insert(const AProductionSector: TProductionSector);
    function Update(const AProductionSector: TProductionSector; const AExpectedVersion: Integer): Boolean;
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
  end;

implementation

uses
  System.SysUtils, FireDAC.Comp.Client, FireDAC.Stan.Param;

const
  Fields = 'name,printer_name,printer_host,printer_port,paper_columns,attention_minutes,' +
    'critical_minutes';

function Table: TScopedTable;
begin
  Result.Name := 'production_sectors';
  Result.Columns := Fields;
  Result.SearchColumns := 'name';
  Result.DefaultOrder := 'name';
  Result.NumericColumns := 'printer_port,paper_columns,attention_minutes,critical_minutes';
  Result.ByEstablishment := True;
end;

function ReadProductionSector(const AQuery: TFDQuery): TProductionSector;
begin
  Result.Id := AQuery.FieldByName('id').AsString;
  Result.CompanyId := AQuery.FieldByName('company_id').AsString;
  Result.EstablishmentId := AQuery.FieldByName('establishment_id').AsString;
  Result.Name := AQuery.FieldByName('name').AsString;
  Result.PrinterName := AQuery.FieldByName('printer_name').AsString;
  Result.PrinterHost := AQuery.FieldByName('printer_host').AsString;
  Result.PrinterPort := AQuery.FieldByName('printer_port').AsInteger;
  Result.PaperColumns := AQuery.FieldByName('paper_columns').AsInteger;
  Result.AttentionMinutes := AQuery.FieldByName('attention_minutes').AsInteger;
  Result.CriticalMinutes := AQuery.FieldByName('critical_minutes').AsInteger;
  Result.Active := AQuery.FieldByName('active').AsInteger = 1;
  Result.Version := AQuery.FieldByName('version').AsInteger;
  Result.CreatedAt := AQuery.FieldByName('created_at').AsString;
  Result.UpdatedAt := AQuery.FieldByName('updated_at').AsString;
end;

procedure BindProductionSector(const AQuery: TFDQuery; const AProductionSector: TProductionSector);
begin
  AQuery.ParamByName('id').AsString := AProductionSector.Id;
  AQuery.ParamByName('active').AsInteger := Ord(AProductionSector.Active);
  BindText(AQuery, 'name', AProductionSector.Name);
  BindText(AQuery, 'printer_name', AProductionSector.PrinterName);
  BindText(AQuery, 'printer_host', AProductionSector.PrinterHost);
  BindNumber(AQuery, 'printer_port', AProductionSector.PrinterPort);
  BindNumber(AQuery, 'paper_columns', AProductionSector.PaperColumns);
  BindNumber(AQuery, 'attention_minutes', AProductionSector.AttentionMinutes);
  BindNumber(AQuery, 'critical_minutes', AProductionSector.CriticalMinutes);
end;

function TProductionSectorRepository.Find(const ACompanyId, AEstablishmentId, AId: string; out AProductionSector: TProductionSector): Boolean;
var
  Q: TFDQuery;
begin
  Q := OpenRow(Table, ACompanyId, AEstablishmentId, AId);
  try
    Result := not Q.Eof;
    if Result then
      AProductionSector := ReadProductionSector(Q);
  finally
    Q.Free;
  end;
end;

function TProductionSectorRepository.List(const ACompanyId, AEstablishmentId: string;
  const AQuery: TListQuery): TListResult<TProductionSector>;
var
  Q: TFDQuery;
begin
  Result.Items := nil;
  Q := OpenPage(Table, ACompanyId, AEstablishmentId, AQuery, Result.Total);
  try
    while not Q.Eof do
    begin
      Result.Items := Result.Items + [ReadProductionSector(Q)];
      Q.Next;
    end;
  finally
    Q.Free;
  end;
end;

procedure TProductionSectorRepository.Insert(const AProductionSector: TProductionSector);
var
  Q: TFDQuery;
begin
  Q := NewInsert(Table, Fields);
  try
    BindScope(Q, Table, AProductionSector.CompanyId, AProductionSector.EstablishmentId);
    BindProductionSector(Q, AProductionSector);
    Execute(Q);
  finally
    Q.Free;
  end;
end;

function TProductionSectorRepository.Update(const AProductionSector: TProductionSector; const AExpectedVersion: Integer): Boolean;
var
  Q: TFDQuery;
begin
  Q := NewUpdate(Table, Fields);
  try
    BindScope(Q, Table, AProductionSector.CompanyId, AProductionSector.EstablishmentId);
    BindProductionSector(Q, AProductionSector);
    Q.ParamByName('expected').AsInteger := AExpectedVersion;
    Execute(Q);
    Result := Q.RowsAffected = 1;
  finally
    Q.Free;
  end;
end;

function TProductionSectorRepository.Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
begin
  Result := DeleteRow(Table, ACompanyId, AEstablishmentId, AId);
end;

end.
