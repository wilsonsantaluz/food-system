unit RhemAliceFood.Application.Catalog.DeleteOptionGroupItem;

// Caso de uso: exclusão definitiva de opção.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.OptionGroupItem,
  RhemAliceFood.Application.Catalog.OptionGroupItemPorts;

type
  TDeleteOptionGroupItem = class(TOptionGroupItemUseCase)
  public
    procedure Execute(const AToken, ACompanyId, AId: string; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string);
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

procedure TDeleteOptionGroupItem.Execute(const AToken, ACompanyId, AId: string; const AExpectedVersion: Integer;
      const ARequestId, AOrigin: string);
begin
  RunCompany(AToken, ACompanyId, 'catalog.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    var
      Current: TOptionGroupItem;
    begin
      if not FRepository.Find(AContext.Scope.CompanyId, '', RecordId(AId), Current) then
        raise ERecordNotFound.Create('not_found');
      if (AExpectedVersion > 0) and (AExpectedVersion <> Current.Version) then
        raise ERecordConflict.Create('version_conflict');
      if not FRepository.Delete(AContext.Scope.CompanyId, '', Current.Id) then
        raise ERecordNotFound.Create('not_found');
      Audit('option-group-items.delete', Current.Id, AContext);
    end);
end;

end.
