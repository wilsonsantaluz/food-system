unit RhemAliceFood.Desktop.Organization.Controller;

// Grupos, empresas e estabelecimentos: validação, nomes, contagens, indicadores e logotipo.

interface

uses
  System.SysUtils, System.JSON, System.Generics.Collections, RhemAliceFood.Desktop.Core.Tasks,
  RhemAliceFood.Desktop.Organization.Gateway;

type
  TOrganizationMetrics = record
    Groups, Companies, Establishments, ActiveEstablishments: Integer;
  end;

  TOrganizationController = class
  private
    FLookupTasks, FLogoTasks: ITaskRunner;
    FGateway: TFunc<IOrganizationGateway>;
    FNames: TDictionary<string, string>;
    FCompanyCounts, FEstablishmentCounts: TDictionary<string, Integer>;
    procedure ChangeLogo(const ABusy: string; const AWork: TProc<IOrganizationGateway>; const ADone: TProc<string>);
    procedure Apply(const AField: string; const ACounts: TDictionary<string, Integer>;
      const ARows: TArray<TJSONObject>);
  public
    OnStatus: TProc<string>;
    OnLookups: TProc<TJSONArray, TJSONArray, TOrganizationMetrics>;
    // Texto de ocupado do seletor de logotipo ('' libera).
    OnLogoBusy: TProc<string>;
    // Nil = sem logotipo.
    OnLogo: TProc<TBytes>;
    constructor Create(const ALookupTasks, ALogoTasks: ITaskRunner; const AGateway: TFunc<IOrganizationGateway>);
    destructor Destroy; override;
    function GroupBody(const AName: string; const AActive, AIsNew: Boolean): TJSONObject;
    function CompanyBody(const AName, AGroupId: string; const AActive, AIsNew: Boolean): TJSONObject;
    function EstablishmentBody(const AName, ACnpj, ACompanyId: string; const AActive, AIsNew: Boolean): TJSONObject;
    procedure LoadLookups;
    function NameOf(const AId: string): string;
    procedure ApplyCompanyCounts(const AGroups: TArray<TJSONObject>);
    procedure ApplyEstablishmentCounts(const ACompanies: TArray<TJSONObject>);
    procedure LoadLogo(const ACompanyId: string);
    procedure SaveLogo(const ACompanyId, AMediaType: string; const ABytes: TBytes);
    procedure RemoveLogo(const ACompanyId: string);
  end;

implementation

uses
  RhemAliceFood.Desktop.Core.Api, RhemAliceFood.Desktop.Core.Fields;

constructor TOrganizationController.Create(const ALookupTasks, ALogoTasks: ITaskRunner;
  const AGateway: TFunc<IOrganizationGateway>);
begin
  inherited Create;
  FLookupTasks := ALookupTasks;
  FLogoTasks := ALogoTasks;
  FGateway := AGateway;
  FNames := TDictionary<string, string>.Create;
  FCompanyCounts := TDictionary<string, Integer>.Create;
  FEstablishmentCounts := TDictionary<string, Integer>.Create;
end;

destructor TOrganizationController.Destroy;
begin
  FLookupTasks := nil;
  FLogoTasks := nil;
  FNames.Free;
  FCompanyCounts.Free;
  FEstablishmentCounts.Free;
  inherited;
end;

procedure RequireName(const AName, AMessage: string);
var
  Check: TFieldCheck;
begin
  Check := Default(TFieldCheck);
  Check.Require(AName, 'name', AMessage);
  Check.Done;
end;

procedure RequireParent(const AId, AMessage: string);
var
  Check: TFieldCheck;
begin
  Check := Default(TFieldCheck);
  Check.Require(AId, 'parent', AMessage);
  Check.Done;
end;

function TOrganizationController.GroupBody(const AName: string; const AActive, AIsNew: Boolean): TJSONObject;
begin
  RequireName(AName, 'Informe o nome do grupo.');
  Result := TJSONObject.Create.AddPair('name', Trim(AName));
  if not AIsNew then
    Result.AddPair('active', TJSONBool.Create(AActive));
end;

function TOrganizationController.CompanyBody(const AName, AGroupId: string;
  const AActive, AIsNew: Boolean): TJSONObject;
begin
  RequireName(AName, 'Informe o nome da empresa.');
  if AIsNew then
    RequireParent(AGroupId, 'Selecione o grupo econômico.');
  Result := TJSONObject.Create.AddPair('name', Trim(AName));
  // A empresa não é transferida de grupo: o vínculo só vai na criação.
  if AIsNew then
    Result.AddPair('economic_group_id', AGroupId)
  else
    Result.AddPair('active', TJSONBool.Create(AActive));
end;

function TOrganizationController.EstablishmentBody(const AName, ACnpj, ACompanyId: string;
  const AActive, AIsNew: Boolean): TJSONObject;
begin
  RequireName(AName, 'Informe o nome do estabelecimento.');
  if AIsNew then
    RequireParent(ACompanyId, 'Selecione a empresa.');
  Result := TJSONObject.Create.AddPair('name', Trim(AName));
  if Trim(ACnpj) = '' then
    Result.AddPair('cnpj', TJSONNull.Create)
  else
    Result.AddPair('cnpj', Trim(ACnpj));
  if AIsNew then
    Result.AddPair('company_id', ACompanyId)
  else
    Result.AddPair('active', TJSONBool.Create(AActive));
end;

procedure Count(const ACounts: TDictionary<string, Integer>; const AKey: string);
var
  Value: Integer;
begin
  if not ACounts.TryGetValue(AKey, Value) then
    Value := 0;
  ACounts.AddOrSetValue(AKey, Value + 1);
end;

procedure TOrganizationController.LoadLookups;
var
  Gateway: IOrganizationGateway;
  Data: TJSONObject;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Data := nil;
  FLookupTasks.Run(
    procedure
    begin
      Data := Gateway.Lookups;
    end,
    procedure(AError: string)
    var
      Groups, Companies, Units: TJSONArray;
      Item: TJSONValue;
      Row: TJSONObject;
      Metrics: TOrganizationMetrics;

      function Rows(const AName: string): TJSONArray;
      begin
        Result := (Data.GetValue(AName) as TJSONObject).GetValue('data') as TJSONArray;
      end;

    begin
      try
        if AError <> '' then
        begin
          OnStatus(AError);
          Exit;
        end;
        Groups := Rows('groups');
        Companies := Rows('companies');
        Units := Rows('establishments');
        Metrics := Default(TOrganizationMetrics);
        Metrics.Groups := Groups.Count;
        Metrics.Companies := Companies.Count;
        Metrics.Establishments := Units.Count;
        FNames.Clear;
        FCompanyCounts.Clear;
        FEstablishmentCounts.Clear;
        for Item in Groups do
        begin
          Row := Item as TJSONObject;
          FNames.AddOrSetValue(JsonText(Row, 'id'), JsonText(Row, 'name'));
        end;
        for Item in Companies do
        begin
          Row := Item as TJSONObject;
          FNames.AddOrSetValue(JsonText(Row, 'id'), JsonText(Row, 'name'));
          Count(FCompanyCounts, JsonText(Row, 'economic_group_id'));
        end;
        for Item in Units do
        begin
          Row := Item as TJSONObject;
          Count(FEstablishmentCounts, JsonText(Row, 'company_id'));
          if JsonBool(Row, 'active') then
            Inc(Metrics.ActiveEstablishments);
        end;
        OnLookups(Groups, Companies, Metrics);
      finally
        FreeAndNil(Data);
      end;
    end);
end;

function TOrganizationController.NameOf(const AId: string): string;
begin
  if not FNames.TryGetValue(AId, Result) then
    Result := '';
end;

procedure TOrganizationController.Apply(const AField: string; const ACounts: TDictionary<string, Integer>;
  const ARows: TArray<TJSONObject>);
var
  Row: TJSONObject;
  Value: Integer;
begin
  for Row in ARows do
  begin
    if not ACounts.TryGetValue(JsonText(Row, 'id'), Value) then
      Value := 0;
    Row.RemovePair(AField).Free;
    Row.AddPair(AField, TJSONNumber.Create(Value));
  end;
end;

procedure TOrganizationController.ApplyCompanyCounts(const AGroups: TArray<TJSONObject>);
begin
  Apply('company_count', FCompanyCounts, AGroups);
end;

procedure TOrganizationController.ApplyEstablishmentCounts(const ACompanies: TArray<TJSONObject>);
begin
  Apply('establishment_count', FEstablishmentCounts, ACompanies);
end;

procedure TOrganizationController.LoadLogo(const ACompanyId: string);
var
  Gateway: IOrganizationGateway;
  CompanyId: string;
  Bytes: TBytes;
begin
  Gateway := FGateway();
  if (Gateway = nil) or (ACompanyId = '') then
    Exit;
  CompanyId := ACompanyId;
  OnLogo(nil);
  OnLogoBusy('Carregando logotipo...');
  if not FLogoTasks.Run(
    procedure
    begin
      Bytes := Gateway.Logo(CompanyId);
    end,
    procedure(AError: string)
    begin
      OnLogoBusy('');
      if AError = '' then
        OnLogo(Bytes);
    end) then
    OnLogoBusy('');
end;

procedure TOrganizationController.ChangeLogo(const ABusy: string; const AWork: TProc<IOrganizationGateway>;
  const ADone: TProc<string>);
var
  Gateway: IOrganizationGateway;
  Work: TProc<IOrganizationGateway>;
  Done: TProc<string>;
begin
  Gateway := FGateway();
  if Gateway = nil then
    Exit;
  Work := AWork;
  Done := ADone;
  OnLogoBusy(ABusy);
  if not FLogoTasks.Run(
    procedure
    begin
      Work(Gateway);
    end,
    procedure(AError: string)
    begin
      OnLogoBusy('');
      Done(AError);
    end) then
    OnLogoBusy('');
end;

procedure TOrganizationController.SaveLogo(const ACompanyId, AMediaType: string; const ABytes: TBytes);
var
  CompanyId, MediaType: string;
  Bytes: TBytes;
begin
  if ACompanyId = '' then
    Exit;
  CompanyId := ACompanyId;
  MediaType := AMediaType;
  Bytes := ABytes;
  ChangeLogo('Enviando logotipo...',
    procedure(AGateway: IOrganizationGateway)
    begin
      AGateway.SaveLogo(CompanyId, MediaType, Bytes);
    end,
    procedure(AError: string)
    begin
      if AError <> '' then
      begin
        OnStatus('Logotipo não salvo: ' + AError);
        Exit;
      end;
      OnStatus('Logotipo salvo: sai no DANFE NFC-e.');
      LoadLogo(CompanyId);
    end);
end;

procedure TOrganizationController.RemoveLogo(const ACompanyId: string);
var
  CompanyId: string;
begin
  if ACompanyId = '' then
    Exit;
  CompanyId := ACompanyId;
  ChangeLogo('Removendo logotipo...',
    procedure(AGateway: IOrganizationGateway)
    begin
      AGateway.DeleteLogo(CompanyId);
    end,
    procedure(AError: string)
    begin
      if AError <> '' then
      begin
        OnStatus('Logotipo não removido: ' + AError);
        Exit;
      end;
      OnLogo(nil);
      OnStatus('Logotipo removido.');
    end);
end;

end.
