unit RhemAliceFood.Infrastructure.Organization.EstablishmentRepository;

interface

uses
  RhemAliceFood.Domain.Organization.Establishment,
  RhemAliceFood.Domain.Organization.EstablishmentRepository,
  RhemAliceFood.Infrastructure.Core.TrysilRepository;

type
  TEstablishmentRepository = class(TRepository<TEstablishment>, IEstablishmentRepository)
  strict protected
    function ParentColumn: string; override;
    procedure Loaded(const AEntity: TEstablishment); override;
    procedure MarkCreated(const AEntity: TEstablishment; const AAt: string); override;
    procedure MarkUpdated(const AEntity: TEstablishment; const AAt: string); override;
  end;

implementation

function TEstablishmentRepository.ParentColumn: string;
begin
  Result := 'company_id';
end;

procedure TEstablishmentRepository.Loaded(const AEntity: TEstablishment);
begin
  AEntity.Validate;
end;

procedure TEstablishmentRepository.MarkCreated(const AEntity: TEstablishment; const AAt: string);
begin
  AEntity.Stamp(AAt, AAt);
end;

procedure TEstablishmentRepository.MarkUpdated(const AEntity: TEstablishment; const AAt: string);
begin
  AEntity.Stamp(AEntity.CreatedAt, AAt);
end;

end.
