unit RhemAliceFood.Infrastructure.Organization.CompanyRepository;

interface

uses
  RhemAliceFood.Domain.Organization.Company,
  RhemAliceFood.Domain.Organization.CompanyRepository,
  RhemAliceFood.Infrastructure.Core.TrysilRepository;

type
  TCompanyRepository = class(TRepository<TCompany>, ICompanyRepository)
  strict protected
    function ParentColumn: string; override;
    procedure Loaded(const AEntity: TCompany); override;
    procedure MarkCreated(const AEntity: TCompany; const AAt: string); override;
    procedure MarkUpdated(const AEntity: TCompany; const AAt: string); override;
  end;

implementation

function TCompanyRepository.ParentColumn: string;
begin
  Result := 'economic_group_id';
end;

procedure TCompanyRepository.Loaded(const AEntity: TCompany);
begin
  AEntity.Validate;
end;

procedure TCompanyRepository.MarkCreated(const AEntity: TCompany; const AAt: string);
begin
  AEntity.Stamp(AAt, AAt);
end;

procedure TCompanyRepository.MarkUpdated(const AEntity: TCompany; const AAt: string);
begin
  AEntity.Stamp(AEntity.CreatedAt, AAt);
end;

end.
