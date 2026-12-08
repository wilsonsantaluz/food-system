unit RhemAliceFood.Application.Orders.SubmitTabletOrder;

// Envio do carrinho: transacional (tudo ou nada) e idempotente pela chave do terminal. Com
// PriceChanges preenchido nada foi gravado (409 price_changed).

interface

uses
  RhemAliceFood.Application.Core.Access, System.SysUtils, RhemAliceFood.Application.Core.UnitOfWork,
  RhemAliceFood.Application.Core.Scopes, RhemAliceFood.Domain.Catalog.Views, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Core.Exceptions, RhemAliceFood.Domain.SelfService.TerminalRules, RhemAliceFood.Domain.Catalog.OptionRules,
  RhemAliceFood.Domain.Orders.Rules, RhemAliceFood.Domain.Customers.Account, RhemAliceFood.Domain.Orders.DeliveryRules,
  RhemAliceFood.Application.Stock.Ports, RhemAliceFood.Application.Orders.Ports,
  RhemAliceFood.Application.Orders.UseCase;

type
  TSubmitTabletOrder = class(TOrderUseCase)
  public
    function Execute(const ASecret: string; const ARequest: TTabletSubmissionRequest;
      const ARequestId, AOrigin: string): TTabletSubmission;
  end;

implementation

uses
  RhemAliceFood.Application.Core.Errors, System.DateUtils, RhemAliceFood.Domain.Core.Formats;

function TSubmitTabletOrder.Execute(const ASecret: string; const ARequest: TTabletSubmissionRequest;
  const ARequestId, AOrigin: string): TTabletSubmission;
var
  Actor: TTabletActor;
  Order: TOrder;
  Row: TTabletSubmissionRow;
  Scope: TRecordScope;
  Menu: TArray<TMenuViewItem>;
  Items: TArray<TOrderItem>;
  Children: TArray<TArray<TOrderItem>>;
  Changes: TArray<TTabletPriceChange>;
  Change: TTabletPriceChange;
  Line: TTabletLine;
  Child: TOrderItem;
  MainIds: TArray<string>;
  Hash, AttendanceId, Now: string;
  I: Integer;
  LineTotal, Total: Int64;
begin
  // Formato antes da transação (o controlador já recusou campos desconhecidos e valores do cliente).
  if not TTerminalRules.ValidIdempotencyKey(ARequest.IdempotencyKey) then
    raise EDomainValidation.Create('invalid_field:idempotency_key');
  // '' = o tablet não viu comanda aberta: com autoatendimento, o envio abre a mesa.
  AttendanceId := LowerCase(ARequest.AttendanceId);
  if (AttendanceId <> '') and not IsCanonicalId(AttendanceId) then
    raise EDomainValidation.Create('invalid_field:attendance_id');
  if (Length(ARequest.Lines) < 1) or (Length(ARequest.Lines) > TabletMaxLines) then
    raise EDomainValidation.Create('invalid_field:items');
  for I := 0 to High(ARequest.Lines) do
  begin
    Line := ARequest.Lines[I];
    if (Line.Quantity < 1) or (Line.Quantity > TabletMaxQuantity) then
      raise ETabletLineRejected.Create('invalid_field:quantity', I);
    if Length(Line.Note) > 140 then
      raise ETabletLineRejected.Create('invalid_field:note', I);
    if Line.ExpectedTotalCents < 0 then
      raise ETabletLineRejected.Create('invalid_field:expected_total_cents', I);
  end;
  Hash := TTerminalRules.SubmissionHash(AttendanceId, ARequest.Lines);
  Actor := StartTablet(ASecret);
  try
    // A comanda fica travada até o commit: lançamentos e fechamento do Desktop e outro envio do
    // tablet esperam. O segundo toque no botão (ou o reenvio após timeout) encontra a submissão.
    if (AttendanceId <> '') and not FRepository.Lock(Actor.EstablishmentId, AttendanceId) then
      raise EOrderConflict.Create('attendance_changed');
    if FRepository.FindSubmission(Actor.TerminalId, ARequest.IdempotencyKey, Row) then
    begin
      if (Row.ContentHash <> Hash) or ((AttendanceId <> '') and (Row.OrderId <> AttendanceId)) then
        raise EOrderConflict.Create('idempotency_key_reused');
      if not FRepository.Find(Actor.EstablishmentId, Row.OrderId, True, Order) then
        raise ERecordNotFound.Create('not_found');
      Result := SubmissionResult(Order, Row);
      Result.Replayed := True;
      FWork.Commit;
      Exit;
    end;
    // Fase 9.7: terminal sem mesa (nenhuma sessão iniciada pelo garçom) não abre comanda.
    if Actor.TableId = '' then
      raise EOrderConflict.Create('attendance_required');
    if AttendanceId = '' then
      AttendanceId := OpenTabletOrder(Actor);
    // Só a comanda de salão da mesa do terminal (id de outra mesa, filial ou atendimento anterior
    // transferido não vale). Encerrada (em fechamento, paga, cancelada): nada é incluído.
    if not FRepository.Find(Actor.EstablishmentId, AttendanceId, True, Order) or (Order.Channel <> 'salon') or
      (Order.TableId <> Actor.TableId) then
      raise EOrderConflict.Create('attendance_changed');
    if Order.Status <> osOpen then
      raise EOrderConflict.Create('attendance_closed');
    Scope.CompanyId := Actor.CompanyId;
    Scope.EstablishmentId := Actor.EstablishmentId;
    Now := UtcNowText;
    Menu := FCatalog.MenuView(Scope.CompanyId, Scope.EstablishmentId, 'salon', Now);
    Row := Default(TTabletSubmissionRow);
    Row.Id := LowerCase(TGUID.NewGuid.ToString.Substring(1, 36));
    SetLength(Items, Length(ARequest.Lines));
    SetLength(Children, Length(ARequest.Lines));
    Changes := nil;
    Total := 0;
    // Primeiro calcula todas as linhas com as regras do Desktop; nada é gravado se uma falhar.
    for I := 0 to High(ARequest.Lines) do
    begin
      Line := ARequest.Lines[I];
      try
        Items[I] := NewProductItem(Order, Menu, Line.ProductId, Line.Quantity, Line.Note);
        Items[I].CreatedBy := Actor.TerminalId;
        Items[I].Origin := 'tablet';
        Items[I].SubmissionId := Row.Id;
        Children[I] := PriceOptions(Order, Items[I], Menu, Line.Options);
      except
        on E: EDomainValidation do
          raise ETabletLineRejected.Create(E.Message, I);
      end;
      LineTotal := Items[I].TotalCents;
      for Child in Children[I] do
        Inc(LineTotal, Child.TotalCents);
      Inc(Total, LineTotal);
      // O valor do cliente só é comparado: preço diferente do vigente pede nova confirmação.
      if LineTotal <> Line.ExpectedTotalCents then
      begin
        Change.Index := I;
        Change.ExpectedTotalCents := Line.ExpectedTotalCents;
        Change.TotalCents := LineTotal;
        Change.UnitPriceCents := Items[I].UnitPriceCents;
        Changes := Changes + [Change];
      end;
    end;
    if Length(Changes) > 0 then
    begin
      FWork.Rollback;
      Result := Default(TTabletSubmission);
      Result.AttendanceId := Order.Id;
      Result.IdempotencyKey := ARequest.IdempotencyKey;
      Result.PriceChanges := Changes;
      Exit;
    end;
    Row.CompanyId := Actor.CompanyId;
    Row.EstablishmentId := Actor.EstablishmentId;
    Row.TerminalId := Actor.TerminalId;
    Row.OrderId := Order.Id;
    Row.IdempotencyKey := ARequest.IdempotencyKey;
    Row.ContentHash := Hash;
    Row.ItemCount := Length(Items);
    Row.TotalCents := Total;
    Row.CreatedAt := Now;
    FRepository.InsertSubmission(Row);
    MainIds := nil;
    for I := 0 to High(Items) do
    begin
      InsertLine(Order, Items[I], Children[I]);
      MainIds := MainIds + [Items[I].Id];
    end;
    // Como o Send do Desktop, mas só com os itens deste envio (pendentes do garçom não saem).
    FRepository.MarkSubmissionSent(Order.Id, Row.Id, Now);
    for I := 0 to High(Order.Items) do
      if Order.Items[I].SubmissionId = Row.Id then
      begin
        Order.Items[I].Status := isSent;
        Order.Items[I].SentAt := Now;
      end;
    Recalculate(Order);
    Inc(Order.Version);
    FRepository.Update(Order);
    // Fase D: produção criada na mesma transação, independente da impressão.
    if FProductionQueue <> nil then
      FProductionQueue.OrderSent(ProductionSources(Order, MainIds, Now), '', Actor.TerminalId);
    // Comanda de produção por setor na mesma transação: reenvio não imprime de novo.
    if FPrintQueue <> nil then
      FPrintQueue.OrderSent(Order, MainIds, '', Actor.TerminalId);
    FTablet.Audit('tablet.orders.submit', 'success', Actor, ARequestId, AOrigin);
    // Recarrega pelo id do envio (Order é parâmetro out de Find: não passar Order.Id).
    if not FRepository.Find(Actor.EstablishmentId, Row.OrderId, True, Order) then
      raise ERecordNotFound.Create('not_found');
    Result := SubmissionResult(Order, Row);
    FWork.Commit;
  except
    on E: Exception do
    begin
      Fail(E);
      raise;
    end;
  end;
end;

end.
