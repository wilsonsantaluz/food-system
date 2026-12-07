unit RhemAliceFood.Desktop.Printing.Registry;

// Cadastros da tela Impressão (setores e categoria -> setor): validação do formulário e corpo.

interface

uses
  System.SysUtils, System.JSON;

type
  TSectorForm = record
    Name, Printer, Host, Port, Columns, Attention, Critical: string;
    Active: Boolean;
  end;

// EFieldError nas chaves 'name', 'port', 'columns', 'attention' e 'critical'.
function SectorBody(const AForm: TSectorForm): TJSONObject;
// EFieldError nas chaves 'category' e 'sector'.
function SectorLinkBody(const ACategoryId, ASectorId: string; const AActive: Boolean): TJSONObject;
// Texto da coluna "Impressora" do grid de setores.
function SectorPrinterText(const ARow: TJSONObject): string;

implementation

uses
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Core.Fields;

function SectorBody(const AForm: TSectorForm): TJSONObject;
var
  Check: TFieldCheck;
  Port, Columns, Attention, Critical: Integer;

  procedure TextOrNull(const AName, AValue: string);
  begin
    if Trim(AValue) <> '' then
      Result.AddPair(AName, Trim(AValue))
    else
      Result.AddPair(AName, TJSONNull.Create);
  end;

begin
  Check := Default(TFieldCheck);
  Check.Require(Trim(AForm.Name), 'name', 'Informe o nome do setor.');
  Port := 0;
  if (Trim(AForm.Port) <> '') and (not TryStrToInt(Trim(AForm.Port), Port) or (Port < 1) or (Port > 65535)) then
    Check.Fail('port', 'Porta de 1 a 65535 (normalmente 9100).')
  else if (Trim(AForm.Host) <> '') and (Port = 0) then
    Check.Fail('port', 'Informe a porta da impressora de rede.');
  if not TryStrToInt(Trim(AForm.Columns), Columns) or (Columns < 32) or (Columns > 64) then
    Check.Fail('columns', 'De 32 a 64 colunas (58 mm = 32, 80 mm = 48).');
  if not TryStrToInt(Trim(AForm.Attention), Attention) or (Attention < 1) or (Attention > 1440) then
  begin
    Attention := 0;
    Check.Fail('attention', 'Atenção de 1 a 1440 minutos.');
  end;
  if not TryStrToInt(Trim(AForm.Critical), Critical) or (Critical < 1) or (Critical > 1440) then
    Check.Fail('critical', 'Crítico de 1 a 1440 minutos.')
  else if (Attention > 0) and (Critical <= Attention) then
    Check.Fail('critical', 'O crítico deve ser maior que a atenção.');
  Check.Done('Revise os campos do setor.');
  Result := TJSONObject.Create
    .AddPair('name', Trim(AForm.Name))
    .AddPair('printer_port', TJSONNumber.Create(Port))
    .AddPair('paper_columns', TJSONNumber.Create(Columns))
    .AddPair('attention_minutes', TJSONNumber.Create(Attention))
    .AddPair('critical_minutes', TJSONNumber.Create(Critical))
    .AddPair('active', TJSONBool.Create(AForm.Active));
  TextOrNull('printer_name', AForm.Printer);
  TextOrNull('printer_host', AForm.Host);
end;

function SectorLinkBody(const ACategoryId, ASectorId: string; const AActive: Boolean): TJSONObject;
var
  Check: TFieldCheck;
begin
  Check := Default(TFieldCheck);
  Check.Require(ACategoryId, 'category', 'Selecione a categoria.');
  Check.Require(ASectorId, 'sector', 'Selecione o setor.');
  Check.Done('Selecione a categoria e o setor.');
  Result := TJSONObject.Create
    .AddPair('category_id', ACategoryId)
    .AddPair('production_sector_id', ASectorId)
    .AddPair('active', TJSONBool.Create(AActive));
end;

function SectorPrinterText(const ARow: TJSONObject): string;
begin
  if JsonText(ARow, 'printer_name') <> '' then
    Result := JsonText(ARow, 'printer_name')
  else if JsonText(ARow, 'printer_host') <> '' then
    Result := JsonText(ARow, 'printer_host') + ':' + IntToStr(JsonInt(ARow, 'printer_port'))
  else
    Result := 'Só prévia';
end;

end.
