unit RhemAliceFood.Application.Catalog.OptionGroupPorts;

// Porta de persistência e base dos casos de uso de pergunta.

interface

uses
  RhemAliceFood.Application.Core.ScopedUseCase, RhemAliceFood.Domain.Core.Listing,
  RhemAliceFood.Domain.Catalog.OptionGroup;

type
  IOptionGroupRepository = interface
    ['{8B06013E-2805-5656-B0F0-7F26790DD29B}']
    function Find(const ACompanyId, AEstablishmentId, AId: string; out AOptionGroup: TOptionGroup): Boolean;
    function List(const ACompanyId, AEstablishmentId: string; const AQuery: TListQuery): TListResult<TOptionGroup>;
    procedure Insert(const AOptionGroup: TOptionGroup);
    // False quando a versão esperada não é a atual.
    function Update(const AOptionGroup: TOptionGroup; const AExpectedVersion: Integer): Boolean;
    // ERecordInUse quando há dependências.
    function Delete(const ACompanyId, AEstablishmentId, AId: string): Boolean;
  end;

  TOptionGroupUseCase = class(TScopedUseCase<IOptionGroupRepository>)
  end;

  TOptionGroupUseCaseClass = class of TOptionGroupUseCase;

implementation

end.
