unit RhemAliceFood.Api.Floor.Controller;

// Rotas do salão (contratos HTTP inalterados):
//   /v1/establishments/{e}/rooms[/{id}]
//   /v1/establishments/{e}/tables[/{id}]     ?room_id=
//   /v1/establishments/{e}/tab-cards[/{id}]  cartões-comanda (código impresso, ex.: REST-001)
//   POST /v1/establishments/{e}/tab-card-batches  {prefix, from_number, to_number, width?} cadastra a faixa
//   GET  /v1/establishments/{e}/tab-card-check    ?code=  confere um código digitado:
//        state unknown|inactive|free|in_use, code, suggestions[], order{id, number, table} quando em uso

interface

uses
  Horse, RhemAliceFood.Api.Core.Controller;

type
  TFloorController = class(TApiController)
  private
    procedure GenerateTabCards(Req: THorseRequest; Res: THorseResponse);
    procedure CheckTabCard(Req: THorseRequest; Res: THorseResponse);
  public
    procedure RegisterRoutes; override;
  end;

implementation

uses
  System.SysUtils, System.JSON, RhemAliceFood.Domain.Core.Formats, RhemAliceFood.Domain.Floor.Entities, RhemAliceFood.Application.Floor.Services,
  RhemAliceFood.Api.Core.Http, RhemAliceFood.Api.Core.RequestContext, RhemAliceFood.Api.Core.RecordRoutes;

const
  TabCardCheckStates: array[TTabCardState] of string = ('unknown', 'inactive', 'free', 'in_use');

function TabCards(const AReq: THorseRequest): TTabCardService;
begin
  Result := TApiScope.Resolve<TTabCardService>(AReq);
end;

// Inteiro opcional do corpo; ADefault quando ausente.
function IntegerField(const ABody: TJSONObject; const AName: string; const ADefault: Integer): Integer;
var
  Value: TJSONValue;
  Parsed: Int64;
begin
  Value := ABody.GetValue(AName);
  if (Value = nil) or (Value is TJSONNull) then
    Exit(ADefault);
  if not (Value is TJSONNumber) or not TryStrToInt64(Value.ToString, Parsed) or (Parsed < Low(Integer)) or
    (Parsed > High(Integer)) then
    raise EResourceValidation.Create('invalid_field:' + AName);
  Result := Integer(Parsed);
end;

procedure TFloorController.RegisterRoutes;
begin
  TRecordRoutes<TRoomData, TRoom>.Register('/v1/establishments/:establishment_id/rooms', TRoomService, [], []);
  TRecordRoutes<TDiningTableData, TDiningTable>.Register('/v1/establishments/:establishment_id/tables',
    TDiningTableService, ['room_id'], []);
  TRecordRoutes<TTabCardData, TTabCard>.Register('/v1/establishments/:establishment_id/tab-cards',
    TTabCardService, [], []);
  THorse.Post('/v1/establishments/:establishment_id/tab-card-batches', GenerateTabCards);
  THorse.Get('/v1/establishments/:establishment_id/tab-card-check', CheckTabCard);
end;

procedure TFloorController.GenerateTabCards(Req: THorseRequest; Res: THorseResponse);
var
  Body: TJSONObject;
  Input: TTabCardBatchInput;
  Done: TTabCardBatchResult;
  Data: TJSONObject;
begin
  Body := ReadJsonObject(Req);
  try
    RequireOnlyFields(Body, ['prefix', 'from_number', 'to_number', 'width']);
    Input.Prefix := TextField(Body, 'prefix', True);
    Input.FromNumber := IntegerField(Body, 'from_number', 1);
    if Body.GetValue('to_number') = nil then
      raise EResourceValidation.Create('required_field:to_number');
    Input.ToNumber := IntegerField(Body, 'to_number', 0);
    Input.Width := IntegerField(Body, 'width', 3);
    Done := TabCards(Req).Generate(RequestCaller(Req), Req.Params['establishment_id'], Input);
  finally
    Body.Free;
  end;
  Data := TJSONObject.Create;
  Data.AddPair('created', TJSONNumber.Create(Done.Created));
  Data.AddPair('skipped', TJSONNumber.Create(Done.Skipped));
  WriteJson(Res, 201, Data);
end;

procedure TFloorController.CheckTabCard(Req: THorseRequest; Res: THorseResponse);
var
  Found: TTabCardCheck;
  Data, Order: TJSONObject;
  Suggestions: TJSONArray;
  Code: string;
begin
  Found := TabCards(Req).Check(RequestCaller(Req), Req.Params['establishment_id'], QueryValue(Req, 'code'));
  Data := TJSONObject.Create;
  Data.AddPair('state', TabCardCheckStates[Found.State]);
  if Found.CardId <> '' then
  begin
    Data.AddPair('card_id', Found.CardId);
    Data.AddPair('code', Found.Code);
  end;
  Suggestions := TJSONArray.Create;
  for Code in Found.Suggestions do
    Suggestions.Add(Code);
  Data.AddPair('suggestions', Suggestions);
  if Found.State = tcInUse then
  begin
    Order := TJSONObject.Create;
    Order.AddPair('id', Found.OrderId);
    Order.AddPair('number', TJSONNumber.Create(Found.OrderNumber));
    if Found.TableName <> '' then
      Order.AddPair('table', Found.TableName)
    else
      Order.AddPair('table', TJSONNull.Create);
    Data.AddPair('order', Order);
  end;
  WriteJson(Res, 200, Data);
end;

end.
