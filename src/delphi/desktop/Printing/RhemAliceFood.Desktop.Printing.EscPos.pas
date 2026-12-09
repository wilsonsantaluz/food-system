unit RhemAliceFood.Desktop.Printing.EscPos;

// Impressão térmica ESC/POS (Fase 6). O servidor monta o texto da comanda; aqui ele vira bytes
// (página de código 850, acentos do português), com inicialização, avanço e corte do papel, e
// segue para a impressora:
//   - pelo nome da impressora no Windows (spooler, modo RAW), ou
//   - por IP e porta (impressora de rede, normalmente 9100).
// Sem regra de negócio e sem tela: a tela de impressão escolhe o destino e informa o resultado.

interface

uses
  System.SysUtils;

type
  EPrinterError = class(Exception);

  TEscPos = class
  public
    // ESC @ (reinicia), ESC t 2 (página 850), texto, 4 linhas em branco e corte parcial (GS V 66 0).
    class function Encode(const AText: string; const ACut: Boolean = True): TBytes; static;
    class procedure SendToPrinter(const APrinterName: string; const AData: TBytes); static;
    // Impressora de documento (Microsoft Print to PDF, XPS, OneNote, Fax): não entende ESC/POS.
    class function IsDocumentPrinter(const APrinterName: string): Boolean; static;
    // Envia o texto da comanda: ESC/POS (RAW) para térmica; página de texto (GDI) para impressora
    // de documento, que gera um PDF/XPS legível em vez de bytes de comando.
    class procedure SendTextToPrinter(const APrinterName, AText: string); static;
    class procedure SendToNetwork(const AHost: string; const APort: Integer; const AData: TBytes); static;
    // Impressoras instaladas no Windows (para a impressora do caixa).
    class function InstalledPrinters: TArray<string>; static;
  end;

implementation

uses
  Winapi.Windows, Winapi.WinSpool, System.Net.Socket, Vcl.Printers;

// QR Code modelo 2 em ESC/POS (GS ( k): modelo, módulo, correção M, dados e impressão.
function QrCommands(const AText: string): TBytes;
var
  Data: TBytes;
  Length_: Integer;
begin
  Data := TEncoding.UTF8.GetBytes(AText);
  Length_ := System.Length(Data) + 3;
  Result := TBytes.Create($1D, $28, $6B, 4, 0, $31, $41, $32, 0) +
    TBytes.Create($1D, $28, $6B, 3, 0, $31, $43, 6) +
    TBytes.Create($1D, $28, $6B, 3, 0, $31, $45, 49) +
    TBytes.Create($1D, $28, $6B, Length_ and $FF, Length_ shr 8, $31, $50, $30) +
    Data + TBytes.Create($1D, $28, $6B, 3, 0, $31, $51, $30, 10);
end;

class function TEscPos.Encode(const AText: string; const ACut: Boolean): TBytes;
var
  Encoding: TEncoding;
  Body: TBytes;
  Text, Line, Url: string;
  Lines: TArray<string>;
  I: Integer;
begin
  Text := AText.Replace(#13#10, #10).Replace(#13, #10);
  Encoding := TEncoding.GetEncoding(850);
  try
    Lines := Text.Split([#10]);
    Body := nil;
    for I := 0 to High(Lines) do
    begin
      Line := Lines[I];
      // Linha-marcador do servidor: o papel recebe o QR real, não o texto do marcador.
      if Line.StartsWith('[[QR:') and Line.EndsWith(']]') then
      begin
        Url := Line.Substring(5, Line.Length - 7);
        if Url <> '' then Body := Body + QrCommands(Url);
      end
      else
        Body := Body + Encoding.GetBytes(Line);
      if I < High(Lines) then Body := Body + TBytes.Create(10);
    end;
  finally
    Encoding.Free;
  end;
  Result := TBytes.Create($1B, $40, $1B, $74, 2) + Body + TBytes.Create(10, 10, 10, 10);
  if ACut then
    Result := Result + TBytes.Create($1D, $56, 66, 0);
end;

class procedure TEscPos.SendToPrinter(const APrinterName: string; const AData: TBytes);
var
  Handle: THandle;
  Info: TDocInfo1;
  Written: DWORD;
begin
  if Length(AData) = 0 then Exit;
  if not OpenPrinter(PChar(APrinterName), Handle, nil) then
    raise EPrinterError.CreateFmt('Impressora "%s" não encontrada: %s', [APrinterName, SysErrorMessage(GetLastError)]);
  try
    Info := Default(TDocInfo1);
    Info.pDocName := 'RhemAlice-Food';
    Info.pDatatype := 'RAW';
    if StartDocPrinter(Handle, 1, @Info) = 0 then
      raise EPrinterError.Create('Falha ao iniciar a impressão: ' + SysErrorMessage(GetLastError));
    try
      StartPagePrinter(Handle);
      if not WritePrinter(Handle, @AData[0], Length(AData), Written) or (Integer(Written) <> Length(AData)) then
        raise EPrinterError.Create('Falha ao enviar à impressora: ' + SysErrorMessage(GetLastError));
      EndPagePrinter(Handle);
    finally
      EndDocPrinter(Handle);
    end;
  finally
    ClosePrinter(Handle);
  end;
end;

class function TEscPos.IsDocumentPrinter(const APrinterName: string): Boolean;
const
  Markers: array[0..3] of string = ('PDF', 'XPS', 'ONENOTE', 'FAX');
var
  Name, Marker: string;
begin
  Name := UpperCase(APrinterName);
  for Marker in Markers do
    if Name.Contains(Marker) then
      Exit(True);
  Result := False;
end;

class procedure TEscPos.SendTextToPrinter(const APrinterName, AText: string);
var
  Lines: TArray<string>;
  Index, Y, LineHeight, Margin: Integer;
  Line: string;
begin
  if not IsDocumentPrinter(APrinterName) then
  begin
    SendToPrinter(APrinterName, Encode(AText));
    Exit;
  end;
  Index := Printer.Printers.IndexOf(APrinterName);
  if Index < 0 then
    raise EPrinterError.CreateFmt('Impressora "%s" não encontrada.', [APrinterName]);
  Printer.PrinterIndex := Index;
  Printer.Title := 'RhemAlice-Food';
  Lines := AText.Replace(#13#10, #10).Replace(#13, #10).Split([#10]);
  Printer.BeginDoc;
  try
    Printer.Canvas.Font.Name := 'Courier New';
    Printer.Canvas.Font.Size := 10;
    LineHeight := Printer.Canvas.TextHeight('Ag') + 4;
    Margin := Printer.Canvas.TextHeight('Ag') * 2;
    Y := Margin;
    for Line in Lines do
    begin
      if Y + LineHeight > Printer.PageHeight - Margin then
      begin
        Printer.NewPage;
        Y := Margin;
      end;
      Printer.Canvas.TextOut(Margin, Y, Line);
      Inc(Y, LineHeight);
    end;
    Printer.EndDoc;
  except
    Printer.Abort;
    raise;
  end;
end;

class procedure TEscPos.SendToNetwork(const AHost: string; const APort: Integer; const AData: TBytes);
var
  Socket: TSocket;
  Sent, Total: Integer;
begin
  if (APort < 1) or (APort > 65535) then
    raise EPrinterError.Create('Porta da impressora inválida.');
  Socket := TSocket.Create(TSocketType.TCP);
  try
    Socket.ConnectTimeout := 5000;
    Socket.SendTimeout := 5000;
    try
      Socket.Connect('', AHost, '', APort);
      Total := 0;
      while Total < Length(AData) do
      begin
        Sent := Socket.Send(AData, Total, Length(AData) - Total);
        if Sent <= 0 then
          raise EPrinterError.Create('A impressora não aceitou os dados.');
        Inc(Total, Sent);
      end;
      Socket.Close;
    except
      on E: EPrinterError do raise;
      on E: Exception do
        raise EPrinterError.CreateFmt('Impressora %s:%d sem resposta: %s', [AHost, APort, E.Message]);
    end;
  finally
    Socket.Free;
  end;
end;

class function TEscPos.InstalledPrinters: TArray<string>;
var I: Integer;
begin
  Result := nil;
  try
    for I := 0 to Printer.Printers.Count - 1 do
      Result := Result + [Printer.Printers[I]];
  except
    // Sem spooler ou sem impressoras: lista vazia (o caixa fica só com a prévia).
    Result := nil;
  end;
end;

end.
