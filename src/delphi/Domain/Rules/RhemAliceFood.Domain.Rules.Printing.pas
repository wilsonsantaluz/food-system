unit RhemAliceFood.Domain.Rules.Printing;

// Regras puras de impressão (Fase 6): o servidor monta o texto da comanda de produção, da
// pré-conta e do comprovante de pagamento em linhas de largura fixa (bobina térmica: 32
// colunas = 58 mm, 48 = 80 mm). O Desktop só envia o texto à impressora (ESC/POS) ou mostra a
// prévia. Nada aqui depende de banco ou de VCL.
//
// Comanda de produção: setor, número e tipo do pedido, mesa ou cliente, endereço e entregador
// (entrega), observação, itens com adicionais e inclusos logo abaixo do item principal.
// Pré-conta e comprovante: itens com valores, subtotal, taxas, desconto, total, pagamentos e
// troco. A reimpressão leva a marca "REIMPRESSÃO" (PR-04).

interface

uses
  System.SysUtils;

type
  TTicketKind = (tkProduction, tkBill, tkReceipt);

  TTicketLine = record
    Quantity: Integer;
    Description, Note: string;
    // product, addon ou included. Adicionais e inclusos aparecem recuados sob o item.
    Kind: string;
    TotalCents: Int64;
  end;

  TTicketPayment = record
    Description: string;
    AmountCents: Int64;
  end;

  TTicket = record
    Kind: TTicketKind;
    Reprint: Boolean;
    Columns: Integer;
    CompanyName, SectorName, ChannelLabel, Table, CustomerName, CustomerPhone, Address, Courier, Note: string;
    // Fase 7: senha do pedido (vazia = sem senha).
    CallNumber: string;
    Number: Integer;
    // Data e hora locais já formatadas (dd/mm/aaaa hh:nn).
    When: string;
    Lines: TArray<TTicketLine>;
    Payments: TArray<TTicketPayment>;
    SubtotalCents, ServiceFeeCents, DeliveryFeeCents, DiscountCents, TotalCents, PaidCents, ChangeCents: Int64;
  end;

  TPrintRules = class
  public
    class function KindText(const AKind: TTicketKind): string; static;
    class function ParseKind(const AText: string; out AKind: TTicketKind): Boolean; static;
    class function ChannelLabel(const AChannel: string): string; static;
    class function Money(const ACents: Int64): string; static;
    // Quebra o texto em linhas de até AWidth caracteres (por palavra; palavra maior é cortada).
    class function Wrap(const AText: string; const AWidth: Integer): TArray<string>; static;
    // Texto à esquerda e valor à direita na mesma linha; se não couber, o valor vai na linha de baixo.
    class function Columns(const ALeft, ARight: string; const AWidth: Integer): string; static;
    class function Build(const ATicket: TTicket): string; static;
  end;

implementation

const
  KindNames: array[TTicketKind] of string = ('production', 'bill', 'receipt');
  KindTitles: array[TTicketKind] of string = ('PRODUÇÃO', 'PRÉ-CONTA', 'COMPROVANTE DE PAGAMENTO');

class function TPrintRules.KindText(const AKind: TTicketKind): string;
begin
  Result := KindNames[AKind];
end;

class function TPrintRules.ParseKind(const AText: string; out AKind: TTicketKind): Boolean;
var Kind: TTicketKind;
begin
  for Kind := Low(TTicketKind) to High(TTicketKind) do
    if KindNames[Kind] = AText then
    begin
      AKind := Kind;
      Exit(True);
    end;
  Result := False;
end;

class function TPrintRules.ChannelLabel(const AChannel: string): string;
begin
  if AChannel = 'salon' then Result := 'MESA'
  else if AChannel = 'counter' then Result := 'BALCÃO'
  else if AChannel = 'pickup' then Result := 'RETIRADA'
  else if AChannel = 'delivery' then Result := 'DELIVERY'
  else Result := UpperCase(AChannel);
end;

class function TPrintRules.Money(const ACents: Int64): string;
var Value: Int64;
begin
  Value := Abs(ACents);
  Result := Format('%d,%.2d', [Value div 100, Value mod 100]);
  if ACents < 0 then Result := '-' + Result;
end;

class function TPrintRules.Wrap(const AText: string; const AWidth: Integer): TArray<string>;
var
  Words: TArray<string>;
  Word, Line: string;
begin
  Result := nil;
  if AWidth < 1 then Exit;
  Line := '';
  Words := AText.Replace(#13, ' ').Replace(#10, ' ').Split([' '], TStringSplitOptions.ExcludeEmpty);
  for Word in Words do
  begin
    if Line = '' then Line := Word
    else if Length(Line) + 1 + Length(Word) <= AWidth then Line := Line + ' ' + Word
    else
    begin
      Result := Result + [Line];
      Line := Word;
    end;
    while Length(Line) > AWidth do
    begin
      Result := Result + [Copy(Line, 1, AWidth)];
      Line := Copy(Line, AWidth + 1, MaxInt);
    end;
  end;
  if Line <> '' then Result := Result + [Line];
end;

class function TPrintRules.Columns(const ALeft, ARight: string; const AWidth: Integer): string;
begin
  if Length(ALeft) + 1 + Length(ARight) <= AWidth then
    Result := ALeft + StringOfChar(' ', AWidth - Length(ALeft) - Length(ARight)) + ARight
  else
    Result := Copy(ALeft, 1, AWidth) + sLineBreak + StringOfChar(' ', AWidth - Length(ARight)) + ARight;
end;

class function TPrintRules.Build(const ATicket: TTicket): string;
var
  Width: Integer;
  Text: TStringBuilder;
  Line: TTicketLine;
  Payment: TTicketPayment;
  Production: Boolean;

  procedure Add(const AText: string);
  begin
    Text.Append(AText).Append(sLineBreak);
  end;

  procedure AddWrapped(const APrefix, AText: string);
  var Part: string; First: Boolean; Indent: string;
  begin
    First := True;
    Indent := StringOfChar(' ', Length(APrefix));
    for Part in Wrap(AText, Width - Length(APrefix)) do
    begin
      if First then Add(APrefix + Part) else Add(Indent + Part);
      First := False;
    end;
  end;

  procedure Center(const AText: string);
  var Part: string;
  begin
    for Part in Wrap(AText, Width) do
      Add(StringOfChar(' ', (Width - Length(Part)) div 2) + Part);
  end;

  procedure Rule;
  begin
    Add(StringOfChar('-', Width));
  end;

  procedure Amount(const ALabel: string; const ACents: Int64);
  begin
    Add(Columns(ALabel, Money(ACents), Width));
  end;

begin
  Width := ATicket.Columns;
  if Width < 32 then Width := 32;
  if Width > 64 then Width := 64;
  Production := ATicket.Kind = tkProduction;
  Text := TStringBuilder.Create;
  try
    if ATicket.Reprint then Center('*** REIMPRESSÃO ***');
    if (not Production) and (ATicket.CompanyName <> '') then Center(ATicket.CompanyName);
    if Production and (ATicket.SectorName <> '') then Center(UpperCase(ATicket.SectorName))
    else Center(KindTitles[ATicket.Kind]);
    Rule;
    Add(Columns(Format('PEDIDO %d', [ATicket.Number]), ATicket.ChannelLabel, Width));
    if ATicket.CallNumber <> '' then Center('SENHA ' + ATicket.CallNumber);
    if ATicket.When <> '' then Add(ATicket.When);
    if ATicket.Table <> '' then AddWrapped('Mesa: ', ATicket.Table);
    if ATicket.CustomerName <> '' then AddWrapped('Cliente: ', ATicket.CustomerName);
    if ATicket.CustomerPhone <> '' then AddWrapped('Fone: ', ATicket.CustomerPhone);
    if ATicket.Address <> '' then AddWrapped('End.: ', ATicket.Address);
    if ATicket.Courier <> '' then AddWrapped('Entregador: ', ATicket.Courier);
    if ATicket.Note <> '' then AddWrapped('Obs.: ', ATicket.Note);
    Rule;
    for Line in ATicket.Lines do
    begin
      if Line.Kind = 'product' then
      begin
        if Production then
          AddWrapped(Format('%dx ', [Line.Quantity]), UpperCase(Line.Description))
        else
          Add(Columns(Copy(Format('%dx %s', [Line.Quantity, Line.Description]), 1, Width - 12),
            Money(Line.TotalCents), Width));
      end
      else if Line.Kind = 'addon' then
      begin
        if Production or (Line.TotalCents = 0) then
          AddWrapped(Format('  + %dx ', [Line.Quantity]), Line.Description)
        else
          Add(Columns(Copy(Format('  + %dx %s', [Line.Quantity, Line.Description]), 1, Width - 12),
            Money(Line.TotalCents), Width));
      end
      else
        AddWrapped(Format('  = %dx ', [Line.Quantity]), Line.Description);
      if Line.Note <> '' then AddWrapped('    Obs.: ', Line.Note);
    end;
    if not Production then
    begin
      Rule;
      Amount('Subtotal', ATicket.SubtotalCents);
      if ATicket.ServiceFeeCents <> 0 then Amount('Taxa de serviço', ATicket.ServiceFeeCents);
      if ATicket.DeliveryFeeCents <> 0 then Amount('Taxa de entrega', ATicket.DeliveryFeeCents);
      if ATicket.DiscountCents <> 0 then Amount('Desconto', -ATicket.DiscountCents);
      Amount('TOTAL', ATicket.TotalCents);
      if Length(ATicket.Payments) > 0 then
      begin
        Rule;
        for Payment in ATicket.Payments do Amount(Payment.Description, Payment.AmountCents);
        if ATicket.ChangeCents <> 0 then Amount('Troco', ATicket.ChangeCents);
        Amount('Falta pagar', ATicket.TotalCents - (ATicket.PaidCents - ATicket.ChangeCents));
      end;
      Rule;
      Center('NÃO É DOCUMENTO FISCAL');
    end;
    Result := Text.ToString;
  finally
    Text.Free;
  end;
end;

end.
