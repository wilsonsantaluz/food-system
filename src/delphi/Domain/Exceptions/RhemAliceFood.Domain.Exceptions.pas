unit RhemAliceFood.Domain.Exceptions;

// Exceções de regra de negócio. A mensagem é o código estável devolvido pela API.
// Os nomes EOrganization* são aliases mantidos para o mapeamento HTTP existente.

interface

uses
  System.SysUtils;

type
  EDomainValidation = class(Exception);  // 422
  EVersionConflict = class(Exception);   // 412 (concorrência otimista)
  EDuplicateRecord = class(Exception);   // 409 (unicidade)

  EOrganizationValidation = EDomainValidation;
  EOrganizationConflict = EVersionConflict;
  EOrganizationDuplicate = EDuplicateRecord;

implementation

end.
