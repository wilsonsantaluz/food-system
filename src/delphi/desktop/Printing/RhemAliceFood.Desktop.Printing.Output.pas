unit RhemAliceFood.Desktop.Printing.Output;

// Saída física: ESC/POS (impressora do Windows ou de rede) e DANFE NFC-e (ACBr + Fortes).

interface

uses
  System.SysUtils, RhemAliceFood.Desktop.Printing.QueueController;

function NewPrinterOutput: IPrinterOutput;

implementation

uses
  RhemAliceFood.Desktop.Printing.EscPos, RhemAliceFood.Desktop.Fiscal.Danfe;

type
  TPrinterOutput = class(TInterfacedObject, IPrinterOutput)
  public
    procedure SendText(const APrinter, AContent: string);
    procedure SendNetworkText(const AHost: string; const APort: Integer; const AContent: string);
    procedure PrintDanfe(const AXml: string; const ALogo: TBytes; const AMediaType, APrinter: string);
  end;

procedure TPrinterOutput.SendText(const APrinter, AContent: string);
begin
  TEscPos.SendToPrinter(APrinter, TEscPos.Encode(AContent));
end;

procedure TPrinterOutput.SendNetworkText(const AHost: string; const APort: Integer; const AContent: string);
begin
  TEscPos.SendToNetwork(AHost, APort, TEscPos.Encode(AContent));
end;

procedure TPrinterOutput.PrintDanfe(const AXml: string; const ALogo: TBytes; const AMediaType, APrinter: string);
begin
  TDanfePrinter.Print(AXml, ALogo, AMediaType, APrinter);
end;

function NewPrinterOutput: IPrinterOutput;
begin
  Result := TPrinterOutput.Create;
end;

end.
