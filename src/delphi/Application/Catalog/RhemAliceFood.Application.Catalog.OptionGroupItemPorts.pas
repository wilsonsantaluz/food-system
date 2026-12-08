unit RhemAliceFood.Application.Catalog.OptionGroupItemPorts;

// Porta de persistência e base dos casos de uso de opção.

interface

uses
  RhemAliceFood.Application.Core.ScopedUseCase, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Catalog.OptionGroupItem;

type
  IOptionGroupItemRepository = interface
    ['{9BBC596B-C458-5541-AFAE-1E762DBA767F}']
    function Find(const ACompanyId, AEstablishmentId, AId: string; out AOptionGroupItem: TOptionGroupItem): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TOptionGroupItem>;
    procedure Insert(const AOptionGroupItem: TOptionGroupItem);
    // False quando a versão esperada não é a atual.
    function Update(const AOptionGroupItem: TOptionGroupItem; const AExpectedVersion: Integer): Boolean;
    // ERecordInUse quando há dependências.
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
    function ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
  end;

  TOptionGroupItemUseCase = class(TScopedUseCase<IOptionGroupItemRepository>)
  protected
    // AIsNew: toda referência informada precisa estar ativa.
    procedure CheckReferences(const AOptionGroupItem, APrevious: TOptionGroupItem; const AIsNew: Boolean);
  end;

  TOptionGroupItemUseCaseClass = class of TOptionGroupItemUseCase;

implementation

procedure TOptionGroupItemUseCase.CheckReferences(const AOptionGroupItem, APrevious: TOptionGroupItem; const AIsNew: Boolean);
begin
  if AOptionGroupItem.OptionGroupId <> '' then
    CheckTarget(FRepository.ReferenceState('option_group_id', AOptionGroupItem.CompanyId, '',
      AOptionGroupItem.OptionGroupId), 'option_group_id', AIsNew or (AOptionGroupItem.OptionGroupId <> APrevious.OptionGroupId));
  if AOptionGroupItem.ProductId <> '' then
    CheckTarget(FRepository.ReferenceState('product_id', AOptionGroupItem.CompanyId, '',
      AOptionGroupItem.ProductId), 'product_id', AIsNew or (AOptionGroupItem.ProductId <> APrevious.ProductId));
end;

end.
