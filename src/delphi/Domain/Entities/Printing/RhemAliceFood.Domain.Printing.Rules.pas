unit RhemAliceFood.Domain.Printing.Rules;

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
    // Cartão-comanda / nome da comanda ('' = comanda principal da mesa).
    TabName: string;
    Number: Integer;
    // Data e hora locais já formatadas (dd/mm/aaaa hh:nn).
    When: string;
    Lines: TArray<TTicketLine>;
    Payments: TArray<TTicketPayment>;
    SubtotalCents, ServiceFeeCents, DeliveryFeeCents, DiscountCents, TotalCents, PaidCents, ChangeCents: Int64;
  end;

  // Fase 8: DANFE NFC-e em texto (bobina). A linha "[QR]<url>" vira QR Code no ESC/POS.
  TDanfeLine = record
    Code, Description, UnitCode: string;
    Quantity: Integer;
    UnitCents, TotalCents: Int64;
  end;

  TDanfeTicket = record
    Columns: Integer;
    Reprint, Contingency, Homologation: Boolean;
    LegalName, Cnpj, StateRegistration, Address, CustomerDocument: string;
    Number, Series: Integer;
    IssuedAt, AccessKey, ConsultUrl, QrCode, Protocol, AuthorizedAt: string;
    Lines: TArray<TDanfeLine>;
    Payments: TArray<TTicketPayment>;
    ProductsCents, DiscountCents, OtherCents, TotalCents, ChangeCents: Int64;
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
    class function BuildDanfe(const ADanfe: TDanfeTicket): string; static;
    // Chave de acesso em grupos de 4 dígitos.
    class function FormatKey(const AKey: string): string; static;
    class function FormatCnpj(const ACnpj: string): string; static;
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
    if Production and (ATicket.SectorName <> '') then Center(AnsiUpperCase(ATicket.SectorName))
    else Center(KindTitles[ATicket.Kind]);
    Rule;
    Add(Columns(Format('PEDIDO %d', [ATicket.Number]), ATicket.ChannelLabel, Width));
    if ATicket.CallNumber <> '' then Center('SENHA ' + ATicket.CallNumber);
    if ATicket.TabName <> '' then Center('COMANDA ' + AnsiUpperCase(ATicket.TabName));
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
          AddWrapped(Format('%dx ', [Line.Quantity]), AnsiUpperCase(Line.Description))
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


class function TPrintRules.FormatKey(const AKey: string): string;
var I: Integer;
begin
  Result := '';
  for I := 1 to Length(AKey) do
  begin
    Result := Result + AKey[I];
    if (I mod 4 = 0) and (I < Length(AKey)) then Result := Result + ' ';
  end;
end;

class function TPrintRules.FormatCnpj(const ACnpj: string): string;
begin
  if Length(ACnpj) = 14 then
    Result := Copy(ACnpj, 1, 2) + '.' + Copy(ACnpj, 3, 3) + '.' + Copy(ACnpj, 6, 3) + '/' + Copy(ACnpj, 9, 4) + '-' +
      Copy(ACnpj, 13, 2)
  else if Length(ACnpj) = 11 then
    Result := Copy(ACnpj, 1, 3) + '.' + Copy(ACnpj, 4, 3) + '.' + Copy(ACnpj, 7, 3) + '-' + Copy(ACnpj, 10, 2)
  else
    Result := ACnpj;
end;

class function TPrintRules.BuildDanfe(const ADanfe: TDanfeTicket): string;
var
  Width: Integer;
  Text: TStringBuilder;
  Line: TDanfeLine;
  Payment: TTicketPayment;

  procedure Add(const AText: string);
  begin
    Text.Append(AText).Append(sLineBreak);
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

var
  Part: string;
begin
  Width := ADanfe.Columns;
  if Width < 32 then Width := 32;
  if Width > 64 then Width := 64;
  Text := TStringBuilder.Create;
  try
    if ADanfe.Reprint then Center('*** REIMPRESSÃO ***');
    Center(ADanfe.LegalName);
    Center('CNPJ ' + FormatCnpj(ADanfe.Cnpj) + '  IE ' + ADanfe.StateRegistration);
    Center(ADanfe.Address);
    Rule;
    Center('DANFE NFC-e - Documento Auxiliar da Nota Fiscal de Consumidor Eletrônica');
    if ADanfe.Homologation then
    begin
      Center('EMITIDA EM AMBIENTE DE HOMOLOGAÇÃO');
      Center('SEM VALOR FISCAL');
    end;
    if ADanfe.Contingency then
    begin
      Center('EMITIDA EM CONTINGÊNCIA');
      Center('Pendente de autorização');
    end;
    Rule;
    for Line in ADanfe.Lines do
    begin
      for Part in Wrap(Line.Code + ' ' + Line.Description, Width) do Add(Part);
      Add(Columns(Format('  %d %s x %s', [Line.Quantity, Line.UnitCode, Money(Line.UnitCents)]),
        Money(Line.TotalCents), Width));
    end;
    Rule;
    Add(Columns('Qtde. total de itens', IntToStr(Length(ADanfe.Lines)), Width));
    Amount('Valor total R$', ADanfe.ProductsCents);
    if ADanfe.DiscountCents <> 0 then Amount('Desconto R$', -ADanfe.DiscountCents);
    if ADanfe.OtherCents <> 0 then Amount('Acréscimos R$', ADanfe.OtherCents);
    Amount('Valor a pagar R$', ADanfe.TotalCents);
    Add(Columns('FORMA DE PAGAMENTO', 'VALOR PAGO R$', Width));
    for Payment in ADanfe.Payments do Amount(Payment.Description, Payment.AmountCents);
    if ADanfe.ChangeCents <> 0 then Amount('Troco R$', ADanfe.ChangeCents);
    Rule;
    Center('Consulte pela Chave de Acesso em');
    Center(ADanfe.ConsultUrl);
    Center(FormatKey(ADanfe.AccessKey));
    Rule;
    if ADanfe.CustomerDocument = '' then
      Center('CONSUMIDOR NÃO IDENTIFICADO')
    else
      Center('CONSUMIDOR CPF/CNPJ ' + FormatCnpj(ADanfe.CustomerDocument));
    Center(Format('NFC-e nº %d Série %d %s', [ADanfe.Number, ADanfe.Series, ADanfe.IssuedAt]));
    if ADanfe.Protocol <> '' then
    begin
      Center('Protocolo de autorização: ' + ADanfe.Protocol);
      Center('Data de autorização: ' + ADanfe.AuthorizedAt);
    end
    else if ADanfe.Contingency then
      Center('Via do consumidor - transmitir em até 24 horas');
    if ADanfe.QrCode <> '' then
      Add('[QR]' + ADanfe.QrCode);
    Result := Text.ToString;
  finally
    Text.Free;
  end;
end;

end.
