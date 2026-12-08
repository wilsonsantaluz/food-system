unit RhemAliceFood.Infrastructure.Organization.EconomicGroupRepository;

interface

uses
  RhemAliceFood.Domain.Organization.EconomicGroup,
  RhemAliceFood.Domain.Organization.EconomicGroupRepository,
  RhemAliceFood.Infrastructure.Core.TrysilRepository;

type
  TEconomicGroupRepository = class(TRepository<TEconomicGroup>, IEconomicGroupRepository)
  strict protected
    procedure Loaded(const AEntity: TEconomicGroup); override;
    procedure MarkCreated(const AEntity: TEconomicGroup; const AAt: string); override;
    procedure MarkUpdated(const AEntity: TEconomicGroup; const AAt: string); override;
  end;

implementation

procedure TEconomicGroupRepository.Loaded(const AEntity: TEconomicGroup);
begin
  AEntity.Validate;
end;

procedure TEconomicGroupRepository.MarkCreated(const AEntity: TEconomicGroup; const AAt: string);
begin
  AEntity.Stamp(AAt, AAt);
end;

procedure TEconomicGroupRepository.MarkUpdated(const AEntity: TEconomicGroup; const AAt: string);
begin
  AEntity.Stamp(AEntity.CreatedAt, AAt);
end;

end.
