program RhemAliceFood.DbProbe;

// Utilitário SOMENTE DE TESTE: executa uma instrução SQL no banco Firebird Embedded indicado e
// devolve as linhas em JSON. Os testes Python (x64) não carregam o fbclient Win32; usam este
// processo. Entrada (stdin): {"sql": "...", "params": [...]}, com "?" como marcador posicional.
// Saída (stdout): {"columns": [...], "rows": [[...]], "rows_affected": n}. Nunca distribuir.

{$APPTYPE CONSOLE}

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.JSON, System.Variants, Data.DB,
  FireDAC.Comp.Client, FireDAC.Stan.Param,
  RhemAliceFood.Application.Interfaces.UnitOfWork in '..\..\src\delphi\Application\Interfaces\RhemAliceFood.Application.Interfaces.UnitOfWork.pas',
  RhemAliceFood.Infrastructure.Context.Database in '..\..\src\delphi\Infrastructure\Context\RhemAliceFood.Infrastructure.Context.Database.pas';

function Positional(const ASql: string): string;
var
  I, N: Integer;
  Quoted: Boolean;
begin
  Result := '';
  N := 0;
  Quoted := False;
  for I := 1 to Length(ASql) do
  begin
    if ASql[I] = '''' then
      Quoted := not Quoted;
    if (ASql[I] = '?') and not Quoted then
    begin
      Result := Result + ':p' + IntToStr(N);
      Inc(N);
    end
    else
      Result := Result + ASql[I];
  end;
end;

var
  Input: TStringList;
  Request, Output: TJSONObject;
  Params, Rows, Row, Columns: TJSONArray;
  Database: TDbUnitOfWork;
  Query: TFDQuery;
  Value: TJSONValue;
  I: Integer;
  Config: TDatabaseConfig;
begin
  try
    Input := TStringList.Create;
    try
      Input.LoadFromStream(THandleStream.Create(GetStdHandle(STD_INPUT_HANDLE)), TEncoding.UTF8);
      Request := TJSONObject.ParseJSONValue(Input.Text) as TJSONObject;
    finally
      Input.Free;
    end;
    Config.DatabasePath := ParamStr(1);
    Database := TDbUnitOfWork.Create(Config);
    Query := TFDQuery.Create(nil);
    Output := TJSONObject.Create;
    try
      Query.Connection := Database.Connection;
      Query.SQL.Text := Positional(Request.GetValue<string>('sql'));
      Params := Request.GetValue('params') as TJSONArray;
      if Params <> nil then
        for I := 0 to Params.Count - 1 do
        begin
          Value := Params.Items[I];
          if Value is TJSONNull then
          begin
            Query.Params[I].DataType := ftString;
            Query.Params[I].Clear;
          end
          else if Value is TJSONNumber then
            Query.Params[I].AsLargeInt := TJSONNumber(Value).AsInt64
          else
            Query.Params[I].AsWideString := Value.Value;
        end;
      Columns := TJSONArray.Create;
      Rows := TJSONArray.Create;
      Output.AddPair('columns', Columns);
      Output.AddPair('rows', Rows);
      if Query.SQL.Text.Trim.StartsWith('SELECT', True) then
      begin
        Query.Open;
        for I := 0 to Query.FieldCount - 1 do
          Columns.Add(LowerCase(Query.Fields[I].FieldName));
        while not Query.Eof do
        begin
          Row := TJSONArray.Create;
          for I := 0 to Query.FieldCount - 1 do
            if Query.Fields[I].IsNull then
              Row.AddElement(TJSONNull.Create)
            else if Query.Fields[I].DataType in [ftSmallint, ftInteger, ftLargeint, ftWord, ftShortint, ftLongWord] then
              Row.AddElement(TJSONNumber.Create(Query.Fields[I].AsLargeInt))
            else
              Row.Add(Query.Fields[I].AsString);
          Rows.AddElement(Row);
          Query.Next;
        end;
        Output.AddPair('rows_affected', TJSONNumber.Create(0));
      end
      else
      begin
        Query.ExecSQL;
        Output.AddPair('rows_affected', TJSONNumber.Create(Query.RowsAffected));
      end;
      Write(Output.ToJSON);
    finally
      Output.Free;
      Query.Free;
      Database.Free;
      Request.Free;
    end;
  except
    on E: Exception do
    begin
      WriteLn(ErrOutput, E.ClassName + ': ' + E.Message);
      ExitCode := 1;
    end;
  end;
end.
