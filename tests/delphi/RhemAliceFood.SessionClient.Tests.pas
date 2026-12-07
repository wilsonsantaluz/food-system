unit RhemAliceFood.SessionClient.Tests;

interface

uses
  DUnitX.TestFramework, RhemAliceFood.Desktop.Core.SessionClient, RhemAliceFood.Desktop.Core.Http;

type
  TAdminTransportFixture = class(TInterfacedObject, IAdminTransport)
  public
    Response: THttpResult;
    LastRequest: TAdminRequest;
    function Send(const ARequest: TAdminRequest): THttpResult;
  end;

  {$M+}
  [TestFixture]
  TSessionClientTests = class
  published
    [Test] procedure LoginEncodesJsonAndAcceptsOpaqueSession;
    [Test] procedure InvalidResponseCannotCreateLocalSession;
    [Test] procedure CurrentSendsTokenOnlyAsBearerInput;
    [Test] procedure LogoutRequiresRealNoContentResponse;
  end;
  {$M-}

implementation

uses
  System.SysUtils, System.JSON;

function TAdminTransportFixture.Send(const ARequest: TAdminRequest): THttpResult;
begin LastRequest := ARequest; Result := Response; end;

procedure TSessionClientTests.LoginEncodesJsonAndAcceptsOpaqueSession;
var Transport: TAdminTransportFixture; Client: IIdentityClient; Session: TClientSession; Body: TJSONObject;
begin
  Transport := TAdminTransportFixture.Create;
  Transport.Response.StatusCode := 201; Transport.Response.ContentType := 'application/json; charset=utf-8';
  Transport.Response.Content := '{"token":"' + StringOfChar('a', 64) + '","expires_at":"2030-01-01T12:00:00Z","idle_timeout_seconds":1800}';
  Client := TIdentityClient.Create(Transport);
  Session := Client.SignIn('fixture.admin', 'public "quoted" fixture');
  Assert.AreEqual(64, Length(Session.Token));
  Assert.AreEqual('POST', Transport.LastRequest.Method);
  Assert.AreEqual('/v1/sessions', Transport.LastRequest.Path);
  Assert.AreEqual('', Transport.LastRequest.Token);
  Body := TJSONObject.ParseJSONValue(Transport.LastRequest.Json) as TJSONObject;
  try Assert.AreEqual('public "quoted" fixture', Body.GetValue<string>('password'));
  finally Body.Free; end;
end;

procedure TSessionClientTests.InvalidResponseCannotCreateLocalSession;
var Transport: TAdminTransportFixture; Client: IIdentityClient;
begin
  Transport := TAdminTransportFixture.Create;
  Client := TIdentityClient.Create(Transport);
  Transport.Response.StatusCode := 401;
  Assert.WillRaise(procedure begin Client.SignIn('fixture.admin', 'wrong public fixture'); end, EAdminApiError);
  Transport.Response.StatusCode := 201; Transport.Response.ContentType := 'application/json';
  Transport.Response.Content := '{"token":"invalid"}';
  Assert.WillRaise(procedure begin Client.SignIn('fixture.admin', 'public fixture'); end, EApiClientError);
end;

procedure TSessionClientTests.CurrentSendsTokenOnlyAsBearerInput;
var Transport: TAdminTransportFixture; Client: IIdentityClient;
begin
  Transport := TAdminTransportFixture.Create;
  Transport.Response.StatusCode := 200; Transport.Response.ContentType := 'application/json';
  Transport.Response.Content := '{"id":"00000000-0000-4000-8000-000000000099","login":"fixture.admin","display_name":"Public fixture"}';
  Client := TIdentityClient.Create(Transport);
  Assert.AreEqual('fixture.admin', Client.Current('public-fixture-token').Login);
  Assert.AreEqual('public-fixture-token', Transport.LastRequest.Token);
  Assert.AreEqual('/v1/sessions/current', Transport.LastRequest.Path);
  Assert.AreEqual('', Transport.LastRequest.Json);
end;

procedure TSessionClientTests.LogoutRequiresRealNoContentResponse;
var Transport: TAdminTransportFixture; Client: IIdentityClient;
begin
  Transport := TAdminTransportFixture.Create;
  Client := TIdentityClient.Create(Transport);
  Transport.Response.StatusCode := 500;
  Assert.WillRaise(procedure begin Client.SignOut('public-fixture-token'); end, EAdminApiError);
  Transport.Response.StatusCode := 204;
  Client.SignOut('public-fixture-token');
  Assert.AreEqual('DELETE', Transport.LastRequest.Method);
end;

initialization
  TDUnitX.RegisterTestFixture(TSessionClientTests);
end.
