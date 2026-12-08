unit RhemAliceFood.Domain.Stock.NfeRules;

// Leitura segura de NF-e (XML) para a entrada de estoque (ST03). Somente extrai os dados
// necessários ao recebimento: fornecedor, documento/chave e itens (produto, unidade,
// quantidade e custo unitário). Nenhuma emissão fiscal é feita aqui e nenhum valor é
// arredondado por ponto flutuante: quantidades viram milésimos (Int64) e custos, centavos.
// O parser rejeita DOCTYPE/ENTIDADE externa (sem resolução de entidades) e XML malformado.

interface

uses
  System.SysUtils;

type
  ENfeParseError = class(Exception);

  TNfeItem = record
    Number, ProductCode, Ean, Description, UnitCode: string;
    QuantityMilli, UnitCostCents: Int64;
  end;

  TNfeDocument = record
    AccessKey, Number, SupplierName, SupplierDocument: string;
    Items: TArray<TNfeItem>;
  end;

  TNfeXml = class
  public
    // Extrai o documento NF-e. Levanta ENfeParseError para XML inválido/inseguro ou sem os
    // campos obrigatórios (infNFe, chave, itens, cProd, uCom, qCom, vUnCom).
    class function Parse(const AXml: string): TNfeDocument; static;
    // Converte um decimal textual ("10.0000", "3,50") para inteiro escalado, arredondando
    // ao algarismo seguinte (meio para cima). Sem ponto flutuante.
    class function ScaleDecimal(const AText: string; const AScale: Integer): Int64; static;
    class function QuantityMilliFromText(const AText: string): Int64; static;
    class function UnitCostCentsFromText(const AText: string): Int64; static;
  end;

implementation

uses
  Xml.XMLIntf, Xml.XMLDoc;

const
  MaxAmountTextLength = 20;

function LocalName(const AName: string): string;
var
  P: Integer;
begin
  P := LastDelimiter(':', AName);
  Result := Copy(AName, P + 1, MaxInt);
end;

function ChildElement(const AParent: IXMLNode; const AName: string): IXMLNode;
var
  I: Integer;
  Node: IXMLNode;
begin
  Result := nil;
  if not Assigned(AParent) then Exit;
  for I := 0 to AParent.ChildNodes.Count - 1 do
  begin
    Node := AParent.ChildNodes[I];
    if (Node.NodeType = ntElement) and SameText(LocalName(Node.NodeName), AName) then
      Exit(Node);
  end;
end;

// Busca em profundidade o primeiro elemento com o nome local indicado (tolera prefixos de
// namespace e o invólucro nfeProc em torno de NFe/infNFe).
function FindElement(const ANode: IXMLNode; const AName: string): IXMLNode;
var
  I: Integer;
  Node: IXMLNode;
begin
  Result := nil;
  if not Assigned(ANode) then Exit;
  for I := 0 to ANode.ChildNodes.Count - 1 do
  begin
    Node := ANode.ChildNodes[I];
    if Node.NodeType <> ntElement then Continue;
    if SameText(LocalName(Node.NodeName), AName) then Exit(Node);
    Result := FindElement(Node, AName);
    if Assigned(Result) then Exit;
  end;
end;

function FindAttribute(const ANode: IXMLNode; const AName: string): IXMLNode;
var
  I: Integer;
  Node: IXMLNode;
begin
  Result := nil;
  if not Assigned(ANode) then Exit;
  for I := 0 to ANode.AttributeNodes.Count - 1 do
  begin
    Node := ANode.AttributeNodes[I];
    if SameText(LocalName(Node.NodeName), AName) then Exit(Node);
  end;
end;

function ChildText(const AParent: IXMLNode; const AName: string): string;
var
  Node: IXMLNode;
begin
  Node := ChildElement(AParent, AName);
  if Assigned(Node) then Result := Trim(Node.Text) else Result := '';
end;

function ContainsUnsafeMarkup(const AXml: string): Boolean;
var
  Upper: string;
begin
  Upper := UpperCase(AXml);
  Result := (Pos('<!DOCTYPE', Upper) > 0) or (Pos('<!ENTITY', Upper) > 0);
end;

function NormalizeAccessKey(const AValue: string): string;
var
  I: Integer;
  Digits: string;
begin
  Digits := '';
  for I := 1 to Length(AValue) do
    if CharInSet(AValue[I], ['0'..'9']) then Digits := Digits + AValue[I];
  // O atributo Id da infNFe é "NFe" + 44 dígitos; guardamos apenas a chave.
  if Length(Digits) >= 44 then Result := Copy(Digits, Length(Digits) - 43, 44)
  else Result := Digits;
end;

class function TNfeXml.ScaleDecimal(const AText: string; const AScale: Integer): Int64;
var
  Text, IntPart, FracPart: string;
  I, DotPos: Integer;
  Negative, RoundUp: Boolean;
  IntValue, Fraction, Value, Digit, Factor, MaxIntValue: UInt64;
begin
  if (AScale < 0) or (AScale > 9) then raise ENfeParseError.Create('invalid_scale');
  Text := Trim(AText);
  if Text = '' then raise ENfeParseError.Create('missing_number');
  if Length(Text) > MaxAmountTextLength then raise ENfeParseError.Create('number_out_of_range');
  Negative := False;
  if (Text[1] = '-') or (Text[1] = '+') then
  begin
    Negative := Text[1] = '-';
    Delete(Text, 1, 1);
  end;
  if Text = '' then raise ENfeParseError.Create('invalid_number');

  DotPos := 0;
  for I := 1 to Length(Text) do
  begin
    if CharInSet(Text[I], ['0'..'9']) then Continue;
    if (Text[I] = '.') or (Text[I] = ',') then
    begin
      if DotPos <> 0 then raise ENfeParseError.Create('invalid_number');
      DotPos := I;
      Continue;
    end;
    raise ENfeParseError.Create('invalid_number');
  end;

  if DotPos = 0 then
  begin
    IntPart := Text;
    FracPart := '';
  end
  else
  begin
    IntPart := Copy(Text, 1, DotPos - 1);
    FracPart := Copy(Text, DotPos + 1, MaxInt);
  end;
  if (IntPart = '') and (FracPart = '') then raise ENfeParseError.Create('invalid_number');
  if IntPart = '' then IntPart := '0';

  Factor := 1;
  for I := 1 to AScale do Factor := Factor * 10;

  // Parte inteira com verificação de overflow antes de multiplicar pela escala.
  IntValue := 0;
  MaxIntValue := UInt64(High(Int64)) div Factor;
  for I := 1 to Length(IntPart) do
  begin
    Digit := Ord(IntPart[I]) - Ord('0');
    if IntValue > (MaxIntValue - Digit) div 10 then raise ENfeParseError.Create('number_out_of_range');
    IntValue := IntValue * 10 + Digit;
  end;
  Value := IntValue * Factor;

  RoundUp := False;
  if Length(FracPart) > AScale then
  begin
    RoundUp := FracPart[AScale + 1] >= '5';
    FracPart := Copy(FracPart, 1, AScale);
  end;
  while Length(FracPart) < AScale do FracPart := FracPart + '0';

  Fraction := 0;
  for I := 1 to Length(FracPart) do
    Fraction := Fraction * 10 + (Ord(FracPart[I]) - Ord('0'));
  if Value > UInt64(High(Int64)) - Fraction then raise ENfeParseError.Create('number_out_of_range');
  Value := Value + Fraction;
  if RoundUp then
  begin
    if Value = UInt64(High(Int64)) then raise ENfeParseError.Create('number_out_of_range');
    Inc(Value);
  end;

  Result := Int64(Value);
  if Negative then Result := -Result;
end;

class function TNfeXml.QuantityMilliFromText(const AText: string): Int64;
begin
  Result := ScaleDecimal(AText, 3);
end;

class function TNfeXml.UnitCostCentsFromText(const AText: string): Int64;
begin
  Result := ScaleDecimal(AText, 2);
end;

class function TNfeXml.Parse(const AXml: string): TNfeDocument;
var
  Doc: IXMLDocument;
  Root, Inf, Ide, Emit, Det, Prod, Attr: IXMLNode;
  I, Count: Integer;
  Item: TNfeItem;
  Ean: string;
begin
  Result := Default(TNfeDocument);
  if Trim(AXml) = '' then raise ENfeParseError.Create('empty_xml');
  if ContainsUnsafeMarkup(AXml) then raise ENfeParseError.Create('unsafe_xml');

  Doc := TXMLDocument.Create(nil);
  try
    // Sem resolução de entidades externas e sem validação de DTD.
    Doc.ParseOptions := [];
    Doc.Options := [];
    try
      Doc.LoadFromXML(AXml);
    except
      on E: Exception do raise ENfeParseError.Create('malformed_xml');
    end;
    Root := Doc.DocumentElement;
    if not Assigned(Root) then raise ENfeParseError.Create('malformed_xml');

    Inf := FindElement(Root, 'infNFe');
    if not Assigned(Inf) then raise ENfeParseError.Create('missing_infNFe');

    Attr := FindAttribute(Inf, 'Id');
    if Assigned(Attr) then Result.AccessKey := NormalizeAccessKey(Attr.Text);
    if Length(Result.AccessKey) <> 44 then raise ENfeParseError.Create('missing_access_key');

    Ide := ChildElement(Inf, 'ide');
    Result.Number := ChildText(Ide, 'nNF');
    if Result.Number = '' then raise ENfeParseError.Create('missing_document_number');

    Emit := ChildElement(Inf, 'emit');
    Result.SupplierName := ChildText(Emit, 'xNome');
    Result.SupplierDocument := ChildText(Emit, 'CNPJ');
    if Result.SupplierDocument = '' then Result.SupplierDocument := ChildText(Emit, 'CPF');

    Count := 0;
    for I := 0 to Inf.ChildNodes.Count - 1 do
    begin
      Det := Inf.ChildNodes[I];
      if (Det.NodeType <> ntElement) or not SameText(LocalName(Det.NodeName), 'det') then Continue;
      Prod := ChildElement(Det, 'prod');
      if not Assigned(Prod) then raise ENfeParseError.Create('missing_product');

      Item := Default(TNfeItem);
      Item.Number := IntToStr(Count + 1);
      Attr := FindAttribute(Det, 'nItem');
      if Assigned(Attr) and (Trim(Attr.Text) <> '') then Item.Number := Trim(Attr.Text);
      Item.ProductCode := ChildText(Prod, 'cProd');
      if Item.ProductCode = '' then raise ENfeParseError.Create('missing_product_code');
      Ean := ChildText(Prod, 'cEAN');
      if SameText(Ean, 'SEM GTIN') then Ean := '';
      Item.Ean := Ean;
      Item.Description := ChildText(Prod, 'xProd');
      Item.UnitCode := ChildText(Prod, 'uCom');
      if Item.UnitCode = '' then raise ENfeParseError.Create('missing_unit');
      Item.QuantityMilli := QuantityMilliFromText(ChildText(Prod, 'qCom'));
      if Item.QuantityMilli <= 0 then raise ENfeParseError.Create('invalid_quantity');
      Item.UnitCostCents := UnitCostCentsFromText(ChildText(Prod, 'vUnCom'));
      if Item.UnitCostCents < 0 then raise ENfeParseError.Create('invalid_cost');

      Result.Items := Result.Items + [Item];
      Inc(Count);
    end;
    if Count = 0 then raise ENfeParseError.Create('missing_items');
  finally
    Doc := nil;
  end;
end;

end.
