unit RhemAliceFood.Application.Catalog.ProductOptionGroupPorts;

// Porta de persistência e base dos casos de uso de pergunta do produto.

interface

uses
  RhemAliceFood.Application.Core.ScopedUseCase, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Catalog.ProductOptionGroup;

type
  IProductOptionGroupRepository = interface
    ['{06385330-A4A2-5463-8769-76C4347F5C11}']
    function Find(const ACompanyId, AEstablishmentId, AId: string; out AProductOptionGroup: TProductOptionGroup): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TProductOptionGroup>;
    procedure Insert(const AProductOptionGroup: TProductOptionGroup);
    // False quando a versão esperada não é a atual.
    function Update(const AProductOptionGroup: TProductOptionGroup; const AExpectedVersion: Integer): Boolean;
    // ERecordInUse quando há dependências.
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
    function ReferenceState(const AField, ACompanyId, AEstablishmentId, AId: string): TReferenceState;
  end;

  TProductOptionGroupUseCase = class(TScopedUseCase<IProductOptionGroupRepository>)
  protected
    // AIsNew: toda referência informada precisa estar ativa.
    procedure CheckReferences(const AProductOptionGroup, APrevious: TProductOptionGroup; const AIsNew: Boolean);
  end;

  TProductOptionGroupUseCaseClass = class of TProductOptionGroupUseCase;

implementation

procedure TProductOptionGroupUseCase.CheckReferences(const AProductOptionGroup, APrevious: TProductOptionGroup; const AIsNew: Boolean);
begin
  if AProductOptionGroup.ProductId <> '' then
    CheckTarget(FRepository.ReferenceState('product_id', AProductOptionGroup.CompanyId, '',
      AProductOptionGroup.ProductId), 'product_id', AIsNew or (AProductOptionGroup.ProductId <> APrevious.ProductId));
  if AProductOptionGroup.OptionGroupId <> '' then
    CheckTarget(FRepository.ReferenceState('option_group_id', AProductOptionGroup.CompanyId, '',
      AProductOptionGroup.OptionGroupId), 'option_group_id', AIsNew or (AProductOptionGroup.OptionGroupId <> APrevious.OptionGroupId));
end;

end.
