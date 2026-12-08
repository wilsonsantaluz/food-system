unit RhemAliceFood.Desktop.Floor.Gateway;

// Contrato HTTP/JSON do salão (ambientes, mesas e terminais). Objetos devolvidos são do chamador.

interface

uses
  System.SysUtils, System.JSON, RhemAliceFood.Desktop.Core.Api;

type
  IFloorGateway = interface
    ['{5A1C8E27-9B34-4D60-BF92-7E3D0A6C4185}']
    // rooms e tables (primeira página de 100).
    function RoomsAndTables: TJSONObject;
    procedure DeleteTerminal(const AId: string; const AVersion: Integer);
    procedure RevokeTerminal(const AId: string);
  end;

  THttpFloorGateway = class(TInterfacedObject, IFloorGateway)
  private
    FClient: TApiClient;
    FToken, FBase: string;
  public
    constructor Create(const AClient: TApiClient; const AToken, AEstablishmentId: string);
    function RoomsAndTables: TJSONObject;
    procedure DeleteTerminal(const AId: string; const AVersion: Integer);
    procedure RevokeTerminal(const AId: string);
  end;

// Fotografia da sessão; nil sem login ou sem filial.
function NewFloorGateway(const ASession: TDesktopSession): IFloorGateway;

// Rota de um cadastro em grade da filial; '' sem filial.
function FloorRoute(const ASession: TDesktopSession; const AResource: string): string;

implementation

function NewFloorGateway(const ASession: TDesktopSession): IFloorGateway;
begin
  if (ASession = nil) or (ASession.Token = '') or (ASession.EstablishmentId = '') then
    Exit(nil);
  Result := THttpFloorGateway.Create(ASession.Client, ASession.Token, ASession.EstablishmentId);
end;

constructor THttpFloorGateway.Create(const AClient: TApiClient; const AToken, AEstablishmentId: string);
begin
  inherited Create;
  FClient := AClient;
  FToken := AToken;
  FBase := '/v1/establishments/' + AEstablishmentId + '/';
end;

function THttpFloorGateway.RoomsAndTables: TJSONObject;
begin
  Result := TJSONObject.Create;
  try
    Result.AddPair('rooms', FClient.Get(FToken, FBase + 'rooms?page_size=100'));
    Result.AddPair('tables', FClient.Get(FToken, FBase + 'tables?page_size=100'));
  except
    Result.Free;
    raise;
  end;
end;

procedure THttpFloorGateway.DeleteTerminal(const AId: string; const AVersion: Integer);
var
  Text: string;
begin
  try
    FClient.DeleteWithVersion(FToken, FBase + 'table-terminals/' + AId, AVersion);
  except
    on E: EApiError do
    begin
      case E.StatusCode of
        404: Text := 'Terminal não encontrado. Atualize a lista e tente novamente.';
        403: Text := 'Sem permissão para excluir terminais nesta filial.';
        409: Text := 'Terminal não excluído: possui atendimento ou histórico. Use Inativar.';
        412: Text := 'O terminal foi alterado por outra pessoa. Atualize a lista.';
      else
        Text := 'Terminal não excluído: ' + E.Message;
      end;
      raise Exception.Create(Text);
    end;
  end;
end;

procedure THttpFloorGateway.RevokeTerminal(const AId: string);
begin
  // revoke responde 200
  FClient.PostAction(FToken, FBase + 'table-terminals/' + AId + '/revoke', '{}', 0).Free;
end;

function FloorRoute(const ASession: TDesktopSession; const AResource: string): string;
begin
  Result := '';
  if (ASession <> nil) and (ASession.Token <> '') and (ASession.EstablishmentId <> '') then
    Result := '/v1/establishments/' + ASession.EstablishmentId + '/' + AResource;
end;

end.
