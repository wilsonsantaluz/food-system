unit RhemAliceFood.Domain.Organization.CompanyRepository;

interface

uses
  RhemAliceFood.Domain.Core.Repositories, RhemAliceFood.Domain.Organization.Company;

type
  ICompanyRepository = interface
    ['{5B0C0E7A-3C51-4E8F-9A1D-6F2B7C4D8E02}']
    function New: TCompany;
    function FindById(const AId: string): TCompany;
    // ParentId da consulta filtra por grupo econômico.
    function List(const AQuery: TListQuery): TListResult<TCompany>;
    procedure Add(const ACompany: TCompany);
    procedure Update(const ACompany: TCompany);
  end;

implementation

end.
