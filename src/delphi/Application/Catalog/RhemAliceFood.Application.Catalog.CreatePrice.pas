unit RhemAliceFood.Application.Catalog.CreatePrice;

// Caso de uso: inclusão de preço.

interface

uses
  RhemAliceFood.Domain.Core.Listing, RhemAliceFood.Domain.Catalog.Price,
  RhemAliceFood.Application.Catalog.PricePorts;

type
  TCreatePrice = class(TPriceUseCase)
  public
    function Execute(const AToken, AEstablishmentId: string; const AInput: TPrice;
      const ARequestId, AOrigin: string): TPrice;
  end;

implementation

uses
  System.SysUtils, RhemAliceFood.Application.Core.Access, RhemAliceFood.Application.Core.Errors;

function TCreatePrice.Execute(const AToken, AEstablishmentId: string; const AInput: TPrice;
      const ARequestId, AOrigin: string): TPrice;
var
  Input, Saved: TPrice;
begin
  Input := AInput;
  RunEstablishment(AToken, AEstablishmentId, 'prices.write', False, ARequestId, AOrigin,
    procedure(AContext: TAccessContext)
    begin
      ValidatePrice(Input);
      Input.Id := NewId;
      Input.CompanyId := AContext.Scope.CompanyId;
      Input.EstablishmentId := AContext.Scope.EstablishmentId;
      Input.Version := 1;
      CheckReferences(Input, Default(TPrice), True);
      FRepository.Insert(Input);
      Audit('prices.create', Input.Id, AContext);
      if not FRepository.Find(Input.CompanyId, Input.EstablishmentId, Input.Id, Saved) then
        raise ERecordNotFound.Create('created_row_not_readable');
    end);
  Result := Saved;
end;

end.
