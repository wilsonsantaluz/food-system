unit RhemAliceFood.Application.Core.Errors;

// Erros dos casos de uso, comuns a todas as features. A API os traduz em status HTTP.

interface

uses
  System.SysUtils;

type
  ESessionDenied = class(Exception);
  ETerminalDenied = class(Exception);
  EAccessForbidden = class(Exception);
  ERecordNotFound = class(Exception);
  ERecordDuplicate = class(Exception);
  ERecordConflict = class(Exception);
  // O estado atual não permite a operação (409 com o código na mensagem).
  EStateConflict = class(Exception);

implementation

end.
