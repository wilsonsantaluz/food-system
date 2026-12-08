unit RhemAliceFood.Domain.Organization.EconomicGroupRepository;

interface

uses
  RhemAliceFood.Domain.Core.Repositories, RhemAliceFood.Domain.Organization.EconomicGroup;

type
  IEconomicGroupRepository = interface
    ['{5B0C0E7A-3C51-4E8F-9A1D-6F2B7C4D8E01}']
    // Entidade nova, ainda não gravada (chame Define e depois Add).
    function New: TEconomicGroup;
    // nil quando não existe.
    function FindById(const AId: string): TEconomicGroup;
    function List(const AQuery: TListQuery): TListResult<TEconomicGroup>;
    procedure Add(const AGroup: TEconomicGroup);
    // Grava com a versão carregada; outra gravação concorrente → EVersionConflict.
    procedure Update(const AGroup: TEconomicGroup);
  end;

implementation

end.
