unit RhemAliceFood.Domain.Core.Exceptions;

// Exceções de regra de negócio. A mensagem é o código estável devolvido pela API.
// Os nomes EOrganization* são aliases mantidos para o mapeamento HTTP existente.

interface

uses
  System.SysUtils;

type
  EDomainValidation = class(Exception);  // 422
  EVersionConflict = class(Exception);   // 412 (concorrência otimista)
  EDuplicateRecord = class(Exception);   // 409 (unicidade)
  // Fase 9.9: exclusão recusada porque o registro tem dependências de negócio/histórico.
  ERecordInUse = class(Exception);       // 409 (registro referenciado)

  EOrganizationValidation = EDomainValidation;
  EOrganizationConflict = EVersionConflict;
  EOrganizationDuplicate = EDuplicateRecord;

implementation

end.
