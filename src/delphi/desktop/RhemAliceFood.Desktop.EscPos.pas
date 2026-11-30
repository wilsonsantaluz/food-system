unit RhemAliceFood.Desktop.EscPos;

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
    class procedure SendToNetwork(const AHost: string; const APort: Integer; const AData: TBytes); static;
    // Impressoras instaladas no Windows (para a impressora do caixa).
    class function InstalledPrinters: TArray<string>; static;
  end;

implementation

uses
  Winapi.Windows, Winapi.WinSpool, System.Net.Socket, Vcl.Printers;

class function TEscPos.Encode(const AText: string; const ACut: Boolean): TBytes;
var
  Encoding: TEncoding;
  Body: TBytes;
  Text: string;
begin
  Text := AText.Replace(#13#10, #10).Replace(#13, #10);
  Encoding := TEncoding.GetEncoding(850);
  try
    Body := Encoding.GetBytes(Text);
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
