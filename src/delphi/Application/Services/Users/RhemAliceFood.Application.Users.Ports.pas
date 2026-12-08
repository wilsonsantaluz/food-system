unit RhemAliceFood.Application.Users.Ports;

interface

uses
  RhemAliceFood.Application.Core.Access,
  RhemAliceFood.Application.Users.Types;

type
  IUserRepository = interface
    ['{8C2D41F0-3B6E-4E58-9D1A-27C5B9E0F4A6}']
    function ListUsers(const ASearch: string; const AActive, APage, APageSize: Integer): TUserPage;
    function FindUser(const AId: string; out AUser: TUserView): Boolean;
    function FindUserByLogin(const ALogin: string; out AUser: TUserView): Boolean;
    procedure InsertUser(const AUser: TUserView; const AHash: string; const ANow: Int64);
    function UpdateUser(const AUser: TUserView; const AExpectedVersion: Integer; const ANow: Int64): Boolean;
    procedure ReplacePassword(const AUserId, AHash: string; const ANow: Int64);
    // Fase 9.9: PIN individual do funcionário (lookup HMAC + hash Argon2id).
    procedure ReplacePin(const AUserId, AHmac, AHash: string; const ANow: Int64);
    procedure ClearPin(const AUserId: string; const ANow: Int64);
    procedure RevokeSessions(const AUserId: string; const ANow: Int64);
    function UserHasHistory(const AUserId: string): Boolean;
    function IsLastAdministrator(const AUserId: string): Boolean;
    procedure DeleteUserAccount(const AUserId: string);
    function Contexts(const AUserId: string): TUserContexts;
    procedure Audit(const AAction, AResourceId: string; const AContext: TAccessContext);
  end;

  IAccountRecovery = interface
    ['{B2A6D8E0-4A3C-4E91-9F57-7D6C8A1B3E42}']
    // Devolve o token em texto puro somente para a mensagem; o armazenamento guarda o hash.
    function IssueReset(const AUserId: string): string;
    function IssueInvite(const AUserId: string): string;
    function ConsumeReset(const AToken: string; out AUserId: string): Boolean;
    procedure SendReset(const AToEmail, AUserName, AToken: string);
    procedure SendInvite(const AToEmail, AUserName, ALogin, AToken: string);
  end;

implementation

end.
